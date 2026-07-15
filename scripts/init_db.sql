-- Inicializa la base de datos del data warehouse y las tablas crudas.
-- Esta base se encuentra en el mismo servidor PostgreSQL que usa Airflow
-- para sus metadatos, pero esquemáticamente aislada en la base `warehouse`.

CREATE DATABASE warehouse;

\c warehouse;

CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS marts;

CREATE TABLE IF NOT EXISTS raw.raw_sales (
    id SERIAL PRIMARY KEY,
    sale_id VARCHAR(50),
    product_id VARCHAR(50),
    quantity INTEGER,
    price DECIMAL(10,2),
    sale_date TIMESTAMP,
    customer_email VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS raw.raw_products (
    id SERIAL PRIMARY KEY,
    product_id VARCHAR(50),
    product_name VARCHAR(200),
    category VARCHAR(100),
    price DECIMAL(10,2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Tabla de auditoría para trazabilidad de ejecuciones del ETL.
CREATE TABLE IF NOT EXISTS staging.etl_execution_log (
    id SERIAL PRIMARY KEY,
    dag_id VARCHAR(100),
    run_id VARCHAR(100),
    task_id VARCHAR(100),
    execution_date TIMESTAMP,
    rows_extracted INTEGER,
    rows_transformed INTEGER,
    rows_loaded INTEGER,
    duration_seconds NUMERIC(10,2),
    status VARCHAR(50),
    message TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
