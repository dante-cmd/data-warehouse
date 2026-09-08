-- silver.cleaned_payments: pagos válidos con orden existente, proveedor y
-- estado normalizados y montos no negativos.

CREATE TABLE IF NOT EXISTS silver.cleaned_payments (
    id BIGINT PRIMARY KEY,
    order_id BIGINT NOT NULL,
    provider VARCHAR(50) NOT NULL,
    status VARCHAR(30) NOT NULL,
    amount NUMERIC(12,2) NOT NULL,
    currency VARCHAR(3) NOT NULL,
    provider_payment_id VARCHAR(255),
    provider_charge_id VARCHAR(255),
    failure_message TEXT,
    idempotency_key VARCHAR(255),
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_payments;

INSERT INTO silver.cleaned_payments (
    id, order_id, provider, status, amount, currency,
    provider_payment_id, provider_charge_id, failure_message,
    idempotency_key, created_at, updated_at
)
SELECT DISTINCT ON (p.id)
    p.id,
    p.order_id,
    LOWER(TRIM(p.provider)) AS provider,
    LOWER(TRIM(p.status)) AS status,
    p.amount,
    UPPER(TRIM(p.currency)) AS currency,
    p.provider_payment_id,
    p.provider_charge_id,
    p.failure_message,
    p.idempotency_key,
    p.created_at,
    p.updated_at
FROM bronze.payments p
JOIN silver.cleaned_orders o ON o.id = p.order_id
WHERE p.id IS NOT NULL
  AND p.status IS NOT NULL
  AND p.amount IS NOT NULL AND p.amount >= 0
ORDER BY p.id, p._ingested_at DESC;
