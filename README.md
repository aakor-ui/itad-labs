# ITAD Labs

Сквозной учебный data-проект курса «Информационные технологии анализа данных».
Исполнители: Пинчук А. И., Коротких А. А., группа ИВТ-241.

## Документы проекта

**Итоговый отчёт по проекту — [docs/final_report.md](docs/final_report.md)** (данные, витрина,
результат, автоматизация в dbt и Airflow, скриншоты).

- [Project Brief](docs/project_brief.md) — вопрос, единица анализа, метрики и срезы (ЛР № 1).
- [Отчёт о качестве данных](docs/data_quality_report.md) — правила R1–R5 (ЛР № 3).
- [Описание витрины](docs/mart.md) — модель, ключ, меры и маппинг полей (ЛР № 4).
- [Метрики](docs/metrics.md) — определения метрик и проверки (ЛР № 5).
- [Происхождение данных](docs/lineage.md) — схема, маршрут метрики, влияние изменения (ЛР № 6).
- [Визуальный анализ](docs/visual_analysis.md) — четыре графика и выводы (ЛР № 7).

## Контур данных

```text
Источник → raw в SeaweedFS → staging → mart → анализ и отчёт.
```

SeaweedFS хранит файлы. Airflow ожидает и скачивает HTTP-источник. PostgreSQL используется только как база метаданных
Airflow. DuckDB читает и записывает Parquet-объекты в SeaweedFS, а dbt задаёт SQL-модели. dbt запускается через `uv`, а не
как отдельный Docker-сервис.

SeaweedFS работает в одном контейнере в режиме `weed mini`. При запуске entrypoint готовит права тома и
переключается на пользователя `seaweed`, а `S3_BUCKET=raw,staging,mart` обеспечивает создание недостающих бакетов.
Существующие объекты сохраняются. Healthcheck проверяет подписанным S3-запросом доступность каждого бакета.
Размер внутренних томов SeaweedFS задан равным 256 МиБ, чтобы на небольшом локальном диске хватало томов для
служебных данных и всех трёх бакетов. Это не ограничение общего размера бакета.

После успешной проверки airflow scheduler применяет миграции метабазы и создаёт администратора из `.env`, затем начинает
работу. Airflow webserver запускается после успешной проверки heartbeat scheduler. Отдельные init-сервисы не нужны.

Используются стандартные порты SeaweedFS: S3 API доступен на `http://localhost:8333`, а файловый интерфейс — по адресу
`http://localhost:8888/buckets/`; в нём видны бакеты и их объекты. На хосте используются `S3_ENDPOINT`,
`S3_ACCESS_KEY` и `S3_SECRET_KEY` из `.env`, а Airflow получает подключение `s3_conn` с адресом
`http://seaweedfs:8333` внутри сети Compose.

## Команды

Команды ниже работают одинаково в PowerShell, macOS и Linux. Для `dbt` предварительно скопируйте
`dbt/profiles.yml.example` в `dbt/profiles.yml`.

```bash
uv run ruff check .

docker compose up --build -d
uv run --env-file .env dbt debug --project-dir dbt --profiles-dir dbt
uv run --env-file .env dbt build --project-dir dbt --profiles-dir dbt
uv run --env-file .env dbt docs generate --project-dir dbt --profiles-dir dbt
uv run --env-file .env dbt docs serve --project-dir dbt --profiles-dir dbt --port 8081
uv run --env-file .env python scripts/read_raw.py --path "s3://raw/green_tripdata/ingested_on=2026-01-01/green_tripdata_2025-01.parquet"
docker compose down
```

## Автоматизация (ЛР № 8)

Загрузка и сборка разнесены по двум DAG'ам, которые используют одну логическую дату:

- `ingest_raw` — `HttpSensor` проверяет источник и кладёт файл в `s3://raw/owid_energy/ingested_on=<дата>/`;
- `build_dbt_models` — `ExternalTaskSensor` и `S3KeySensor` ждут готовности этих данных, затем
  `dbt build` собирает staging, витрину и метрики, а `dbt docs generate` формирует документацию
  с графом происхождения.

```bash
# одна логическая дата для обоих дагов
docker compose exec airflow-scheduler airflow dags unpause ingest_raw
docker compose exec airflow-scheduler airflow dags trigger ingest_raw -e "2026-10-06T00:00:00+00:00"
docker compose exec airflow-scheduler airflow dags unpause build_dbt_models
docker compose exec airflow-scheduler airflow dags trigger build_dbt_models -e "2026-10-06T00:00:00+00:00"
```

Airflow UI доступен на `http://localhost:8080` (`airflow` / пароль из `.env`), документация dbt —
на `http://localhost:8081`. Модели dbt материализуются в
`s3://staging/dbt/owid_energy/source_ingested_on=<дата>/` и
`s3://mart/dbt/owid_energy/source_ingested_on=<дата>/`.

## Структура

- `config/` — будущие правила качества.
- `data/source/` — неизменяемые Git-снимки для ручного fallback.
- `airflow/dags/` — DAG'и оркестрации.
- `src/` — код ingestion, проверки и анализа.
- `scripts/` — кроссплатформенные точки входа для локальных проверок.
- `dbt/` — dbt-модели, материализуемые во внешние Parquet-файлы SeaweedFS.
- `infra/` — место для инфраструктурных материалов следующих лабораторных работ.
