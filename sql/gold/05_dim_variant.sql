-- gold.dim_variant: dimensión de variantes de producto (upsert por variant_id).

CREATE TABLE IF NOT EXISTS gold.dim_variant (
    variant_key BIGSERIAL PRIMARY KEY,
    variant_id BIGINT NOT NULL UNIQUE,
    product_id BIGINT NOT NULL,
    sku VARCHAR(120),
    size VARCHAR(50),
    color VARCHAR(50),
    price_adjustment NUMERIC(12,2) NOT NULL,
    is_active BOOLEAN NOT NULL
);

INSERT INTO gold.dim_variant (
    variant_id, product_id, sku, size, color, price_adjustment, is_active
)
SELECT
    id,
    product_id,
    sku,
    size,
    color,
    price_adjustment,
    is_active
FROM silver.cleaned_product_variants
ON CONFLICT (variant_id) DO UPDATE SET
    product_id = EXCLUDED.product_id,
    sku = EXCLUDED.sku,
    size = EXCLUDED.size,
    color = EXCLUDED.color,
    price_adjustment = EXCLUDED.price_adjustment,
    is_active = EXCLUDED.is_active;
