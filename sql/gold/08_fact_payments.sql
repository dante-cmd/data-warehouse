-- gold.fact_payments: hecho de pagos.
-- Grano: una fila por pago (un pago por orden en el modelo origen).
-- Permite analizar revenue, tasa de éxito y fallos por proveedor.

CREATE TABLE IF NOT EXISTS gold.fact_payments (
    payment_key BIGSERIAL PRIMARY KEY,
    payment_id BIGINT NOT NULL UNIQUE,
    order_id BIGINT NOT NULL,
    date_key INTEGER NOT NULL,
    customer_key BIGINT,
    payment_status VARCHAR(30) NOT NULL,
    provider VARCHAR(50) NOT NULL,
    amount NUMERIC(12,2) NOT NULL,
    currency VARCHAR(3) NOT NULL
);

INSERT INTO gold.fact_payments (
    payment_id, order_id, date_key, customer_key,
    payment_status, provider, amount, currency
)
SELECT
    p.id,
    p.order_id,
    TO_CHAR(p.created_at, 'YYYYMMDD')::INTEGER AS date_key,
    dc.customer_key,
    p.status,
    p.provider,
    p.amount,
    p.currency
FROM silver.cleaned_payments p
JOIN silver.cleaned_orders o ON o.id = p.order_id
LEFT JOIN gold.dim_customer dc ON dc.customer_id = o.user_id
ON CONFLICT (payment_id) DO UPDATE SET
    order_id = EXCLUDED.order_id,
    date_key = EXCLUDED.date_key,
    customer_key = EXCLUDED.customer_key,
    payment_status = EXCLUDED.payment_status,
    provider = EXCLUDED.provider,
    amount = EXCLUDED.amount,
    currency = EXCLUDED.currency;
