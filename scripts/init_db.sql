-- Inicializa la base de datos del data warehouse con arquitectura medallion:
-- bronze (raw + metadatos de ingesta), silver (limpio/normalizado),
-- gold (modelo dimensional) y metadata (control del pipeline).
-- Esta base vive en el mismo servidor PostgreSQL que usa Airflow para sus
-- metadatos, pero aislada en la base `warehouse`. El origen es la base OLTP
-- de e-commerce (servicio `source-db` en docker-compose).

-- Crear base de datos
CREATE DATABASE warehouse;

-- Conectarse a la base de datos warehouse
\c warehouse;

-- ---------------------------------------------------------------------------
-- Crear esquemas
-- --------------------------------------------------------------------------- 
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;
CREATE SCHEMA IF NOT EXISTS metadata;

-- ---------------------------------------------------------------------------
-- Metadata: control y observabilidad del pipeline
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS metadata.pipeline_watermarks (
    pipeline_name VARCHAR(100) NOT NULL,
    table_name VARCHAR(100) NOT NULL,
    last_watermark TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (pipeline_name, table_name)
);

CREATE TABLE IF NOT EXISTS metadata.pipeline_runs (
    run_id UUID PRIMARY KEY,
    pipeline_name VARCHAR(100) NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    finished_at TIMESTAMPTZ,
    status VARCHAR(30) NOT NULL,
    rows_extracted BIGINT,
    rows_loaded BIGINT,
    rows_rejected BIGINT,
    error_message TEXT
);

-- ---------------------------------------------------------------------------
-- Bronze: datos crudos del OLTP + metadatos de ingesta
-- (_ingested_at, _source, _batch_id). hashed_password se excluye
-- deliberadamente por ser un dato sensible sin valor analítico.
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS bronze.users (
    id BIGINT,
    email VARCHAR(255),
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    phone VARCHAR(50),
    avatar_url TEXT,
    role VARCHAR(20),
    is_active BOOLEAN,
    is_verified BOOLEAN,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_users_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.addresses (
    id BIGINT,
    user_id BIGINT,
    label VARCHAR(50),
    street VARCHAR(255),
    city VARCHAR(100),
    state VARCHAR(100),
    postal_code VARCHAR(20),
    country VARCHAR(100),
    is_default BOOLEAN,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_addresses_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.categories (
    id BIGINT,
    name VARCHAR(100),
    slug VARCHAR(120),
    description TEXT,
    parent_id BIGINT,
    is_active BOOLEAN,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_categories_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.products (
    id BIGINT,
    name VARCHAR(255),
    slug VARCHAR(255),
    description TEXT,
    category_id BIGINT,
    base_price NUMERIC(12,2),
    is_active BOOLEAN,
    rating_average NUMERIC(3,2),
    rating_count INTEGER,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_products_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.product_variants (
    id BIGINT,
    product_id BIGINT,
    sku VARCHAR(120),
    size VARCHAR(50),
    color VARCHAR(50),
    price_adjustment NUMERIC(12,2),
    stock_quantity INTEGER,
    is_active BOOLEAN,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_product_variants_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.product_images (
    id BIGINT,
    product_id BIGINT,
    url TEXT,
    is_primary BOOLEAN,
    image_order INTEGER,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_product_images_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.reviews (
    id BIGINT,
    product_id BIGINT,
    user_id BIGINT,
    rating INTEGER,
    comment TEXT,
    is_verified_purchase BOOLEAN,
    created_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_reviews_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.carts (
    id BIGINT,
    user_id BIGINT,
    session_id VARCHAR(255),
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_carts_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.cart_items (
    id BIGINT,
    cart_id BIGINT,
    variant_id BIGINT,
    quantity INTEGER,
    added_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_cart_items_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.orders (
    id BIGINT,
    user_id BIGINT,
    status VARCHAR(30),
    shipping_address TEXT,
    subtotal NUMERIC(12,2),
    shipping_cost NUMERIC(12,2),
    tax_amount NUMERIC(12,2),
    discount_amount NUMERIC(12,2),
    total NUMERIC(12,2),
    coupon_code VARCHAR(50),
    notes TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_orders_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.order_items (
    id BIGINT,
    order_id BIGINT,
    product_id BIGINT,
    variant_id BIGINT,
    product_name VARCHAR(255),
    variant_name VARCHAR(255),
    unit_price NUMERIC(12,2),
    quantity INTEGER,
    total_price NUMERIC(12,2),

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_order_items_id_key UNIQUE (id)
);

CREATE TABLE IF NOT EXISTS bronze.payments (
    id BIGINT,
    order_id BIGINT,
    provider VARCHAR(50),
    status VARCHAR(30),
    amount NUMERIC(12,2),
    currency VARCHAR(3),
    provider_payment_id VARCHAR(255),
    provider_charge_id VARCHAR(255),
    failure_message TEXT,
    idempotency_key VARCHAR(255),
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,

    _ingested_at TIMESTAMPTZ NOT NULL,
    _source VARCHAR(100) NOT NULL,
    _batch_id UUID NOT NULL,

    CONSTRAINT bronze_payments_id_key UNIQUE (id)
);
