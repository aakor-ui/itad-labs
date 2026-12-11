{{ config(
    tags=["mart"],
    location="s3://mart/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/energy_balance.parquet"
) }}

-- Витрина ЛР № 4: mart.energy_balance.
-- Одна строка — одно наблюдение «страна или регион × год» из снимка raw, прошедшее
-- решения о качестве ЛР № 3. Уровень детализации источника сохранён: 23 377 строк.
-- Вычисленные поля: decade (десятилетие), is_aggregate (строка-агрегат), has_primary_energy.

select
    country,
    iso_code,
    year::integer                                 as year,
    ((year // 10) * 10)::integer                  as decade,
    (iso_code is null)                            as is_aggregate,
    (primary_energy_consumption is not null)      as has_primary_energy,
    population::double                            as population,
    gdp::double                                   as gdp,
    primary_energy_consumption,
    energy_per_capita,
    energy_per_gdp,
    electricity_generation,
    electricity_demand,
    per_capita_electricity,
    fossil_fuel_consumption,
    renewables_consumption,
    low_carbon_consumption,
    nuclear_consumption,
    coal_share_energy,
    oil_share_energy,
    gas_share_energy,
    nuclear_share_energy,
    hydro_share_energy,
    wind_share_energy,
    solar_share_energy,
    biofuel_share_energy,
    other_renewables_share_energy,
    fossil_share_energy,
    renewables_share_energy,
    low_carbon_share_energy,
    carbon_intensity_elec,
    greenhouse_gas_emissions,
    flag_inconsistent_capita,
    source_ingested_on
from {{ ref('stg_owid_energy') }}
