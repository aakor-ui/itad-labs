-- Тест: шесть континентов в сумме дают строку World в каждом десятилетии.
-- Проверяет, что региональные агрегаты OWID согласованы и что в уточняющую
-- группировку ЛР № 5 попали все нужные строки.
-- Допуск 0,05 ТВт·ч — накопленное округление групп до сотых.
-- Пустой результат — тест пройден.

with per_decade as (

    select
        decade,
        round(sum(total_consumption_twh) filter (where region <> 'World'), 2) as continents_sum,
        round(max(total_consumption_twh) filter (where region = 'World'), 2)  as world_total
    from {{ ref('metrics_by_decade_region') }}
    group by decade

)

select
    decade,
    continents_sum,
    world_total,
    round(abs(continents_sum - world_total), 2) as abs_diff_twh
from per_decade
where world_total is null
   or continents_sum is null
   or abs(continents_sum - world_total) > 0.05
