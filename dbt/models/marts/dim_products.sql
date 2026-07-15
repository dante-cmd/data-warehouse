WITH products AS (
    SELECT * FROM {{ ref('stg_raw_products') }}
)

SELECT
    product_id,
    product_name,
    category,
    price AS current_price,
    created_at
FROM products
