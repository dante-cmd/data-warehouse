# ETL Completo: API → Airflow → PostgreSQL → dbt

Pipeline ETL end-to-end que extrae datos desde una API pública, los procesa con Python, los orquesta con Apache Airflow (LocalExecutor), los almacena en PostgreSQL y los modela con dbt. Incluye notificaciones por email.

## Arquitectura

```
┌─────────────┐     ┌──────────────┐     ┌─────────────┐     ┌─────────────┐
│  FakeStore  │────▶│    Airflow   │────▶│  PostgreSQL │────▶│     dbt     │
│     API     │     │   (Python)   │     │    (raw)    │     │ (marts)     │
└─────────────┘     └──────────────┘     └─────────────┘     └─────────────┘
                              │
                              ▼
                        Notificación email
```

## Stack tecnológico

- **Apache Airflow 2.9.1** (LocalExecutor)
- **PostgreSQL 15** (metadatos de Airflow + data warehouse)
- **Python 3.11**
- **dbt** (dbt-core + dbt-postgres)
- **Docker & Docker Compose**

## Estructura del proyecto

```
.
├── dags/
│   └── etl_pipeline.py          # DAG principal
├── dbt/
│   ├── dbt_project.yml          # Configuración de dbt
│   ├── profiles.yml             # Perfil de conexión a PostgreSQL
│   ├── macros/
│   │   └── generate_schema_name.sql  # Macro para schemas limpios
│   └── models/
│       ├── staging/             # Vistas de staging
│       └── marts/               # Tablas dimensionales y de hechos
├── etl/
│   ├── extract.py               # Extracción desde API
│   ├── transform.py             # Limpieza y normalización
│   ├── load.py                  # Carga en PostgreSQL
│   └── utils.py                 # Conexión y helpers
├── scripts/
│   └── init_db.sql              # Esquema inicial del warehouse
├── data/                        # Datos auxiliares (montado en contenedores)
├── docker-compose.yml           # Orquestación de servicios
├── Dockerfile                   # Imagen personalizada de Airflow
├── requirements.txt             # Dependencias de Python
├── .env.example                 # Plantilla de variables de entorno
└── README.md                    # Esta guía
```

## Requisitos previos

- Docker Engine >= 24.x
- Docker Compose >= 2.x
- (Opcional) Cuenta SMTP para notificaciones por email

## Levantar el entorno

### 1. Clonar o ubicarse en el proyecto

```bash
cd data-warehouse
```

### 2. Configurar variables de entorno (opcional)

Copia el archivo de ejemplo:

```bash
cp .env.example .env
```

Edita `.env` con tus credenciales SMTP si deseas recibir notificaciones:

```bash
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=tu_email@gmail.com
SMTP_PASSWORD=tu_app_password
ALERT_EMAIL=tu_email@gmail.com
ADMIN_EMAIL=admin@example.com
```

> Para Gmail se recomienda generar una **App Password** en la configuración de seguridad de la cuenta.

### 3. Inicializar y levantar los servicios

```bash
docker compose up --build -d
```

La primera vez se construye la imagen de Airflow y se inicializa la base de datos.

### 4. Acceder a Airflow

- URL: http://localhost:8080
- Usuario: `admin`
- Contraseña: `admin`

Busca el DAG `etl_sales_pipeline`, actívalo y ejecútalo manualmente o espera a su ejecución programada (`@daily`).

### 5. Ejecutar dbt manualmente

Si necesitas correr dbt fuera del DAG:

```bash
docker compose exec dbt bash
cd /opt/airflow/dbt
dbt debug --profiles-dir /opt/airflow/dbt
dbt run --profiles-dir /opt/airflow/dbt --target-path /tmp/dbt_target --log-path /tmp/dbt_logs
dbt test --profiles-dir /opt/airflow/dbt --target-path /tmp/dbt_target --log-path /tmp/dbt_logs
```

> Los contenedores de Airflow escriben los artefactos de dbt en `/tmp` para evitar problemas de permisos con el directorio montado del host.

## Flujo del DAG

1. **`extract_and_load_raw`**: extrae productos y carritos desde [FakeStoreAPI](https://fakestoreapi.com), los transforma y carga en `raw.raw_products` y `raw.raw_sales`.
2. **`dbt_run`**: ejecuta los modelos de dbt (`staging` y `marts`).
3. **`dbt_test`**: ejecuta las pruebas de calidad de datos definidas en los archivos `schema.yml`.
4. **`send_success_email`**: envía un email de confirmación si `SMTP_USER` está configurado.

Si cualquier tarea falla, se dispara el `on_failure_callback` que envía un email de alerta (también condicionado a `SMTP_USER`).

## Tablas resultantes

| Esquema | Tabla | Descripción |
|---------|-------|-------------|
| `raw` | `raw_products` | Datos crudos de productos desde la API |
| `raw` | `raw_sales` | Datos crudos de ventas desde la API |
| `staging` | `stg_raw_products` | Vista limpia de productos |
| `staging` | `stg_raw_sales` | Vista limpia de ventas con total calculado |
| `marts` | `dim_products` | Dimensión de productos |
| `marts` | `fact_sales` | Tabla de hechos de ventas |

## Verificar resultados

Conecta a PostgreSQL desde el contenedor:

```bash
docker compose exec postgres psql -U airflow -d warehouse
```

Consulta:

```sql
SELECT * FROM marts.fact_sales LIMIT 10;
SELECT COUNT(*) FROM marts.fact_sales;
SELECT category, SUM(total_amount) FROM marts.fact_sales GROUP BY category;
```

## Detener el entorno

```bash
docker compose down -v
```

El flag `-v` elimina los volúmenes (base de datos y logs). Úsalo con cuidado.

## Notas importantes

- El DAG usa `catchup=False` para no generar ejecuciones históricas.
- La API de FakeStoreAPI es pública y gratuita; si falla, el DAG reportará el error.
- Las notificaciones por email requieren configurar correctamente las variables SMTP.
- Los artefactos de dbt (`target/` y `logs/`) se escriben en `/tmp` durante la ejecución del DAG para evitar conflictos de permisos con los volúmenes montados.
