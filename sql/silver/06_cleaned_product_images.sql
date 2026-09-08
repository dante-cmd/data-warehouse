-- silver.cleaned_product_images: imágenes válidas con producto existente.

CREATE TABLE IF NOT EXISTS silver.cleaned_product_images (
    id BIGINT PRIMARY KEY,
    product_id BIGINT NOT NULL,
    url TEXT NOT NULL,
    is_primary BOOLEAN NOT NULL,
    image_order INTEGER NOT NULL
);

TRUNCATE TABLE silver.cleaned_product_images;

INSERT INTO silver.cleaned_product_images (id, product_id, url, is_primary, image_order)
SELECT DISTINCT ON (i.id)
    i.id,
    i.product_id,
    TRIM(i.url) AS url,
    COALESCE(i.is_primary, FALSE) AS is_primary,
    COALESCE(i.image_order, 0) AS image_order
FROM bronze.product_images i
JOIN silver.cleaned_products p ON p.id = i.product_id
WHERE i.id IS NOT NULL
  AND i.url IS NOT NULL
ORDER BY i.id, i._ingested_at DESC;
