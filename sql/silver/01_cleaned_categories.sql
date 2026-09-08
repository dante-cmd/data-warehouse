-- silver.cleaned_categories: categorías limpias y deduplicadas desde bronze.
-- Rebuild idempotente dentro de una transacción (TRUNCATE + INSERT).

CREATE TABLE IF NOT EXISTS silver.cleaned_categories (
    id BIGINT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    slug VARCHAR(120) NOT NULL,
    description TEXT,
    parent_id BIGINT,
    is_active BOOLEAN NOT NULL
);

TRUNCATE TABLE silver.cleaned_categories;

INSERT INTO silver.cleaned_categories (id, name, slug, description, parent_id, is_active)
SELECT DISTINCT ON (id)
    id,
    TRIM(name) AS name,
    LOWER(TRIM(slug)) AS slug,
    description,
    parent_id,
    COALESCE(is_active, TRUE) AS is_active
FROM bronze.categories
WHERE id IS NOT NULL
  AND name IS NOT NULL
ORDER BY id, _ingested_at DESC;
