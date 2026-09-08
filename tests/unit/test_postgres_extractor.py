"""Tests unitarios del extractor incremental sobre PostgreSQL OLTP."""

from datetime import datetime, timezone
from unittest.mock import MagicMock, patch

from src.extract.postgres_extractor import TABLES, TableConfig, extract_table

USERS = next(t for t in TABLES if t.name == "users")
ADDRESSES = next(t for t in TABLES if t.name == "addresses")


def _mock_conn(rows):
    conn = MagicMock()
    cursor = MagicMock()
    cursor.fetchall.return_value = rows
    conn.cursor.return_value.__enter__.return_value = cursor
    return conn, cursor


def test_tables_cover_all_source_entities():
    expected = {
        "users", "addresses", "categories", "products", "product_variants",
        "product_images", "reviews", "carts", "cart_items",
        "orders", "order_items", "payments",
    }
    assert {t.name for t in TABLES} == expected


def test_extract_full_first_run():
    rows = [{"id": 1, "updated_at": datetime(2026, 9, 1, tzinfo=timezone.utc)}]
    conn, cursor = _mock_conn(rows)

    result, watermark = extract_table(conn, USERS, since=None)

    query = cursor.execute.call_args.args[0]
    params = cursor.execute.call_args.args[1]
    assert "WHERE" not in query
    assert "FROM users" in query
    assert params == ()
    assert result == rows
    assert watermark == datetime(2026, 9, 1, tzinfo=timezone.utc)


def test_extract_incremental_with_watermark():
    rows = [{"id": 2, "updated_at": datetime(2026, 9, 7, tzinfo=timezone.utc)}]
    conn, cursor = _mock_conn(rows)
    since = datetime(2026, 9, 1, tzinfo=timezone.utc)

    result, watermark = extract_table(conn, USERS, since=since)

    query = cursor.execute.call_args.args[0]
    params = cursor.execute.call_args.args[1]
    assert "WHERE updated_at > %s" in query
    assert params == (since,)
    assert watermark == datetime(2026, 9, 7, tzinfo=timezone.utc)


def test_extract_no_rows_keeps_no_new_watermark():
    conn, cursor = _mock_conn([])

    result, watermark = extract_table(conn, USERS, since=datetime(2026, 9, 1))

    assert result == []
    assert watermark is None


def test_extract_table_without_watermark_col_is_always_full():
    conn, cursor = _mock_conn([{"id": 1}])

    extract_table(conn, ADDRESSES, since=datetime(2026, 9, 1))

    query = cursor.execute.call_args.args[0]
    assert "WHERE" not in query


def test_watermark_is_max_of_extracted_rows():
    rows = [
        {"id": 1, "updated_at": datetime(2026, 9, 5, tzinfo=timezone.utc)},
        {"id": 2, "updated_at": datetime(2026, 9, 8, tzinfo=timezone.utc)},
        {"id": 3, "updated_at": datetime(2026, 9, 6, tzinfo=timezone.utc)},
    ]
    conn, _ = _mock_conn(rows)

    _, watermark = extract_table(conn, USERS)

    assert watermark == datetime(2026, 9, 8, tzinfo=timezone.utc)


def test_sensitive_columns_are_excluded():
    users_cols = " ".join(USERS.columns)
    assert "hashed_password" not in users_cols
