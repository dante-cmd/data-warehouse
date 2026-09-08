-- Inicializa la base OLTP de e-commerce que actúa como ORIGEN del pipeline.
-- Replica el esquema de los modelos SQLAlchemy de la aplicación.
-- Incluye un seed mínimo para desarrollo y smoke tests.

CREATE TABLE IF NOT EXISTS users (
    id BIGSERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    hashed_password VARCHAR(255) NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    phone VARCHAR(50),
    avatar_url TEXT,
    role VARCHAR(20) NOT NULL DEFAULT 'customer',
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS addresses (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    label VARCHAR(50),
    street VARCHAR(255) NOT NULL,
    city VARCHAR(100) NOT NULL,
    state VARCHAR(100) NOT NULL,
    postal_code VARCHAR(20) NOT NULL,
    country VARCHAR(100) NOT NULL,
    is_default BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS categories (
    id BIGSERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    slug VARCHAR(120) NOT NULL UNIQUE,
    description TEXT,
    parent_id BIGINT REFERENCES categories (id) ON DELETE SET NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS products (
    id BIGSERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(255) NOT NULL UNIQUE,
    description TEXT,
    category_id BIGINT NOT NULL REFERENCES categories (id),
    base_price NUMERIC(12,2) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    rating_average NUMERIC(3,2) NOT NULL DEFAULT 0.00,
    rating_count INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    search_vector TEXT
);

CREATE TABLE IF NOT EXISTS product_variants (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    sku VARCHAR(120) NOT NULL UNIQUE,
    size VARCHAR(50),
    color VARCHAR(50),
    price_adjustment NUMERIC(12,2) NOT NULL DEFAULT 0,
    stock_quantity INTEGER NOT NULL DEFAULT 0
        CONSTRAINT ck_variant_stock_non_negative CHECK (stock_quantity >= 0),
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS product_images (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    url TEXT NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    "order" INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS reviews (
    id BIGSERIAL PRIMARY KEY,
    product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    rating INTEGER NOT NULL
        CONSTRAINT ck_review_rating_range CHECK (rating >= 1 AND rating <= 5),
    comment TEXT,
    is_verified_purchase BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS carts (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT UNIQUE REFERENCES users (id) ON DELETE CASCADE,
    session_id VARCHAR(255) UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS cart_items (
    id BIGSERIAL PRIMARY KEY,
    cart_id BIGINT NOT NULL REFERENCES carts (id) ON DELETE CASCADE,
    variant_id BIGINT NOT NULL REFERENCES product_variants (id),
    quantity INTEGER NOT NULL DEFAULT 1,
    added_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_cart_variant UNIQUE (cart_id, variant_id)
);

CREATE TABLE IF NOT EXISTS orders (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES users (id),
    status VARCHAR(30) NOT NULL DEFAULT 'pending',
    shipping_address TEXT NOT NULL,
    subtotal NUMERIC(12,2) NOT NULL,
    shipping_cost NUMERIC(12,2) NOT NULL DEFAULT 0,
    tax_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    discount_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    total NUMERIC(12,2) NOT NULL,
    coupon_code VARCHAR(50),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS order_items (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products (id),
    variant_id BIGINT REFERENCES product_variants (id),
    product_name VARCHAR(255) NOT NULL,
    variant_name VARCHAR(255),
    unit_price NUMERIC(12,2) NOT NULL,
    quantity INTEGER NOT NULL,
    total_price NUMERIC(12,2) NOT NULL
);

CREATE TABLE IF NOT EXISTS payments (
    id BIGSERIAL PRIMARY KEY,
    order_id BIGINT NOT NULL UNIQUE REFERENCES orders (id) ON DELETE CASCADE,
    provider VARCHAR(50) NOT NULL DEFAULT 'stripe',
    status VARCHAR(30) NOT NULL DEFAULT 'pending',
    amount NUMERIC(12,2) NOT NULL,
    currency VARCHAR(3) NOT NULL DEFAULT 'USD',
    provider_payment_id VARCHAR(255),
    provider_charge_id VARCHAR(255),
    failure_message TEXT,
    idempotency_key VARCHAR(255) UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Seed mínimo para desarrollo (idempotente)
-- ---------------------------------------------------------------------------

INSERT INTO users (id, email, hashed_password, first_name, last_name, phone, role, is_active, is_verified)
VALUES
    (1, 'ana@example.com', 'hash-1', 'Ana', 'García', '+51 999 000 001', 'customer', TRUE, TRUE),
    (2, 'luis@example.com', 'hash-2', 'Luis', 'Pérez', '+51 999 000 002', 'customer', TRUE, TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO addresses (id, user_id, label, street, city, state, postal_code, country, is_default)
VALUES
    (1, 1, 'home', 'Av. Larco 123', 'Lima', 'Lima', '15001', 'Peru', TRUE),
    (2, 2, 'home', 'Calle Los Pinos 456', 'Arequipa', 'Arequipa', '04001', 'Peru', TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO categories (id, name, slug, description, parent_id, is_active)
VALUES
    (1, 'Ropa', 'ropa', 'Ropa en general', NULL, TRUE),
    (2, 'Polos', 'polos', 'Polos y camisetas', 1, TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO products (id, name, slug, description, category_id, base_price, is_active, rating_average, rating_count)
VALUES
    (1, 'Polo básico', 'polo-basico', 'Polo de algodón', 2, 49.90, TRUE, 4.50, 2),
    (2, 'Polo premium', 'polo-premium', 'Polo pima', 2, 89.90, TRUE, 0.00, 0)
ON CONFLICT (id) DO NOTHING;

INSERT INTO product_variants (id, product_id, sku, size, color, price_adjustment, stock_quantity, is_active)
VALUES
    (1, 1, 'POLO-BAS-M-NEG', 'M', 'negro', 0, 100, TRUE),
    (2, 1, 'POLO-BAS-L-NEG', 'L', 'negro', 0, 50, TRUE),
    (3, 2, 'POLO-PRE-M-AZU', 'M', 'azul', 10.00, 30, TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO product_images (id, product_id, url, is_primary, "order")
VALUES
    (1, 1, 'https://cdn.example.com/polo-basico-1.jpg', TRUE, 0)
ON CONFLICT (id) DO NOTHING;

INSERT INTO reviews (id, product_id, user_id, rating, comment, is_verified_purchase)
VALUES
    (1, 1, 1, 5, 'Excelente calidad', TRUE),
    (2, 1, 2, 4, 'Buena relación precio/calidad', TRUE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO carts (id, user_id, session_id)
VALUES
    (1, 1, NULL),
    (2, NULL, 'sess-anon-001')
ON CONFLICT (id) DO NOTHING;

INSERT INTO cart_items (id, cart_id, variant_id, quantity)
VALUES
    (1, 1, 1, 2),
    (2, 1, 3, 1),
    (3, 2, 2, 1)
ON CONFLICT (id) DO NOTHING;

INSERT INTO orders (id, user_id, status, shipping_address, subtotal, shipping_cost, tax_amount, discount_amount, total, coupon_code)
VALUES
    (1, 1, 'paid', 'Av. Larco 123, Lima', 99.80, 10.00, 19.76, 0, 129.56, NULL),
    (2, 2, 'pending', 'Calle Los Pinos 456, Arequipa', 99.90, 10.00, 19.78, 10.00, 119.68, 'BIENVENIDA')
ON CONFLICT (id) DO NOTHING;

INSERT INTO order_items (id, order_id, product_id, variant_id, product_name, variant_name, unit_price, quantity, total_price)
VALUES
    (1, 1, 1, 1, 'Polo básico', 'M / negro', 49.90, 2, 99.80),
    (2, 2, 2, 3, 'Polo premium', 'M / azul', 99.90, 1, 99.90)
ON CONFLICT (id) DO NOTHING;

INSERT INTO payments (id, order_id, provider, status, amount, currency, provider_payment_id, idempotency_key)
VALUES
    (1, 1, 'stripe', 'succeeded', 129.56, 'USD', 'pi_001', 'idem-001')
ON CONFLICT (id) DO NOTHING;

-- Mantén las secuencias alineadas con los ids sembrados.
SELECT setval('users_id_seq', (SELECT MAX(id) FROM users));
SELECT setval('addresses_id_seq', (SELECT MAX(id) FROM addresses));
SELECT setval('categories_id_seq', (SELECT MAX(id) FROM categories));
SELECT setval('products_id_seq', (SELECT MAX(id) FROM products));
SELECT setval('product_variants_id_seq', (SELECT MAX(id) FROM product_variants));
SELECT setval('product_images_id_seq', (SELECT MAX(id) FROM product_images));
SELECT setval('reviews_id_seq', (SELECT MAX(id) FROM reviews));
SELECT setval('carts_id_seq', (SELECT MAX(id) FROM carts));
SELECT setval('cart_items_id_seq', (SELECT MAX(id) FROM cart_items));
SELECT setval('orders_id_seq', (SELECT MAX(id) FROM orders));
SELECT setval('order_items_id_seq', (SELECT MAX(id) FROM order_items));
SELECT setval('payments_id_seq', (SELECT MAX(id) FROM payments));
