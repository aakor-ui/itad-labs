{{ config(
    tags=["staging"],
    location="s3://staging/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/quarantine.parquet"
) }}

-- Карантин ЛР № 3: строки, не прошедшие хотя бы одно критичное правило (R1, R2, R3, R5).
-- Строка результата — отбракованное наблюдение с указанием правил и причины.
-- В снимке OWID Energy от 2026-10-06 таких строк нет: модель пустая, а баланс
-- raw = staging + quarantine сохраняется (тест assert_row_balance_raw_to_staging).

with source_data as (

    select
        *,
        count(*) over (partition by country, year) as rows_per_key
    from {{ source('raw', 'owid_energy') }}

)

select
    * exclude (rows_per_key),
    'R1_unique_key, R2_year_range, R3_energy_positive, R5_country_not_empty' as quality_rule_ids,
    'Нарушено хотя бы одно критичное правило: год вне 1900–2025, отрицательное потребление, '
        || 'пустое название страны или неуникальный ключ (country, year)' as quarantine_reason
from source_data
where rows_per_key > 1
   or not {{ critical_rule_filter() }}
