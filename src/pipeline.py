"""Registro de ejecuciones del pipeline en metadata.pipeline_runs."""

import logging
from typing import Any
from psycopg2.extensions import connection as PgConnection

logger = logging.getLogger(__name__)


def record_run_start(conn: PgConnection, run_id: str, pipeline_name: str) -> None:
    """Abre un registro de ejecución con estado RUNNING."""
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO metadata.pipeline_runs (run_id, pipeline_name, started_at, status)
            VALUES (%s, %s, now(), 'RUNNING')
            ON CONFLICT (run_id) DO NOTHING
            """,
            (run_id, pipeline_name),
        )
    conn.commit()


def record_run_finish(
    conn: PgConnection,
    run_id: str,
    status: str,
    rows_extracted: int | None = None,
    rows_loaded: int | None = None,
    rows_rejected: int | None = None,
    error_message: str | None = None,
) -> None:
    """Cierra el registro de ejecución con estado y métricas finales."""
    with conn.cursor() as cur:
        cur.execute(
            """
            UPDATE metadata.pipeline_runs
            SET finished_at = now(),
                status = %s,
                rows_extracted = %s,
                rows_loaded = %s,
                rows_rejected = %s,
                error_message = %s
            WHERE run_id = %s
            """,
            (status, rows_extracted, rows_loaded, rows_rejected, error_message, run_id),
        )
    conn.commit()


def run_dq_check(conn: PgConnection, name: str, query: str, params: tuple[Any, ...] = ()) -> None:
    """Ejecuta un chequeo de calidad; la consulta debe retornar 0 filas malas.

    Si retorna filas, se lanza una excepción para que falle la tarea/DAG.
    """
    with conn.cursor() as cur:
        cur.execute(query, params)
        failures = cur.fetchall()

    if failures:
        raise ValueError(
            f"Chequeo de calidad '{name}' falló con {len(failures)} filas: "
            f"{failures[:5]}"
        )
    logger.info("Chequeo de calidad '%s' OK", name)
