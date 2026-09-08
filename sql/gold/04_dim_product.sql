-- gold.dim_product: dimensión de productos con su categoría desnormalizada
-- (upsert por product_id).

CREATE TABLE IF NOT EXISTS gold.dim_product (
    product_key BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL UNIQUE,
    product_name VARCHAR(255),
    slug VARCHAR(255),
    category_id BIGINT,
    category_name VARCHAR(100),
    base_price NUMERIC(12,2),
    rating_average NUMERIC(3,2),
    rating_count INTEGER,
    is_active BOOLEAN NOT NULL
);

INSERT INTO gold.dim_product (
    product_id, product_name, slug, category_id, category_name,
    base_price, rating_average, rating_count, is_active
)
SELECT
    p.id,
    p.name,
    p.slug,
    p.category_id,
    c.name,
    p.base_price,
    p.rating_average,
    p.rating_count,
    p.is_active
FROM silver.cleaned_products p
LEFT JOIN silver.cleaned_categories c ON c.id = p.category_id
ON CONFLICT (product_id) DO UPDATE SET
    product_name = EXCLUDED.product_name,
    slug = EXCLUDED.slug,
    category_id = EXCLUDED.category_id,
    category_name = EXCLUDED.category_name,
    base_price = EXCLUDED.base_price,
    rating_average = EXCLUDED.rating_average,
    rating_count = EXCLUDED.rating_count,
    is_active = EXCLUDED.is_active;
