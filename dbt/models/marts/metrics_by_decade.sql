{{ config(
    tags=["mart"],
    location="s3://mart/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/metrics_by_decade.parquet"
) }}

-- Основная группировка ЛР № 5: метрики по десятилетиям.
-- Одна строка — одно десятилетие и его метрики.
-- Метрики: total_consumption_twh (объём, ТВт·ч) и renewables_share_weighted_pct
-- (взвешенная по потреблению доля возобновляемой энергии, %). Числитель и знаменатель
-- доли считаются по одним и тем же строкам с заполненной долей.
-- share_of_total_pct — оконная функция: доля десятилетия в общем объёме, знаменатель
-- защищён NULLIF от деления на ноль.
--
-- Суммы считаются в DECIMAL: сложение double в параллельном режиме зависит от порядка
-- слагаемых, и значение на границе округления могло менять последний знак между запусками.
-- Точная десятичная арифметика делает повторную сборку воспроизводимой до сотых.

with base as (

    select
        decade,
        year,
        country,
        primary_energy_consumption as cons,
        renewables_share_energy    as ren
    from {{ ref('mart_energy_balance') }}
    where not is_aggregate
      and has_primary_energy

),

grouped as (

    select
        decade,
        count(distinct year)                                          as n_years,
        count(distinct country)                                       as n_countries,
        count(*)                                                      as n_observations,
        count(ren)                                                    as n_share_values,
        round((sum(cons::decimal(18, 3)))::double, 2)                 as total_consumption_twh,
        round(
            (sum(cons::decimal(18, 3)) filter (where ren is not null))::double,
            2
        )                                                             as consumption_with_share_twh,
        round(
            (sum((ren * cons)::decimal(18, 6)) filter (where ren is not null))::double
            / nullif(
                (sum(cons::decimal(18, 3)) filter (where ren is not null))::double,
                0
            ),
            2
        )                                                             as renewables_share_weighted_pct
    from base
    group by decade

)

select
    decade,
    n_years,
    n_countries,
    n_observations,
    n_share_values,
    total_consumption_twh,
    consumption_with_share_twh,
    renewables_share_weighted_pct,
    round(
        100 * total_consumption_twh
        / nullif(sum(total_consumption_twh) over (), 0),
        2
    )                                                                 as share_of_total_pct
from grouped
order by decade
