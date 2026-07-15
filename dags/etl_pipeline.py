"""DAG ETL completo: API -> PostgreSQL raw -> dbt models -> email."""

import logging
import os
from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator
from airflow.utils.email import send_email

from etl.extract import extract_all
from etl.load import load_raw_data
from etl.transform import transform_all
from etl.utils import get_warehouse_engine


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


def extract_and_load_raw(**context):
    """Extrae datos desde la API, transforma y carga en la capa raw."""
    products, sales = extract_all()
    products_t, sales_t = transform_all(products, sales)

    engine = get_warehouse_engine()
    rows_products, rows_sales = load_raw_data(products_t, sales_t, engine)
    engine.dispose()

    ti = context["ti"]
    ti.xcom_push(key="rows_products", value=rows_products)
    ti.xcom_push(key="rows_sales", value=rows_sales)

    return {
        "rows_products": rows_products,
        "rows_sales": rows_sales,
    }


with DAG(
    dag_id="etl_sales_pipeline",
    default_args={
        "owner": "data-engineering",
        "depends_on_past": False,
        "email": [os.getenv("ALERT_EMAIL", os.getenv("AIRFLOW__SMTP__SMTP_USER", ""))],
        "email_on_failure": False,
        "email_on_retry": False,
        "retries": 1,
        "retry_delay": timedelta(minutes=5),
    },
    description="ETL de ventas desde API pública usando Airflow, Python, PostgreSQL y dbt",
    schedule_interval="@daily",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["etl", "sales", "dbt", "api"],
    on_failure_callback=_notify_failure,
) as dag:

    extract_and_load_task = PythonOperator(
        task_id="extract_and_load_raw",
        python_callable=extract_and_load_raw,
    )

    dbt_run = BashOperator(
        task_id="dbt_run",
        bash_command=(
            "cd /opt/airflow/dbt && "
            "rm -rf /tmp/dbt_target /tmp/dbt_logs && "
            "dbt run --profiles-dir /opt/airflow/dbt "
            "--target-path /tmp/dbt_target --log-path /tmp/dbt_logs "
            "> /tmp/dbt_run.log 2>&1; cat /tmp/dbt_run.log"
        ),
    )

    dbt_test = BashOperator(
        task_id="dbt_test",
        bash_command=(
            "cd /opt/airflow/dbt && "
            "dbt test --profiles-dir /opt/airflow/dbt "
            "--target-path /tmp/dbt_target --log-path /tmp/dbt_logs "
            "> /tmp/dbt_test.log 2>&1; cat /tmp/dbt_test.log"
        ),
    )

    def _send_success_email(**context):
        """Envía email de éxito solo si hay configuración SMTP."""
        smtp_user = os.getenv("AIRFLOW__SMTP__SMTP_USER")
        if not smtp_user:
            logger = logging.getLogger(__name__)
            logger.info("SMTP no configurado; se omite el email de éxito.")
            return

        recipients = os.getenv("ALERT_EMAIL", smtp_user)
        subject = "[Airflow] ETL completado exitosamente"
        html = """
        <h3>El ETL de ventas finalizó correctamente</h3>
        <p>Revisa las tablas en el esquema <b>marts</b> de PostgreSQL.</p>
        """
        send_email(to=recipients, subject=subject, html_content=html)

    success_email = PythonOperator(
        task_id="send_success_email",
        python_callable=_send_success_email,
    )

    extract_and_load_task >> dbt_run >> dbt_test >> success_email
