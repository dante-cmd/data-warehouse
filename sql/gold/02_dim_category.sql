-- gold.dim_category: dimensión de categorías (upsert por category_id).

CREATE TABLE IF NOT EXISTS gold.dim_category (
    category_key BIGSERIAL PRIMARY KEY,
    category_id BIGINT NOT NULL UNIQUE,
    category_name VARCHAR(100),
    slug VARCHAR(120),
    parent_category_id BIGINT,
    is_active BOOLEAN NOT NULL
);

INSERT INTO gold.dim_category (
    category_id, category_name, slug, parent_category_id, is_active
)
SELECT
    id,
    name,
    slug,
    parent_id,
    is_active
FROM silver.cleaned_categories
ON CONFLICT (category_id) DO UPDATE SET
    category_name = EXCLUDED.category_name,
    slug = EXCLUDED.slug,
    parent_category_id = EXCLUDED.parent_category_id,
    is_active = EXCLUDED.is_active;
