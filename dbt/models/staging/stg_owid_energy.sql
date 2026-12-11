{{ config(
    tags=["staging"],
    location="s3://staging/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/staging.parquet"
) }}

-- Подготовка данных ЛР № 3: правила R1–R5, карантин вынесен в отдельную модель.
-- Строка результата — одно наблюдение «страна или регион × год», прошедшее критичные правила.
-- R1 проверяется окном по ключу (country, year), R2/R3/R5 — общим предикатом,
-- R4 помечает строку флагом flag_inconsistent_capita.
-- source_ingested_on приходит из имени партиции объекта, поэтому в модели не дублируется.

with source_data as (

    select
        *,
        count(*) over (partition by country, year) as rows_per_key
    from {{ source('raw', 'owid_energy') }}

)

select
    * exclude (rows_per_key),
    case
        when energy_per_capita is not null and primary_energy_consumption is null then true
        else false
    end as flag_inconsistent_capita
from source_data
where rows_per_key = 1
  and {{ critical_rule_filter() }}
