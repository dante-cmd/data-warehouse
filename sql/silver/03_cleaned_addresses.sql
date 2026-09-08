-- silver.cleaned_addresses: direcciones válidas con integridad hacia usuarios.

CREATE TABLE IF NOT EXISTS silver.cleaned_addresses (
    id BIGINT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    label VARCHAR(50),
    street VARCHAR(255) NOT NULL,
    city VARCHAR(100) NOT NULL,
    state VARCHAR(100) NOT NULL,
    postal_code VARCHAR(20) NOT NULL,
    country VARCHAR(100) NOT NULL,
    is_default BOOLEAN NOT NULL
);

TRUNCATE TABLE silver.cleaned_addresses;

INSERT INTO silver.cleaned_addresses (
    id, user_id, label, street, city, state, postal_code, country, is_default
)
SELECT DISTINCT ON (a.id)
    a.id,
    a.user_id,
    TRIM(a.label) AS label,
    TRIM(a.street) AS street,
    TRIM(a.city) AS city,
    TRIM(a.state) AS state,
    TRIM(a.postal_code) AS postal_code,
    TRIM(a.country) AS country,
    COALESCE(a.is_default, FALSE) AS is_default
FROM bronze.addresses a
JOIN silver.cleaned_users u ON u.id = a.user_id
WHERE a.id IS NOT NULL
  AND a.street IS NOT NULL
  AND a.city IS NOT NULL
  AND a.country IS NOT NULL
ORDER BY a.id, a._ingested_at DESC;
