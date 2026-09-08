"""Extracción incremental desde la base PostgreSQL OLTP de e-commerce.

Cada tabla se extrae completa la primera vez; en ejecuciones posteriores solo
se leen los registros con ``updated_at`` (o la columna watermark definida)
posterior al último watermark registrado. Las tablas sin columna de tiempo se
reextraen completas en cada ejecución (la carga es idempotente via upsert).
"""

import logging
from dataclasses import dataclass
from datetime import datetime
from typing import Any

from psycopg2.extras import RealDictCursor
from psycopg2.extensions import connection as PgConnection

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class TableConfig:
    name: str
    columns: tuple[str, ...]
    conflict_cols: tuple[str, ...]
    watermark_col: str | None = None


# Columnas explícitas (nunca SELECT *): hashed_password queda excluido de
# forma deliberada por ser un dato sensible sin valor analítico.
TABLES: tuple[TableConfig, ...] = (
    TableConfig(
        name="users",
        columns=(
            "id", "email", "first_name", "last_name", "phone", "avatar_url",
            "role", "is_active", "is_verified", "created_at", "updated_at",
        ),
        conflict_cols=("id",),
        watermark_col="updated_at",
    ),
    TableConfig(
        name="addresses",
        columns=(
            "id", "user_id", "label", "street", "city", "state",
            "postal_code", "country", "is_default",
        ),
        conflict_cols=("id",),
    ),
    TableConfig(
        name="categories",
        columns=("id", "name", "slug", "description", "parent_id", "is_active"),
        conflict_cols=("id",),
    ),
    TableConfig(
        name="products",
        columns=(
            "id", "name", "slug", "description", "category_id", "base_price",
            "is_active", "rating_average", "rating_count", "created_at", "updated_at",
        ),
        conflict_cols=("id",),
        watermark_col="updated_at",
    ),
    TableConfig(
        name="product_variants",
        columns=(
            "id", "product_id", "sku", "size", "color",
            "price_adjustment", "stock_quantity", "is_active",
        ),
        conflict_cols=("id",),
    ),
    TableConfig(
        name="product_images",
        columns=("id", "product_id", "url", "is_primary", '"order" AS image_order'),
        conflict_cols=("id",),
    ),
    TableConfig(
        name="reviews",
        columns=(
            "id", "product_id", "user_id", "rating", "comment",
            "is_verified_purchase", "created_at",
        ),
        conflict_cols=("id",),
        watermark_col="created_at",
    ),
    TableConfig(
        name="carts",
        columns=("id", "user_id", "session_id", "created_at", "updated_at"),
        conflict_cols=("id",),
        watermark_col="updated_at",
    ),
    TableConfig(
        name="cart_items",
        columns=("id", "cart_id", "variant_id", "quantity", "added_at"),
        conflict_cols=("id",),
        watermark_col="added_at",
    ),
    TableConfig(
        name="orders",
        columns=(
            "id", "user_id", "status", "shipping_address", "subtotal",
            "shipping_cost", "tax_amount", "discount_amount", "total",
            "coupon_code", "notes", "created_at", "updated_at",
        ),
        conflict_cols=("id",),
        watermark_col="updated_at",
    ),
    TableConfig(
        name="order_items",
        columns=(
            "id", "order_id", "product_id", "variant_id", "product_name",
            "variant_name", "unit_price", "quantity", "total_price",
        ),
        conflict_cols=("id",),
    ),
    TableConfig(
        name="payments",
        columns=(
            "id", "order_id", "provider", "status", "amount", "currency",
            "provider_payment_id", "provider_charge_id", "failure_message",
            "idempotency_key", "created_at", "updated_at",
        ),
        conflict_cols=("id",),
        watermark_col="updated_at",
    ),
)


def extract_table(
    conn: PgConnection,
    table: TableConfig,
    since: datetime | None = None,
) -> tuple[list[dict[str, Any]], datetime | None]:
    """Extrae filas de una tabla del origen.

    Si la tabla tiene watermark_col y existe un watermark previo, solo extrae
    los registros modificados desde entonces. Retorna las filas y el nuevo
    watermark (máximo de la columna watermark entre las filas extraídas).
    """
    columns = ", ".join(table.columns)
    query = f"SELECT {columns} FROM {table.name}"
    params: tuple[Any, ...] = ()

    if table.watermark_col and since is not None:
        query += f" WHERE {table.watermark_col} > %s"
        params = (since,)

    with conn.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(query, params)
        rows = [dict(row) for row in cur.fetchall()]

    new_watermark = None
    if table.watermark_col and rows:
        new_watermark = max(row[table.watermark_col] for row in rows)

    logger.info(
        "Extraídas %s filas de %s (incremental: %s)",
        len(rows), table.name, table.watermark_col if since is not None else "completa",
    )
    return rows, new_watermark
