-- Тест: ключ (country, year) витрины уникален.
-- Повтор ключа удвоил бы суммы и доли, поэтому проверяется на самой витрине.
-- Пустой результат — тест пройден.

select
    country,
    year,
    count(*) as rows_per_key
from {{ ref('mart_energy_balance') }}
group by country, year
having count(*) > 1
