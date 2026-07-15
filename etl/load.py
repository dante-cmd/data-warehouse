"""Carga de datos transformados en la capa raw del data warehouse."""

import logging
from typing import Tuple

import pandas as pd
from sqlalchemy.engine import Engine

from etl.utils import load_dataframe

logger = logging.getLogger(__name__)


def load_raw_data(
    products: pd.DataFrame,
    sales: pd.DataFrame,
    engine: Engine,
) -> Tuple[int, int]:
    """Carga productos y ventas en el esquema raw del warehouse."""
    with engine.begin() as conn:
        conn.execute("TRUNCATE TABLE raw.raw_products RESTART IDENTITY CASCADE")
        conn.execute("TRUNCATE TABLE raw.raw_sales RESTART IDENTITY CASCADE")
        logger.info("Tablas raw truncadas")

    rows_products = load_dataframe(
        df=products,
        table_name="raw_products",
        schema="raw",
        engine=engine,
        if_exists="append",
    )
    rows_sales = load_dataframe(
        df=sales,
        table_name="raw_sales",
        schema="raw",
        engine=engine,
        if_exists="append",
    )
    logger.info("Carga completada: %s productos, %s ventas", rows_products, rows_sales)
    return rows_products, rows_sales
