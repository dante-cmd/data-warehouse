# ELT E-commerce: OLTP PostgreSQL → Airflow → PostgreSQL (bronze/silver/gold)

Pipeline ELT que extrae las 12 tablas de la base OLTP de e-commerce, las carga crudas en la
capa **bronze**, las transforma con **SQL dentro de PostgreSQL** (silver y gold) y valida la
calidad de los datos en cada capa. Apache Airflow orquesta el flujo; Python solo extrae y carga.

## Arquitectura

```
┌──────────────┐     ┌──────────────┐
│ PostgreSQL   │     │   Airflow    │
│ OLTP (source)│────▶│ (orquestador)│
└──────────────┘     └──────┬───────┘
                            ▼
               ┌─────────────────────────┐
               │   PostgreSQL warehouse  │
               │  ┌───────────────────┐  │
               │  │ BRONZE (raw +     │  │
               │  │  _batch_id,       │  │
               │  │  _ingested_at)    │  │
               │  └────────┬──────────┘  │
               │           ▼             │
               │  ┌───────────────────┐  │
               │  │ SILVER (limpio)   │  │
               │  └────────┬──────────┘  │
               │           ▼             │
               │  ┌───────────────────┐  │
               │  │ GOLD (dims +      │  │
               │  │  facts)           │  │
               │  └───────────────────┘  │
               └────────────┬────────────┘
                            ▼
                      BI / Analytics
```

Principio clave: **Extract → Load raw → Transform inside PostgreSQL → Publish curated data**.
No se usa pandas ni dbt; las transformaciones son SQL ejecutado por PostgreSQL.

## Stack tecnológico

- **Apache Airflow 2.9.1** (LocalExecutor) — orquestación
- **PostgreSQL 15** — origen OLTP (`source-db`), warehouse y transformaciones
- **Python 3.11** — extracción incremental y carga (psycopg2)
- **SQL** — transformaciones ELT
- **pytest** — pruebas unitarias
- **Docker & Docker Compose**

## Estructura del proyecto

```
.
├── dags/
│   └── ecommerce_daily.py        # DAG diario: extract → bronze → silver → gold
├── src/
│   ├── extract/
│   │   └── postgres_extractor.py # Extracción incremental (watermarks) de 12 tablas
│   ├── load/
│   │   └── postgres_loader.py    # Upsert idempotente en bronze + watermarks
│   ├── transform/
│   │   └── sql_runner.py         # Ejecutor de archivos SQL por capa
│   ├── utils/
│   │   ├── config.py             # Configuración por variables de entorno
│   │   └── logging.py
│   └── pipeline.py               # metadata.pipeline_runs + chequeos de calidad
├── sql/
│   ├── silver/                   # 12 tablas limpias y deduplicadas desde bronze
│   └── gold/                     # dim_date/customer/category/product/variant + facts
├── scripts/
│   ├── init_db.sql               # Warehouse: schemas + DDL bronze + metadata
│   └── init_source_db.sql        # OLTP origen: esquema e-commerce + seed de desarrollo
├── tests/
│   └── unit/                     # Tests de extractor, config y loader
├── data/
├── docker-compose.yml
├── Dockerfile
├── requirements.txt
├── pyproject.toml
├── .env.example
└── README.md
```

## Requisitos previos

- Docker Engine >= 24.x
- Docker Compose >= 2.x
- (Opcional) Cuenta SMTP para notificaciones por email

## Levantar el entorno

### 1. Configurar variables de entorno

```bash
cp .env.example .env
```

Edita `.env` si necesitas cambiar credenciales o habilitar SMTP.

### 2. Inicializar y levantar los servicios

```bash
docker compose up --build -d
```

Servicios:

- **`source-db`**: PostgreSQL con la base OLTP `ecommerce` (esquema de la aplicación + seed
  mínimo de desarrollo). Puerto `5433`.
- **`postgres`**: PostgreSQL con la base `warehouse` (bronze/silver/gold/metadata) y los
  metadatos de Airflow. Puerto `5432`.
- **`airflow-webserver` / `airflow-scheduler`**: Airflow (LocalExecutor).

### 3. Acceder a Airflow

- URL: http://localhost:8080
- Usuario: `admin`
- Contraseña: `admin`

Busca el DAG `ecommerce_daily`, actívalo y ejecútalo manualmente o espera a su ejecución
programada (todos los días a las 02:00).

## Flujo del DAG `ecommerce_daily`

```
load_bronze → validate_bronze → transform_silver → validate_silver
            → transform_gold → validate_gold → publish
```

1. **`load_bronze`**: extrae las 12 tablas del OLTP y las carga en `bronze.*` con
   `INSERT ... ON CONFLICT ... DO UPDATE` (idempotente). Las tablas con `updated_at`/`created_at`
   se extraen **incrementalmente** usando `metadata.pipeline_watermarks`; el resto se reextrae
   completo (la carga sigue siendo idempotente). Cada fila lleva `_batch_id`, `_ingested_at`
   y `_source`; se abre un registro en `metadata.pipeline_runs`.
2. **`validate_bronze`**: ids no nulos y tablas núcleo no vacías. Si falla, falla el DAG.
3. **`transform_silver`**: ejecuta `sql/silver/*.sql` (deduplicación `DISTINCT ON`,
   normalización, filtros de validez e integridad referencial) dentro de transacciones.
4. **`validate_silver`**: unicidad de ids, FKs (`order_items → orders`, `payments → orders`),
   `rating BETWEEN 1 AND 5`, `quantity > 0`, `total >= 0`.
5. **`transform_gold`**: ejecuta `sql/gold/*.sql` construyendo el modelo dimensional con upserts.
6. **`validate_gold`**: integridad referencial de los hechos contra las dimensiones y
   unicidad del grano.
7. **`publish`**: cierra el registro en `metadata.pipeline_runs` y envía email de éxito
   si `SMTP_USER` está configurado.

Ante cualquier fallo se dispara `on_failure_callback` con email de alerta (si hay SMTP).

## Extracción incremental

| Tabla | Watermark | Estrategia |
|-------|-----------|------------|
| users, products, carts, orders, payments | `updated_at` | Incremental |
| reviews | `created_at` | Incremental (append-only) |
| cart_items | `added_at` | Incremental (append-only) |
| addresses, categories, product_variants, product_images, order_items | — | Full reload + upsert |

Los watermarks se guardan en `metadata.pipeline_watermarks` por pipeline y tabla.

## Tablas resultantes

| Esquema | Tabla | Descripción |
|---------|-------|-------------|
| `bronze` | 12 tablas (`users` … `payments`) | Datos crudos + metadatos de ingesta |
| `silver` | `cleaned_*` (12 tablas) | Datos limpios, deduplicados y con integridad |
| `gold` | `dim_date`, `dim_customer`, `dim_category`, `dim_product`, `dim_variant` | Dimensiones |
| `gold` | `fact_sales` | Hecho de ventas (grano: una fila por variante dentro de una línea de orden) |
| `gold` | `fact_orders` | Hecho de órdenes (grano: una fila por orden) |
| `gold` | `fact_payments` | Hecho de pagos (revenue, éxito/fallo por proveedor) |
| `gold` | `fact_reviews` | Hecho de reseñas (rating promedio, verificadas) |
| `gold` | `fact_cart_items` | Hecho de ítems en carrito (abandono, productos populares) |
| `metadata` | `pipeline_runs` | Auditoría de ejecuciones del pipeline |
| `metadata` | `pipeline_watermarks` | Watermarks de extracción incremental |

## Idempotencia

Reejecutar el DAG (o reintentar una tarea) no duplica datos:

- Bronze usa `ON CONFLICT (id) DO UPDATE` por clave de negocio.
- Silver se reconstruye con `TRUNCATE + INSERT` dentro de una transacción.
- Gold usa upserts por clave de negocio/grano.
- Cada archivo SQL corre dentro de su propia transacción.

## Verificar resultados

```bash
docker compose exec postgres psql -U airflow -d warehouse
```

```sql
SELECT * FROM gold.fact_sales LIMIT 10;

SELECT d.year, d.month_name, SUM(f.net_amount) AS ventas
FROM gold.fact_sales f
JOIN gold.dim_date d ON d.date_key = f.date_key
GROUP BY d.year, d.month_name;

SELECT * FROM metadata.pipeline_runs ORDER BY started_at DESC LIMIT 5;
SELECT * FROM metadata.pipeline_watermarks;
```

La base OLTP de origen queda expuesta en el puerto 5433:

```bash
docker compose exec source-db psql -U ecommerce -d ecommerce
```

## Tests

```bash
pip install -r requirements.txt
python -m pytest tests/unit
```

## Detener el entorno

```bash
docker compose down -v
```

El flag `-v` elimina los volúmenes (ambas bases de datos y logs). Úsalo con cuidado.

## Notas

- El DAG usa `catchup=False` para no generar ejecuciones históricas.
- `hashed_password` se excluye deliberadamente de la extracción: es un dato sensible sin
  valor analítico.
- Las notificaciones por email requieren configurar las variables SMTP en `.env`.
