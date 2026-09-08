-- gold.fact_cart_items: hecho de ítems en carritos.
-- Grano: una fila por variante agregada a un carrito.
-- Permite analizar abandono de carrito, productos populares y tamaño de carrito.

CREATE TABLE IF NOT EXISTS gold.fact_cart_items (
    cart_item_key BIGSERIAL PRIMARY KEY,
    cart_item_id BIGINT NOT NULL UNIQUE,
    cart_id BIGINT NOT NULL,
    date_key INTEGER,
    customer_key BIGINT,
    variant_key BIGINT,
    quantity INTEGER NOT NULL
);

INSERT INTO gold.fact_cart_items (
    cart_item_id, cart_id, date_key, customer_key, variant_key, quantity
)
SELECT
    ci.id,
    ci.cart_id,
    TO_CHAR(ci.added_at, 'YYYYMMDD')::INTEGER AS date_key,
    dc.customer_key,
    dv.variant_key,
    ci.quantity
FROM silver.cleaned_cart_items ci
JOIN silver.cleaned_carts c ON c.id = ci.cart_id
LEFT JOIN gold.dim_customer dc ON dc.customer_id = c.user_id
LEFT JOIN gold.dim_variant dv ON dv.variant_id = ci.variant_id
ON CONFLICT (cart_item_id) DO UPDATE SET
    cart_id = EXCLUDED.cart_id,
    date_key = EXCLUDED.date_key,
    customer_key = EXCLUDED.customer_key,
    variant_key = EXCLUDED.variant_key,
    quantity = EXCLUDED.quantity;
