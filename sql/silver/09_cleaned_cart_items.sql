-- silver.cleaned_cart_items: ítems de carrito válidos (quantity > 0) con
-- carrito y variante existentes.

CREATE TABLE IF NOT EXISTS silver.cleaned_cart_items (
    id BIGINT PRIMARY KEY,
    cart_id BIGINT NOT NULL,
    variant_id BIGINT NOT NULL,
    quantity INTEGER NOT NULL,
    added_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_cart_items;

INSERT INTO silver.cleaned_cart_items (id, cart_id, variant_id, quantity, added_at)
SELECT DISTINCT ON (ci.id)
    ci.id,
    ci.cart_id,
    ci.variant_id,
    ci.quantity,
    ci.added_at
FROM bronze.cart_items ci
JOIN silver.cleaned_carts c ON c.id = ci.cart_id
JOIN silver.cleaned_product_variants v ON v.id = ci.variant_id
WHERE ci.id IS NOT NULL
  AND ci.quantity IS NOT NULL
  AND ci.quantity > 0
ORDER BY ci.id, ci._ingested_at DESC;
