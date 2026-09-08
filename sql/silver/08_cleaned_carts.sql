-- silver.cleaned_carts: carritos limpios. user_id es nullable porque
-- existen carritos de invitados identificados por session_id.

CREATE TABLE IF NOT EXISTS silver.cleaned_carts (
    id BIGINT PRIMARY KEY,
    user_id BIGINT,
    session_id VARCHAR(255),
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ
);

TRUNCATE TABLE silver.cleaned_carts;

INSERT INTO silver.cleaned_carts (id, user_id, session_id, created_at, updated_at)
SELECT DISTINCT ON (c.id)
    c.id,
    c.user_id,
    c.session_id,
    c.created_at,
    c.updated_at
FROM bronze.carts c
WHERE c.id IS NOT NULL
  AND (c.user_id IS NULL OR EXISTS (
      SELECT 1 FROM silver.cleaned_users u WHERE u.id = c.user_id
  ))
ORDER BY c.id, c._ingested_at DESC;
