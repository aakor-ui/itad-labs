"""DAG: сборка dbt-моделей после загрузки исходных данных в raw (ЛР № 8).

Логическая дата запуска задаёт снимок данных:
  * `ingest_raw` кладёт файл в `s3://raw/owid_energy/ingested_on=<ds>/`;
  * этот DAG ждёт появления объекта за ту же дату и запускает dbt с
    `--vars '{"source_ingested_on": "<ds>"}'`, поэтому все слои строятся из одного снимка.

Ожидание готовности данных выполнено двумя сенсорами:
  * `ExternalTaskSensor` — ждёт успешного завершения задачи `load_to_raw` DAG `ingest_raw`
    за ту же логическую дату;
  * `S3KeySensor` — проверяет, что объект `raw` действительно появился в SeaweedFS.
"""

from __future__ import annotations

import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.providers.amazon.aws.sensors.s3 import S3KeySensor
from airflow.sensors.external_task import ExternalTaskSensor

DATASET_SLUG = "owid_energy"
SOURCE_FILENAME = "owid-energy-data.csv"
RAW_BUCKET = "raw"
S3_CONN_ID = "s3_conn"
SOURCE_DAG_ID = "ingest_raw"
SOURCE_TASK_ID = "load_to_raw"

PROJECT_ROOT = os.environ.get("PROJECT_ROOT", "/opt/airflow/project")
DBT_DIR = f"{PROJECT_ROOT}/dbt"
DBT_VARS = '{"source_ingested_on": "{{ ds }}", "metrics_year": 2023}'

default_args = {
    "owner": "aakor",
    "retries": 1,
    "retry_delay": timedelta(minutes=2),
}

with DAG(
    dag_id="build_dbt_models",
    description="Сборка dbt-моделей (staging, витрина, метрики) после загрузки raw",
    start_date=datetime(2026, 1, 1),
    schedule="@daily",
    catchup=False,
    default_args=default_args,
    tags=["dbt", "mart"],
) as dag:

    wait_for_ingestion = ExternalTaskSensor(
        task_id="wait_for_ingestion",
        external_dag_id=SOURCE_DAG_ID,
        external_task_id=SOURCE_TASK_ID,
        allowed_states=["success"],
        failed_states=["failed", "upstream_failed", "skipped"],
        poke_interval=30,
        timeout=1800,
        mode="reschedule",
    )

    wait_for_raw_object = S3KeySensor(
        task_id="wait_for_raw_object",
        bucket_name=RAW_BUCKET,
        bucket_key=f"{DATASET_SLUG}/ingested_on={{{{ ds }}}}/{SOURCE_FILENAME}",
        aws_conn_id=S3_CONN_ID,
        poke_interval=30,
        timeout=1800,
        mode="reschedule",
    )

    # Профиль dbt читает ключи S3 из переменных окружения контейнера, поэтому на чистом
    # стенде достаточно примера profiles.yml.example: он копируется при первом запуске.
    ensure_dbt_profile = BashOperator(
        task_id="ensure_dbt_profile",
        bash_command=(
            f"set -e; cd {DBT_DIR}; "
            "if [ ! -f profiles.yml ]; then cp profiles.yml.example profiles.yml; fi; "
            "test -f profiles.yml && echo 'profiles.yml готов'"
        ),
    )

    dbt_build = BashOperator(
        task_id="dbt_build",
        bash_command=(
            f"cd {DBT_DIR} && "
            f"dbt build --project-dir {DBT_DIR} --profiles-dir {DBT_DIR} "
            f"--vars '{DBT_VARS}'"
        ),
    )

    dbt_docs_generate = BashOperator(
        task_id="dbt_docs_generate",
        bash_command=(
            f"cd {DBT_DIR} && "
            f"dbt docs generate --project-dir {DBT_DIR} --profiles-dir {DBT_DIR} "
            f"--vars '{DBT_VARS}'"
        ),
    )

    [wait_for_ingestion, wait_for_raw_object] >> ensure_dbt_profile
    ensure_dbt_profile >> dbt_build >> dbt_docs_generate
