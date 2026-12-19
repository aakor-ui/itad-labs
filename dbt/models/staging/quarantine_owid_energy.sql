{{ config(
    tags=["staging"],
    location="s3://staging/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/quarantine.parquet"
) }}

-- Карантин ЛР № 3: строки, не прошедшие хотя бы одно критичное правило (R1, R2, R3, R5).
-- Строка результата — отбракованное наблюдение. Исходные поля сохраняются полностью.
-- quality_rule_ids перечисляет ТОЛЬКО фактически нарушенные правила в порядке R1, R2, R3, R5
-- через запятую, quarantine_reason — понятные пояснения через точку с запятой.
-- В снимке OWID Energy от 2026-10-06 таких строк нет: модель пустая, а баланс
-- raw = staging + quarantine сохраняется (тест assert_row_balance_raw_to_staging).

with source_data as (

    select
        *,
        count(*) over (partition by country, year) as rows_per_key
    from {{ source('raw', 'owid_energy') }}

),

marked as (

    select
        *,
        {{ quality_flags() }}
    from source_data

)

select
    * exclude (rows_per_key, violates_r1, violates_r2, violates_r3, violates_r4, violates_r5),
    {{ quality_rule_ids_expression() }} as quality_rule_ids,
    {{ quarantine_reason_expression() }} as quarantine_reason
from marked
where {{ critical_condition() }}
