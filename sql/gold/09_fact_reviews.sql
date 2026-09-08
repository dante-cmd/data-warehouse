-- gold.fact_reviews: hecho de reseñas.
-- Grano: una fila por reseña. Permite analizar rating promedio, distribución
-- y reseñas verificadas vs no verificadas.

CREATE TABLE IF NOT EXISTS gold.fact_reviews (
    review_key BIGSERIAL PRIMARY KEY,
    review_id BIGINT NOT NULL UNIQUE,
    date_key INTEGER,
    customer_key BIGINT,
    product_key BIGINT,
    rating INTEGER NOT NULL,
    is_verified_purchase BOOLEAN NOT NULL
);

INSERT INTO gold.fact_reviews (
    review_id, date_key, customer_key, product_key, rating, is_verified_purchase
)
SELECT
    r.id,
    TO_CHAR(r.created_at, 'YYYYMMDD')::INTEGER AS date_key,
    dc.customer_key,
    dp.product_key,
    r.rating,
    r.is_verified_purchase
FROM silver.cleaned_reviews r
LEFT JOIN gold.dim_customer dc ON dc.customer_id = r.user_id
LEFT JOIN gold.dim_product dp ON dp.product_id = r.product_id
ON CONFLICT (review_id) DO UPDATE SET
    date_key = EXCLUDED.date_key,
    customer_key = EXCLUDED.customer_key,
    product_key = EXCLUDED.product_key,
    rating = EXCLUDED.rating,
    is_verified_purchase = EXCLUDED.is_verified_purchase;
