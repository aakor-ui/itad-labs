{{ config(
    tags=["staging"],
    location="s3://staging/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/staging.parquet"
) }}

-- Подготовка данных ЛР № 3: правила R1–R5, карантин вынесен в отдельную модель.
-- Строка результата — одно наблюдение «страна или регион × год», прошедшее критичные правила.
-- R1 проверяется окном по ключу (country, year); R2, R3, R5 — флагами из макроса quality_flags;
-- R4 не исключает строку, а выставляет признак flag_inconsistent_capita.
-- source_ingested_on приходит из имени партиции объекта, поэтому в модели не дублируется.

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
    violates_r4 as flag_inconsistent_capita
from marked
where not {{ critical_condition() }}
