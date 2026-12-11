-- Тест: баланс строк raw = staging + карантин (решение ЛР № 3).
-- Возвращает строку с расхождением, если баланс не сходится; пустой результат — тест пройден.

with raw_rows as (

    select count(*) as rows_total
    from {{ source('raw', 'owid_energy') }}

),

staging_rows as (

    select count(*) as rows_staging
    from {{ ref('stg_owid_energy') }}

),

quarantine_rows as (

    select count(*) as rows_quarantine
    from {{ ref('quarantine_owid_energy') }}

)

select
    raw_rows.rows_total,
    staging_rows.rows_staging,
    quarantine_rows.rows_quarantine,
    raw_rows.rows_total - staging_rows.rows_staging - quarantine_rows.rows_quarantine as rows_diff
from raw_rows
cross join staging_rows
cross join quarantine_rows
where raw_rows.rows_total <> staging_rows.rows_staging + quarantine_rows.rows_quarantine
