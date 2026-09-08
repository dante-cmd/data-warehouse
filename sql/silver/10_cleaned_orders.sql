-- silver.cleaned_orders: órdenes limpias con usuario existente, estado
-- normalizado y montos no negativos.

CREATE TABLE IF NOT EXISTS silver.cleaned_orders (
    id BIGINT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    status VARCHAR(30) NOT NULL,
    shipping_address TEXT,
    subtotal NUMERIC(12,2) NOT NULL,
    shipping_cost NUMERIC(12,2) NOT NULL,
    tax_amount NUMERIC(12,2) NOT NULL,
    discount_amount NUMERIC(12,2) NOT NULL,
    total NUMERIC(12,2) NOT NULL,
    coupon_code VARCHAR(50),
    notes TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_orders;

INSERT INTO silver.cleaned_orders (
    id, user_id, status, shipping_address, subtotal, shipping_cost,
    tax_amount, discount_amount, total, coupon_code, notes, created_at, updated_at
)
SELECT DISTINCT ON (o.id)
    o.id,
    o.user_id,
    LOWER(TRIM(o.status)) AS status,
    o.shipping_address,
    o.subtotal,
    COALESCE(o.shipping_cost, 0) AS shipping_cost,
    COALESCE(o.tax_amount, 0) AS tax_amount,
    COALESCE(o.discount_amount, 0) AS discount_amount,
    o.total,
    NULLIF(TRIM(o.coupon_code), '') AS coupon_code,
    o.notes,
    o.created_at,
    o.updated_at
FROM bronze.orders o
JOIN silver.cleaned_users u ON u.id = o.user_id
WHERE o.id IS NOT NULL
  AND o.status IS NOT NULL
  AND o.subtotal IS NOT NULL AND o.subtotal >= 0
  AND o.total IS NOT NULL AND o.total >= 0
ORDER BY o.id, o._ingested_at DESC;
