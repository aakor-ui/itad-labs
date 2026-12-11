# dbt-модели

Модели этого проекта материализуются во внешние Parquet-файлы SeaweedFS: `external` + `format: parquet`
заданы в [dbt_project.yml](../dbt_project.yml). Путь объекта задаётся в каждой модели конфигурацией
`location`, потому что в путь входят имя датасета и логическая дата снимка:

```sql
{{ config(
    tags=["mart"],
    location="s3://mart/dbt/owid_energy/source_ingested_on=" ~ var('source_ingested_on') ~ "/energy_balance.parquet"
) }}
```

Тот же путь можно получить через макрос [`external_location`](../macros/external_location.sql) —
он используется как значение по умолчанию, если `location` не задан.

## Слои

| Модель | Слой | Объект | Назначение |
| --- | --- | --- | --- |
| `stg_owid_energy` | `staging` | `s3://staging/dbt/owid_energy/source_ingested_on=<дата>/staging.parquet` | подготовка данных ЛР № 3: правила R1–R5, флаг `flag_inconsistent_capita` |
| `quarantine_owid_energy` | `staging` | `s3://staging/dbt/owid_energy/source_ingested_on=<дата>/quarantine.parquet` | карантин: строки, не прошедшие критичные правила |
| `mart_energy_balance` | `mart` | `s3://mart/dbt/owid_energy/source_ingested_on=<дата>/energy_balance.parquet` | витрина ЛР № 4 |
| `metrics_by_decade` | `mart` | `s3://mart/dbt/owid_energy/source_ingested_on=<дата>/metrics_by_decade.parquet` | основная группировка ЛР № 5 |
| `metrics_by_decade_region` | `mart` | `s3://mart/dbt/owid_energy/source_ingested_on=<дата>/metrics_by_decade_region.parquet` | уточняющая группировка ЛР № 5 |
| `country_values_by_year` | `mart` | `s3://mart/dbt/owid_energy/source_ingested_on=<дата>/country_values_by_year.parquet` | отдельные значения для графиков ЛР № 7 |

Источник объявлен в [sources.yml](sources.yml) как `source('raw', 'owid_energy')`: путь к CSV задаёт
`meta.external_location`, а дата снимка приходит из переменной `source_ingested_on`.

## Переменные

| Переменная | Значение по умолчанию | Смысл |
| --- | --- | --- |
| `source_ingested_on` | `2026-10-06` | логическая дата загрузки снимка: из неё строятся пути `raw` и всех слоёв |
| `metrics_year` | `2023` | год выборки отдельных значений для ЛР № 7 |

В DAG'е значения передаются через `--vars`, поэтому снимок данных задаётся логической датой запуска:

```bash
dbt build --project-dir dbt --profiles-dir dbt \
  --vars '{"source_ingested_on": "2026-10-06", "metrics_year": 2023}'
```

## Проверки

Встроенные проверки (`not_null`, `unique`, `accepted_values`) описаны в YAML рядом с моделями:
[staging.yml](staging/staging.yml), [marts.yml](marts/marts.yml). SQL-тесты лежат в
[tests/](../tests): баланс строк `raw = staging + quarantine`, уникальность ключа `(country, year)`
и согласованность региональных агрегатов с итогом `World`.

Не добавляйте в модель materialization `table`: слой задаётся каталогом и тегом, а место записи —
конфигурацией `location`.
