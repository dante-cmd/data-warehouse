-- silver.cleaned_products: productos limpios con categoría válida.

CREATE TABLE IF NOT EXISTS silver.cleaned_products (
    id BIGINT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(255) NOT NULL,
    description TEXT,
    category_id BIGINT NOT NULL,
    base_price NUMERIC(12,2) NOT NULL,
    is_active BOOLEAN NOT NULL,
    rating_average NUMERIC(3,2) NOT NULL,
    rating_count INTEGER NOT NULL,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_products;

INSERT INTO silver.cleaned_products (
    id, name, slug, description, category_id, base_price,
    is_active, rating_average, rating_count, created_at, updated_at
)
SELECT DISTINCT ON (p.id)
    p.id,
    TRIM(p.name) AS name,
    LOWER(TRIM(p.slug)) AS slug,
    p.description,
    p.category_id,
    p.base_price,
    COALESCE(p.is_active, TRUE) AS is_active,
    COALESCE(p.rating_average, 0) AS rating_average,
    COALESCE(p.rating_count, 0) AS rating_count,
    p.created_at,
    p.updated_at
FROM bronze.products p
JOIN silver.cleaned_categories c ON c.id = p.category_id
WHERE p.id IS NOT NULL
  AND p.name IS NOT NULL
  AND p.base_price IS NOT NULL
  AND p.base_price >= 0
ORDER BY p.id, p._ingested_at DESC;
