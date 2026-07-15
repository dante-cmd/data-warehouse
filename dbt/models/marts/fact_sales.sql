WITH sales AS (
    SELECT * FROM {{ ref('stg_raw_sales') }}
),
products AS (
    SELECT * FROM {{ ref('stg_raw_products') }}
)

SELECT
    s.sale_id,
    s.product_id,
    p.product_name,
    p.category,
    s.quantity,
    s.unit_price,
    s.total_amount,
    s.sale_date,
    s.customer_email,
    s.created_at
FROM sales s
LEFT JOIN products p
    ON s.product_id = p.product_id
