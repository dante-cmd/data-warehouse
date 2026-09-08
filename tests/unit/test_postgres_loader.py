"""Tests unitarios del loader idempotente (forma del SQL de upsert)."""

from unittest.mock import MagicMock, patch

from src.load.postgres_loader import update_watermark, upsert_rows


def _mock_conn():
    conn = MagicMock()
    cursor = MagicMock()
    conn.cursor.return_value.__enter__.return_value = cursor
    return conn, cursor


@patch("src.load.postgres_loader.execute_values")
def test_upsert_builds_idempotent_insert(mock_exec):
    conn, cursor = _mock_conn()
    rows = [{"id": 1, "title": "A"}, {"id": 2, "title": "B"}]

    count = upsert_rows(conn, "bronze.products", rows, ["id"], "batch-1")

    assert count == 2
    _, query, values = mock_exec.call_args.args
    template = mock_exec.call_args.kwargs["template"]

    assert query.startswith("INSERT INTO bronze.products")
    assert "ON CONFLICT (id) DO UPDATE SET" in query
    assert "_batch_id = EXCLUDED._batch_id" in query
    assert "_ingested_at = EXCLUDED._ingested_at" in query
    assert "_source = EXCLUDED._source" in query
    assert "now()" in template
    assert values[0][-2:] == ["postgres_oltp", "batch-1"]


@patch("src.load.postgres_loader.execute_values")
def test_upsert_composite_conflict(mock_exec):
    conn, cursor = _mock_conn()
    rows = [{"cart_id": 1, "product_id": 5, "quantity": 3}]

    upsert_rows(conn, "bronze.cart_items", rows, ["cart_id", "product_id"], "b")

    query = mock_exec.call_args.args[1]
    assert "ON CONFLICT (cart_id, product_id)" in query


@patch("src.load.postgres_loader.execute_values")
def test_upsert_empty_rows_does_nothing(mock_exec):
    conn, cursor = _mock_conn()

    assert upsert_rows(conn, "bronze.products", [], ["id"], "b") == 0
    mock_exec.assert_not_called()
    conn.cursor.assert_not_called()


def test_update_watermark_upserts():
    conn, cursor = _mock_conn()

    update_watermark(conn, "ecommerce_daily", "carts", "2026-09-07")

    query = cursor.execute.call_args.args[0]
    assert "metadata.pipeline_watermarks" in query
    assert "ON CONFLICT (pipeline_name, table_name) DO UPDATE" in query


def test_get_watermark_returns_value():
    from src.load.postgres_loader import get_watermark

    conn, cursor = _mock_conn()
    cursor.fetchone.return_value = ("2026-09-07",)

    assert get_watermark(conn, "ecommerce_daily", "orders") == "2026-09-07"
    query = cursor.execute.call_args.args[0]
    assert "metadata.pipeline_watermarks" in query


def test_get_watermark_returns_none_when_missing():
    from src.load.postgres_loader import get_watermark

    conn, cursor = _mock_conn()
    cursor.fetchone.return_value = None

    assert get_watermark(conn, "ecommerce_daily", "orders") is None
