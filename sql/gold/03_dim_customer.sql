-- gold.dim_customer: dimensión de clientes derivada de usuarios y su
-- dirección por defecto (upsert por customer_id).

CREATE TABLE IF NOT EXISTS gold.dim_customer (
    customer_key BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL UNIQUE,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    email VARCHAR(255),
    phone VARCHAR(50),
    city VARCHAR(100),
    state VARCHAR(100),
    postal_code VARCHAR(20),
    country VARCHAR(100),
    is_verified BOOLEAN NOT NULL
);

INSERT INTO gold.dim_customer (
    customer_id, first_name, last_name, email, phone,
    city, state, postal_code, country, is_verified
)
SELECT
    u.id,
    u.first_name,
    u.last_name,
    u.email,
    u.phone,
    a.city,
    a.state,
    a.postal_code,
    a.country,
    u.is_verified
FROM silver.cleaned_users u
LEFT JOIN silver.cleaned_addresses a
    ON a.user_id = u.id AND a.is_default
ON CONFLICT (customer_id) DO UPDATE SET
    first_name = EXCLUDED.first_name,
    last_name = EXCLUDED.last_name,
    email = EXCLUDED.email,
    phone = EXCLUDED.phone,
    city = EXCLUDED.city,
    state = EXCLUDED.state,
    postal_code = EXCLUDED.postal_code,
    country = EXCLUDED.country,
    is_verified = EXCLUDED.is_verified;
