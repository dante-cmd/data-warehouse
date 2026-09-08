"""Ejecutor de archivos SQL para las transformaciones silver y gold."""

import logging
from pathlib import Path

from psycopg2.extensions import connection as PgConnection

logger = logging.getLogger(__name__)


def run_sql_directory(conn: PgConnection, directory: str | Path) -> list[str]:
    """Ejecuta en orden alfabético los .sql de un directorio.

    Cada archivo corre dentro de su propia transacción: si falla, se revierte
    y se propaga el error para que la tarea falle.
    """
    directory = Path(directory)
    files = sorted(directory.glob("*.sql"))
    if not files:
        raise FileNotFoundError(f"No hay archivos .sql en {directory}")

    executed = []
    for path in files:
        logger.info("Ejecutando %s", path.name)
        try:
            with conn.cursor() as cur:
                cur.execute(path.read_text(encoding="utf-8"))
            conn.commit()
        except Exception:
            conn.rollback()
            logger.exception("Falló la ejecución de %s", path.name)
            raise
        executed.append(path.name)

    logger.info("Ejecutados %s archivos desde %s", len(executed), directory)
    return executed
