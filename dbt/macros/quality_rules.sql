{#
  Правила качества ЛР № 3 в виде одного предиката (без правила R1).

  Предикат возвращает true для строки, которая проходит критичные правила:
    R2 — год в диапазоне 1900–2025;
    R3 — первичное потребление неотрицательно (NULL допускается: это отсутствие измерения);
    R5 — название страны заполнено.

  Правило R1 (уникальность ключа `country, year`) проверяется окном `count(*) over (partition by
  country, year)` прямо в моделях `stg_owid_energy` и `quarantine_owid_energy`: так подсчёт повторов
  выполняется за один проход по снимку.
  R4 (согласованность `energy_per_capita` и потребления) не отправляет строку в карантин,
  а только помечает её флагом `flag_inconsistent_capita`.

  Предикат используется дважды: в `stg_owid_energy` (строки, прошедшие правила) и в
  `quarantine_owid_energy` (обратный случай), поэтому правило задано в одном месте.
#}

{% macro critical_rule_filter() %}
    coalesce(
        (year between 1900 and 2025 or year is null)
        and (primary_energy_consumption >= 0 or primary_energy_consumption is null)
        and (trim(country) <> '' and country is not null),
        false
    )
{% endmacro %}
