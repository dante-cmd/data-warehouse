"""DAG diario ELT: OLTP PostgreSQL -> bronze -> silver -> gold, con validación por capa."""

import logging
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.utils.email import send_email

from src.extract.postgres_extractor import TABLES, extract_table
from src.load.postgres_loader import (
    get_watermark,
    new_batch_id,
    update_watermark,
    upsert_rows,
)
from src.pipeline import record_run_finish, record_run_start, run_dq_check
from src.transform.sql_runner import run_sql_directory
from src.utils.config import get_connection, get_source_connection
from src.utils.logging import configure_logging

configure_logging()
logger = logging.getLogger(__name__)

PIPELINE_NAME = "ecommerce_daily"
SQL_DIR = os.getenv("SQL_DIR", "/opt/airflow/sql")


def _notify_failure(context):
    """Callback para enviar notificación por email ante fallos."""
    smtp_user = os.getenv("AIRFLOW__SMTP__SMTP_USER")
    if not smtp_user:
        return

    dag_run = context.get("dag_run")
    ti = context.get("ti")
    subject = f"[Airflow] Falló el DAG {context['dag'].dag_id}"
    html = f"""
    <h3>El DAG <b>{context['dag'].dag_id}</b> falló</h3>
    <ul>
      <li><b>Run ID:</b> {dag_run.run_id if dag_run else 'N/A'}</li>
      <li><b>Tarea:</b> {ti.task_id if ti else 'N/A'}</li>
      <li><b>Fecha de ejecución:</b> {context.get('execution_date')}</li>
      <li><b>Log:</b> {ti.log_url if ti else 'N/A'}</li>
    </ul>
    """
    recipients = os.getenv("ALERT_EMAIL", smtp_user)
    send_email(to=recipients, subject=subject, html_content=html)


def extract_and_load_bronze(**context):
    """Extrae las 12 tablas del OLTP (incremental por watermark cuando aplica)
    y carga en bronze con upserts idempotentes."""
    batch_id = new_batch_id()
    # Abrimos conexiones a la base de datos destino (data warehouse) y origen (OLTP)
    wh = get_connection()
    src = get_source_connection()

    try:
        # Abrimos un registro de ejecución en metadata.pipeline_runs
        record_run_start(wh, batch_id, PIPELINE_NAME)
        total_extracted = 0
        total_loaded = 0

        for table in TABLES:
            since = get_watermark(wh, PIPELINE_NAME, table.name)
            rows, new_watermark = extract_table(src, table, since)
            total_extracted += len(rows)

            with wh:  # una transacción por tabla
                total_loaded += upsert_rows(
                    wh, f"bronze.{table.name}", rows, table.conflict_cols, batch_id
                )
                if new_watermark is not None:
                    update_watermark(wh, PIPELINE_NAME, table.name, new_watermark)
    except Exception as exc:
        # registramos el fallo en metadata.pipeline_runs y propagamos la excepción
        record_run_finish(wh, batch_id, "FAILED", error_message=str(exc))
        raise
    finally:
        src.close()
        wh.close()

    logger.info("Batch %s: %s extraídos, %s cargados", batch_id, total_extracted, total_loaded)

    ti = context["ti"]
    ti.xcom_push(key="batch_id", value=batch_id)
    ti.xcom_push(key="rows_extracted", value=total_extracted)
    ti.xcom_push(key="rows_loaded", value=total_loaded)


def validate_bronze(**context):
    """Chequeos de calidad sobre la capa bronze; fallan el DAG si hay datos malos."""
    conn = get_connection()
    try:
        run_dq_check(conn, "bronze_orders_id_not_null",
                     "SELECT id FROM bronze.orders WHERE id IS NULL")
        run_dq_check(conn, "bronze_users_id_not_null",
                     "SELECT id FROM bronze.users WHERE id IS NULL")
        run_dq_check(conn, "bronze_products_id_not_null",
                     "SELECT id FROM bronze.products WHERE id IS NULL")
        run_dq_check(conn, "bronze_users_not_empty",
                     "SELECT 1 WHERE (SELECT COUNT(*) FROM bronze.users) = 0")
        run_dq_check(conn, "bronze_products_not_empty",
                     "SELECT 1 WHERE (SELECT COUNT(*) FROM bronze.products) = 0")
    finally:
        conn.close()


def transform_silver(**context):
    """Ejecuta las transformaciones SQL de bronze a silver."""
    conn = get_connection()
    try:
        run_sql_directory(conn, os.path.join(SQL_DIR, "silver"))
    finally:
        conn.close()


def validate_silver(**context):
    """Chequeos de calidad sobre la capa silver."""
    conn = get_connection()
    try:
        run_dq_check(conn, "silver_orders_unique_id",
                     "SELECT id FROM silver.cleaned_orders GROUP BY id HAVING COUNT(*) > 1")
        run_dq_check(conn, "silver_order_items_order_fk",
                     "SELECT oi.id FROM silver.cleaned_order_items oi "
                     "LEFT JOIN silver.cleaned_orders o ON o.id = oi.order_id "
                     "WHERE o.id IS NULL")
        run_dq_check(conn, "silver_payments_order_fk",
                     "SELECT p.id FROM silver.cleaned_payments p "
                     "LEFT JOIN silver.cleaned_orders o ON o.id = p.order_id "
                     "WHERE o.id IS NULL")
        run_dq_check(conn, "silver_reviews_rating_range",
                     "SELECT id FROM silver.cleaned_reviews WHERE rating NOT BETWEEN 1 AND 5")
        run_dq_check(conn, "silver_order_items_quantity_positive",
                     "SELECT id FROM silver.cleaned_order_items WHERE quantity <= 0")
        run_dq_check(conn, "silver_orders_total_non_negative",
                     "SELECT id FROM silver.cleaned_orders WHERE total < 0")
    finally:
        conn.close()


def transform_gold(**context):
    """Ejecuta las transformaciones SQL de silver a gold (modelo dimensional)."""
    conn = get_connection()
    try:
        run_sql_directory(conn, os.path.join(SQL_DIR, "gold"))
    finally:
        conn.close()


def validate_gold(**context):
    """Chequeos de calidad sobre la capa gold."""
    conn = get_connection()
    try:
        run_dq_check(conn, "gold_fact_sales_grain_unique",
                     "SELECT order_item_id FROM gold.fact_sales "
                     "GROUP BY order_item_id HAVING COUNT(*) > 1")
        run_dq_check(conn, "gold_fact_sales_date_fk",
                     "SELECT f.sales_key FROM gold.fact_sales f "
                     "LEFT JOIN gold.dim_date d ON d.date_key = f.date_key "
                     "WHERE d.date_key IS NULL")
        run_dq_check(conn, "gold_fact_sales_customer_fk",
                     "SELECT f.sales_key FROM gold.fact_sales f "
                     "LEFT JOIN gold.dim_customer c ON c.customer_key = f.customer_key "
                     "WHERE c.customer_key IS NULL")
        run_dq_check(conn, "gold_fact_sales_amounts_non_negative",
                     "SELECT sales_key FROM gold.fact_sales WHERE net_amount < 0")
        run_dq_check(conn, "gold_fact_payments_amount_non_negative",
                     "SELECT payment_key FROM gold.fact_payments WHERE amount < 0")
    finally:
        conn.close()


def publish(**context):
    """Cierra el registro de la ejecución y notifica el éxito."""
    ti = context["ti"]
    batch_id = ti.xcom_pull(task_ids="load_bronze", key="batch_id")
    rows_extracted = ti.xcom_pull(task_ids="load_bronze", key="rows_extracted")
    rows_loaded = ti.xcom_pull(task_ids="load_bronze", key="rows_loaded")

    conn = get_connection()
    try:
        record_run_finish(conn, batch_id, "SUCCESS",
                          rows_extracted=rows_extracted, rows_loaded=rows_loaded)
    finally:
        conn.close()

    smtp_user = os.getenv("AIRFLOW__SMTP__SMTP_USER")
    if not smtp_user:
        logger.info("SMTP no configurado; se omite el email de éxito.")
        return

    recipients = os.getenv("ALERT_EMAIL", smtp_user)
    send_email(
        to=recipients,
        subject="[Airflow] ecommerce_daily completado exitosamente",
        html_content=f"""
        <h3>El pipeline ecommerce_daily finalizó correctamente</h3>
        <ul>
          <li><b>Batch:</b> {batch_id}</li>
          <li><b>Filas extraídas:</b> {rows_extracted}</li>
          <li><b>Filas cargadas:</b> {rows_loaded}</li>
        </ul>
        <p>Datos disponibles en el esquema <b>gold</b> de PostgreSQL.</p>
        """,
    )


with DAG(
    dag_id="ecommerce_daily",
    default_args={
        "owner": "data-engineering",
        "depends_on_past": False,
        "email": [os.getenv("ALERT_EMAIL", os.getenv("AIRFLOW__SMTP__SMTP_USER", ""))],
        "email_on_failure": False,
        "email_on_retry": False,
        "retries": 1,
        "retry_delay": timedelta(minutes=5),
    },
    description="ELT diario: OLTP PostgreSQL -> bronze -> silver -> gold con validación por capa",
    schedule="0 2 * * *",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["elt", "ecommerce", "medallion", "postgres"],
    on_failure_callback=_notify_failure,
) as dag:

    load_bronze_task = PythonOperator(
        task_id="load_bronze",
        python_callable=extract_and_load_bronze,
    )

    validate_bronze_task = PythonOperator(
        task_id="validate_bronze",
        python_callable=validate_bronze,
    )

    transform_silver_task = PythonOperator(
        task_id="transform_silver",
        python_callable=transform_silver,
    )

    validate_silver_task = PythonOperator(
        task_id="validate_silver",
        python_callable=validate_silver,
    )

    transform_gold_task = PythonOperator(
        task_id="transform_gold",
        python_callable=transform_gold,
    )

    validate_gold_task = PythonOperator(
        task_id="validate_gold",
        python_callable=validate_gold,
    )

    publish_task = PythonOperator(
        task_id="publish",
        python_callable=publish,
    )

    (load_bronze_task
     >> validate_bronze_task
     >> transform_silver_task
     >> validate_silver_task
     >> transform_gold_task
     >> validate_gold_task
     >> publish_task)
