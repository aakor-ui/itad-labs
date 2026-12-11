{{ config(
    tags=["mart"],
    location="s3://mart/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/country_values_by_year.parquet"
) }}

-- Отдельные числовые значения ЛР № 5: по одной строке на страну за выбранный год.
-- Год задаётся переменной metrics_year (по умолчанию 2023 — последний год с полным
-- покрытием стран). Строка входит в выборку, если у неё есть измерение потребления
-- и заполнено энергопотребление на человека; доля ВИЭ может быть NULL.
-- Эти значения используются для распределения одного признака и исследования связи
-- двух признаков в ЛР № 7.

select
    country,
    iso_code,
    year,
    population,
    primary_energy_consumption,
    energy_per_capita,
    renewables_share_energy,
    fossil_share_energy
from {{ ref('mart_energy_balance') }}
where not is_aggregate
  and year = {{ var('metrics_year') }}
  and has_primary_energy
  and energy_per_capita is not null
order by primary_energy_consumption desc
