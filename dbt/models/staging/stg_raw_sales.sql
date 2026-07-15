WITH source AS (
    SELECT
        sale_id,
        product_id,
        quantity,
        price,
        sale_date,
        customer_email,
        created_at
    FROM {{ source('raw', 'raw_sales') }}
)

SELECT
    sale_id,
    product_id,
    CAST(quantity AS INTEGER) AS quantity,
    CAST(price AS NUMERIC(10, 2)) AS unit_price,
    CAST(price AS NUMERIC(10, 2)) * CAST(quantity AS INTEGER) AS total_amount,
    CAST(sale_date AS TIMESTAMP) AS sale_date,
    LOWER(TRIM(customer_email)) AS customer_email,
    created_at
FROM source
WHERE quantity > 0
