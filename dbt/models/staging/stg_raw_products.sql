WITH source AS (
    SELECT
        product_id,
        product_name,
        category,
        price,
        created_at
    FROM {{ source('raw', 'raw_products') }}
)

SELECT
    product_id,
    TRIM(product_name) AS product_name,
    LOWER(TRIM(category)) AS category,
    CAST(price AS NUMERIC(10, 2)) AS price,
    created_at
FROM source
