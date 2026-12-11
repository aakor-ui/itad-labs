{{ config(
    tags=["mart"],
    location="s3://mart/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/metrics_by_decade_region.parquet"
) }}

-- Уточняющая группировка ЛР № 5: те же метрики по десятилетиям внутри регионов.
-- Одна строка — один регион за одно десятилетие. Регион берётся из готовых строк-агрегатов
-- OWID (is_aggregate = true), поэтому складывать его со странами нельзя:
-- шесть континентов в сумме дают строку World (проверяется тестом
-- assert_continents_sum_equals_world).

{% set region_aggregates = [
    'World', 'Europe', 'Asia', 'Africa', 'North America', 'South America', 'Oceania'
] %}

with base as (

    select
        country as region,
        decade,
        year,
        primary_energy_consumption as cons,
        renewables_share_energy    as ren
    from {{ ref('mart_energy_balance') }}
    where is_aggregate
      and has_primary_energy
      and country in (
          {%- for region in region_aggregates %}
          '{{ region }}'{% if not loop.last %}, {% endif %}
          {%- endfor %}
      )

)

select
    region,
    decade,
    count(distinct year)                                          as n_years,
    count(*)                                                      as n_observations,
    count(ren)                                                    as n_share_values,
    round(sum(cons), 2)                                           as total_consumption_twh,
    round(sum(cons) filter (where ren is not null), 2)             as consumption_with_share_twh,
    round(
        sum(ren * cons) filter (where ren is not null)
        / nullif(sum(cons) filter (where ren is not null), 0),
        2
    )                                                             as renewables_share_weighted_pct
from base
group by region, decade
order by region, decade
