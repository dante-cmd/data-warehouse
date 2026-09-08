-- silver.cleaned_order_items: líneas de orden válidas con orden y producto
-- existentes; la variante es opcional pero si existe debe ser válida.

CREATE TABLE IF NOT EXISTS silver.cleaned_order_items (
    id BIGINT PRIMARY KEY,
    order_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    variant_id BIGINT,
    product_name VARCHAR(255) NOT NULL,
    variant_name VARCHAR(255),
    unit_price NUMERIC(12,2) NOT NULL,
    quantity INTEGER NOT NULL,
    total_price NUMERIC(12,2) NOT NULL
);

TRUNCATE TABLE silver.cleaned_order_items;

INSERT INTO silver.cleaned_order_items (
    id, order_id, product_id, variant_id, product_name,
    variant_name, unit_price, quantity, total_price
)
SELECT DISTINCT ON (oi.id)
    oi.id,
    oi.order_id,
    oi.product_id,
    oi.variant_id,
    TRIM(oi.product_name) AS product_name,
    TRIM(oi.variant_name) AS variant_name,
    oi.unit_price,
    oi.quantity,
    oi.total_price
FROM bronze.order_items oi
JOIN silver.cleaned_orders o ON o.id = oi.order_id
JOIN silver.cleaned_products p ON p.id = oi.product_id
WHERE oi.id IS NOT NULL
  AND oi.quantity IS NOT NULL AND oi.quantity > 0
  AND oi.unit_price IS NOT NULL AND oi.unit_price >= 0
  AND oi.total_price IS NOT NULL AND oi.total_price >= 0
  AND (oi.variant_id IS NULL OR EXISTS (
      SELECT 1 FROM silver.cleaned_product_variants v WHERE v.id = oi.variant_id
  ))
ORDER BY oi.id, oi._ingested_at DESC;
