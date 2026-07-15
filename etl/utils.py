"""Utilidades compartidas para conexión y carga en PostgreSQL."""

import os
import logging
from typing import Optional

import pandas as pd
from sqlalchemy import create_engine
from sqlalchemy.engine import Engine

logger = logging.getLogger(__name__)


def get_warehouse_engine(
    host: Optional[str] = None,
    port: Optional[int] = None,
    user: Optional[str] = None,
    password: Optional[str] = None,
    database: Optional[str] = None,
) -> Engine:
    """Construye el engine SQLAlchemy para la base `warehouse`."""
    host = host or os.getenv("POSTGRES_HOST", "postgres")
    port = port or int(os.getenv("POSTGRES_PORT", "5432"))
    user = user or os.getenv("POSTGRES_USER", "airflow")
    password = password or os.getenv("POSTGRES_PASSWORD", "airflow")
    database = database or os.getenv("POSTGRES_DB", "warehouse")

    conn_str = f"postgresql+psycopg2://{user}:{password}@{host}:{port}/{database}"
    return create_engine(conn_str)


def load_dataframe(
    df: pd.DataFrame,
    table_name: str,
    schema: str,
    engine: Engine,
    if_exists: str = "append",
    index: bool = False,
) -> int:
    """Carga un DataFrame en PostgreSQL y retorna la cantidad de filas escritas."""
    if df.empty:
        logger.warning("DataFrame vacío, no se cargará nada en %s.%s", schema, table_name)
        return 0

    df.to_sql(
        name=table_name,
        schema=schema,
        con=engine,
        if_exists=if_exists,
        index=index,
        method="multi",
    )
    logger.info("Cargadas %s filas en %s.%s", len(df), schema, table_name)
    return len(df)
