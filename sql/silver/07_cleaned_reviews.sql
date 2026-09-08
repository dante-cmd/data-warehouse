-- silver.cleaned_reviews: reseñas válidas (rating 1-5) con producto y
-- usuario existentes.

CREATE TABLE IF NOT EXISTS silver.cleaned_reviews (
    id BIGINT PRIMARY KEY,
    product_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    rating INTEGER NOT NULL,
    comment TEXT,
    is_verified_purchase BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_reviews;

INSERT INTO silver.cleaned_reviews (
    id, product_id, user_id, rating, comment, is_verified_purchase, created_at
)
SELECT DISTINCT ON (r.id)
    r.id,
    r.product_id,
    r.user_id,
    r.rating,
    r.comment,
    COALESCE(r.is_verified_purchase, FALSE) AS is_verified_purchase,
    r.created_at
FROM bronze.reviews r
JOIN silver.cleaned_products p ON p.id = r.product_id
JOIN silver.cleaned_users u ON u.id = r.user_id
WHERE r.id IS NOT NULL
  AND r.rating BETWEEN 1 AND 5
ORDER BY r.id, r._ingested_at DESC;
