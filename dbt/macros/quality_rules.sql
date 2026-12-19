{#
  Правила качества ЛР № 3 в виде повторно используемых фрагментов SQL.

  R1 — уникальность ключа (country, year): проверяется окном
       count(*) over (partition by country, year) в моделях stg_owid_energy
       и quarantine_owid_energy, результат окна — колонка rows_per_key;
  R2 — год заполнен и попадает в диапазон 1900–2025;
  R3 — первичное потребление неотрицательно (NULL допускается: это отсутствие измерения);
  R4 — согласованность energy_per_capita и потребления: не карантин, а признак
       flag_inconsistent_capita в stg_owid_energy;
  R5 — название страны заполнено.

  Флаги и причины заданы одним набором макросов, поэтому staging и карантин
  не могут разойтись: оба берут одну и ту же логику.
#}

{% macro quality_flags() %}
    (rows_per_key > 1)                                                     as violates_r1,
    (year is null or year not between 1900 and 2025)                       as violates_r2,
    coalesce(primary_energy_consumption < 0, false)                        as violates_r3,
    (energy_per_capita is not null and primary_energy_consumption is null) as violates_r4,
    (country is null or trim(country) = '')                                as violates_r5
{% endmacro %}


{% macro critical_condition() %}
    (violates_r1 or violates_r2 or violates_r3 or violates_r5)
{% endmacro %}


{% macro quality_rule_ids_expression() %}
    concat_ws(
        ', ',
        case when violates_r1 then 'rule_1_unique_key' end,
        case when violates_r2 then 'rule_2_year_range' end,
        case when violates_r3 then 'rule_3_energy_positive' end,
        case when violates_r5 then 'rule_5_country_not_empty' end
    )
{% endmacro %}


{% macro quarantine_reason_expression() %}
    concat_ws(
        '; ',
        case when violates_r1 then 'ключ (country, year) повторяется' end,
        case when violates_r2 then 'год вне диапазона 1900-2025' end,
        case when violates_r3 then 'отрицательное первичное потребление' end,
        case when violates_r5 then 'пустое название страны' end
    )
{% endmacro %}
