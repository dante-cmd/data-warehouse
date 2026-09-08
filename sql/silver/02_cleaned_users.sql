-- silver.cleaned_users: usuarios limpios y deduplicados desde bronze.

CREATE TABLE IF NOT EXISTS silver.cleaned_users (
    id BIGINT PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    phone VARCHAR(50),
    avatar_url TEXT,
    role VARCHAR(20) NOT NULL,
    is_active BOOLEAN NOT NULL,
    is_verified BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_users;

INSERT INTO silver.cleaned_users (
    id, email, first_name, last_name, phone, avatar_url,
    role, is_active, is_verified, created_at, updated_at
)
SELECT DISTINCT ON (id)
    id,
    LOWER(TRIM(email)) AS email,
    TRIM(first_name) AS first_name,
    TRIM(last_name) AS last_name,
    phone,
    avatar_url,
    LOWER(TRIM(role)) AS role,
    COALESCE(is_active, FALSE) AS is_active,
    COALESCE(is_verified, FALSE) AS is_verified,
    created_at,
    updated_at
FROM bronze.users
WHERE id IS NOT NULL
  AND email IS NOT NULL
ORDER BY id, _ingested_at DESC;
