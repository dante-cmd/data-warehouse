-- silver.cleaned_product_variants: variantes válidas con producto existente
-- y stock no negativo.

CREATE TABLE IF NOT EXISTS silver.cleaned_product_variants (
    id BIGINT PRIMARY KEY,
    product_id BIGINT NOT NULL,
    sku VARCHAR(120) NOT NULL,
    size VARCHAR(50),
    color VARCHAR(50),
    price_adjustment NUMERIC(12,2) NOT NULL,
    stock_quantity INTEGER NOT NULL,
    is_active BOOLEAN NOT NULL
);

TRUNCATE TABLE silver.cleaned_product_variants;

INSERT INTO silver.cleaned_product_variants (
    id, product_id, sku, size, color, price_adjustment, stock_quantity, is_active
)
SELECT DISTINCT ON (v.id)
    v.id,
    v.product_id,
    TRIM(v.sku) AS sku,
    TRIM(v.size) AS size,
    TRIM(v.color) AS color,
    COALESCE(v.price_adjustment, 0) AS price_adjustment,
    v.stock_quantity,
    COALESCE(v.is_active, TRUE) AS is_active
FROM bronze.product_variants v
JOIN silver.cleaned_products p ON p.id = v.product_id
WHERE v.id IS NOT NULL
  AND v.sku IS NOT NULL
  AND v.stock_quantity IS NOT NULL
  AND v.stock_quantity >= 0
ORDER BY v.id, v._ingested_at DESC;
