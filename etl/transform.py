"""Transformaciones ligeras previas a la carga en PostgreSQL."""

import logging
from typing import Tuple

import pandas as pd

logger = logging.getLogger(__name__)


def transform_products(df: pd.DataFrame) -> pd.DataFrame:
    """Limpia y normaliza el catálogo de productos."""
    df = df.copy()
    df["product_name"] = df["product_name"].str.strip().str.title()
    df["category"] = df["category"].str.strip().str.lower()
    df["price"] = pd.to_numeric(df["price"], errors="coerce").fillna(0).round(2)
    df = df.drop_duplicates(subset=["product_id"])
    logger.info("Transformados %s productos", len(df))
    return df


def transform_sales(sales_df: pd.DataFrame, products_df: pd.DataFrame) -> pd.DataFrame:
    """Enriquece las ventas con precio de producto y limpía datos."""
    sales = sales_df.copy()
    products = products_df.copy()

    sales["quantity"] = pd.to_numeric(sales["quantity"], errors="coerce").fillna(1).astype(int)
    sales = sales[sales["quantity"] > 0]

    # Enriquece con precio del catálogo.
    sales = sales.merge(
        products[["product_id", "price"]],
        on="product_id",
        how="left",
    )
    sales["price"] = sales["price"].fillna(0).round(2)

    # Elimina ventas sin producto válido.
    valid_products = set(products["product_id"].unique())
    sales = sales[sales["product_id"].isin(valid_products)]

    sales["sale_date"] = pd.to_datetime(sales["sale_date"], errors="coerce")
    sales = sales.dropna(subset=["sale_date"])
    sales = sales.drop_duplicates(subset=["sale_id", "product_id"])

    sales = sales[["sale_id", "product_id", "quantity", "price", "sale_date", "customer_email"]]
    logger.info("Transformados %s registros de ventas", len(sales))
    return sales


def transform_all(
    products: pd.DataFrame, sales: pd.DataFrame
) -> Tuple[pd.DataFrame, pd.DataFrame]:
    """Ejecuta las transformaciones y retorna productos y ventas listos para carga."""
    products_t = transform_products(products)
    sales_t = transform_sales(sales, products_t)
    return products_t, sales_t
