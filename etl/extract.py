"""Extracción de datos desde API pública (FakeStoreAPI)."""

import logging
from datetime import datetime, timedelta
from typing import Tuple

import pandas as pd
import requests

logger = logging.getLogger(__name__)

API_BASE_URL = "https://fakestoreapi.com"


def _fetch(endpoint: str) -> list:
    """Realiza una petición GET y retorna el JSON parseado."""
    url = f"{API_BASE_URL}/{endpoint}"
    logger.info("Extrayendo datos desde %s", url)
    response = requests.get(url, timeout=30)
    response.raise_for_status()
    return response.json()


def extract_products() -> pd.DataFrame:
    """Extrae el catálogo de productos desde la API."""
    data = _fetch("products")
    df = pd.DataFrame(data)
    df = df[["id", "title", "category", "price"]].copy()
    df.columns = ["product_id", "product_name", "category", "price"]
    df["product_id"] = df["product_id"].astype(str)
    logger.info("Extraídos %s productos", len(df))
    return df


def extract_carts() -> pd.DataFrame:
    """Extrae los carritos (ventas) desde la API."""
    data = _fetch("carts")
    records = []
    base_date = datetime.now() - timedelta(days=len(data))

    for idx, cart in enumerate(data):
        for item in cart.get("products", []):
            records.append(
                {
                    "sale_id": str(cart.get("id")),
                    "product_id": str(item.get("productId")),
                    "quantity": int(item.get("quantity", 1)),
                    "sale_date": (base_date + timedelta(days=idx)).isoformat(),
                    "customer_email": f"customer_{cart.get('id')}@example.com",
                }
            )

    df = pd.DataFrame(records)
    logger.info("Extraídos %s registros de ventas", len(df))
    return df


def extract_all() -> Tuple[pd.DataFrame, pd.DataFrame]:
    """Retorna productos y ventas extraídas de la API."""
    products = extract_products()
    sales = extract_carts()
    return products, sales
