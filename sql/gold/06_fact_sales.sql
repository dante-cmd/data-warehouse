-- gold.fact_sales: hecho de ventas.
-- Grano: una fila por variante de producto dentro de una línea de orden.
-- Upsert por order_item_id (la línea de orden es el identificador del grano).

CREATE TABLE IF NOT EXISTS gold.fact_sales (
    sales_key BIGSERIAL PRIMARY KEY,

    order_id BIGINT NOT NULL,
    order_item_id BIGINT NOT NULL,

    date_key INTEGER NOT NULL,
    customer_key BIGINT,
    product_key BIGINT,
    variant_key BIGINT,

    quantity INTEGER NOT NULL,

    unit_price NUMERIC(12,2) NOT NULL,
    gross_amount NUMERIC(12,2) NOT NULL,
    discount_amount NUMERIC(12,2) NOT NULL,
    net_amount NUMERIC(12,2) NOT NULL,

    CONSTRAINT fact_sales_grain_key UNIQUE (order_item_id)
);

INSERT INTO gold.fact_sales (
    order_id, order_item_id, date_key, customer_key, product_key, variant_key,
    quantity, unit_price, gross_amount, discount_amount, net_amount
)
SELECT
    oi.order_id,
    oi.id AS order_item_id,
    TO_CHAR(o.created_at, 'YYYYMMDD')::INTEGER AS date_key,
    dc.customer_key,
    dp.product_key,
    dv.variant_key,
    oi.quantity,
    oi.unit_price,
    oi.quantity * oi.unit_price AS gross_amount,
    oi.quantity * oi.unit_price - oi.total_price AS discount_amount,
    oi.total_price AS net_amount
FROM silver.cleaned_order_items oi
JOIN silver.cleaned_orders o ON o.id = oi.order_id
LEFT JOIN gold.dim_customer dc ON dc.customer_id = o.user_id
LEFT JOIN gold.dim_product dp ON dp.product_id = oi.product_id
LEFT JOIN gold.dim_variant dv ON dv.variant_id = oi.variant_id
ON CONFLICT (order_item_id) DO UPDATE SET
    order_id = EXCLUDED.order_id,
    date_key = EXCLUDED.date_key,
    customer_key = EXCLUDED.customer_key,
    product_key = EXCLUDED.product_key,
    variant_key = EXCLUDED.variant_key,
    quantity = EXCLUDED.quantity,
    unit_price = EXCLUDED.unit_price,
    gross_amount = EXCLUDED.gross_amount,
    discount_amount = EXCLUDED.discount_amount,
    net_amount = EXCLUDED.net_amount;
