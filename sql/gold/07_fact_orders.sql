-- gold.fact_orders: hecho de órdenes.
-- Grano: una fila por orden. Upsert por order_id (el estado cambia con el tiempo).

CREATE TABLE IF NOT EXISTS gold.fact_orders (
    order_key BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL UNIQUE,
    date_key INTEGER NOT NULL,
    customer_key BIGINT,
    status VARCHAR(30) NOT NULL,
    subtotal NUMERIC(12,2) NOT NULL,
    shipping_cost NUMERIC(12,2) NOT NULL,
    tax_amount NUMERIC(12,2) NOT NULL,
    discount_amount NUMERIC(12,2) NOT NULL,
    total NUMERIC(12,2) NOT NULL,
    coupon_code VARCHAR(50)
);

INSERT INTO gold.fact_orders (
    order_id, date_key, customer_key, status,
    subtotal, shipping_cost, tax_amount, discount_amount, total, coupon_code
)
SELECT
    o.id,
    TO_CHAR(o.created_at, 'YYYYMMDD')::INTEGER AS date_key,
    dc.customer_key,
    o.status,
    o.subtotal,
    o.shipping_cost,
    o.tax_amount,
    o.discount_amount,
    o.total,
    o.coupon_code
FROM silver.cleaned_orders o
LEFT JOIN gold.dim_customer dc ON dc.customer_id = o.user_id
ON CONFLICT (order_id) DO UPDATE SET
    date_key = EXCLUDED.date_key,
    customer_key = EXCLUDED.customer_key,
    status = EXCLUDED.status,
    subtotal = EXCLUDED.subtotal,
    shipping_cost = EXCLUDED.shipping_cost,
    tax_amount = EXCLUDED.tax_amount,
    discount_amount = EXCLUDED.discount_amount,
    total = EXCLUDED.total,
    coupon_code = EXCLUDED.coupon_code;
