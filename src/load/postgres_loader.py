"""Carga idempotente en la capa bronze con metadatos de ingesta."""

import logging
import uuid
from typing import Any, Sequence

from psycopg2.extras import execute_values
from psycopg2.extensions import connection as PgConnection

logger = logging.getLogger(__name__)

SOURCE_NAME = "postgres_oltp"


def new_batch_id() -> str:
    """Genera el identificador de lote para una ejecución de ingesta."""
    return str(uuid.uuid4())


def upsert_rows(
    conn: PgConnection,
    table: str,
    rows: Sequence[dict[str, Any]],
    conflict_cols: Sequence[str],
    batch_id: str,
    source: str = SOURCE_NAME,
) -> int:
    """Inserta/actualiza filas en bronze.* de forma idempotente.

    Cada fila recibe los metadatos de ingesta (_ingested_at, _source,
    _batch_id) y el conflicto sobre las claves de negocio dispara un UPDATE,
    por lo que reejecutar el pipeline no duplica datos.
    """
    if not rows:
        logger.warning("Sin filas para cargar en %s", table)
        return 0

    columns = list(rows[0].keys())
    all_columns = columns + ["_ingested_at", "_source", "_batch_id"]
    updates = ", ".join(f"{col} = EXCLUDED.{col}" for col in all_columns)
    conflict = ", ".join(conflict_cols)

    query = (
        f"INSERT INTO {table} ({', '.join(all_columns)}) VALUES %s "
        f"ON CONFLICT ({conflict}) DO UPDATE SET {updates}"
    )
    values = [[row.get(col) for col in columns] + [source, batch_id] for row in rows]
    # now() se resuelve en PostgreSQL vía el template de execute_values.
    template = "(" + ", ".join(["%s"] * len(columns)) + ", now(), %s, %s)"

    with conn.cursor() as cur:
        execute_values(cur, query, values, template=template)

    logger.info("Upsert de %s filas en %s (batch %s)", len(rows), table, batch_id)
    return len(rows)


def get_watermark(conn: PgConnection, pipeline_name: str, table_name: str) -> Any:
    """Retorna el último watermark registrado para una tabla (o None)."""
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT last_watermark
            FROM metadata.pipeline_watermarks
            WHERE pipeline_name = %s AND table_name = %s
            """,
            (pipeline_name, table_name),
        )
        row = cur.fetchone()
    return row[0] if row else None


def update_watermark(
    conn: PgConnection,
    pipeline_name: str,
    table_name: str,
    watermark: Any,
) -> None:
    """Actualiza el watermark de extracción incremental de una tabla."""
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO metadata.pipeline_watermarks
                (pipeline_name, table_name, last_watermark, updated_at)
            VALUES (%s, %s, %s, now())
            ON CONFLICT (pipeline_name, table_name) DO UPDATE SET
                last_watermark = EXCLUDED.last_watermark,
                updated_at = now()
            """,
            (pipeline_name, table_name, watermark),
        )
