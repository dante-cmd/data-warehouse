## What is DBT in ELT?

**dbt** stands for **data build tool**. It is a transformation framework used mainly in the **T of ELT**.

The main idea is simple:

> **Your data warehouse stores and processes the data; dbt defines and manages the SQL transformations.**

Unlike a traditional ETL tool, dbt generally **does not extract data from source systems or load it into the warehouse**. Other tools do that. dbt takes the data that is already loaded and transforms it into clean, reliable, documented datasets.

---

# 1. ETL vs ELT

### Traditional ETL

```text
Sources
   │
   ▼
Extract
   │
   ▼
Transform
   │
   ▼
Load
   │
   ▼
Data Warehouse
```

The transformation happens **before** the data reaches the warehouse.

### Modern ELT

```text
Sources
   │
   ▼
Extract + Load
   │
   ▼
Data Warehouse
   │
   ▼
Transform with dbt
   │
   ▼
Analytics / BI / ML
```

In ELT:

* **E — Extract:** Get data from APIs, databases, files, applications, etc.
* **L — Load:** Put the raw data into the data warehouse.
* **T — Transform:** Clean, join, aggregate, validate, and model the data.

👉 **dbt specializes primarily in the Transform layer.**

---

# 2. Where does dbt fit in an architecture?

A typical modern data architecture looks like this:

```text
                 ┌─────────────┐
                 │   Sources   │
                 │─────────────│
                 │ ERP         │
                 │ CRM         │
                 │ APIs        │
                 │ Excel       │
                 │ SQL Server  │
                 └──────┬──────┘
                        │
                   Extract + Load
                        │
             ┌──────────▼──────────┐
             │ Fivetran / Airbyte  │
             │ ADF / Fabric        │
             │ Custom Python       │
             └──────────┬──────────┘
                        │
                        ▼
             ┌──────────────────────┐
             │    Data Warehouse    │
             │                      │
             │ Snowflake            │
             │ BigQuery             │
             │ Databricks           │
             │ Redshift             │
             │ Microsoft Fabric     │
             │ PostgreSQL           │
             └──────────┬───────────┘
                        │
                        ▼
                  ┌───────────┐
                  │    dbt    │
                  │ Transform │
                  │ Test      │
                  │ Document  │
                  └─────┬─────┘
                        │
          ┌─────────────┼─────────────┐
          ▼             ▼             ▼
      Power BI      Analytics       ML Models
```

---

# 3. The fundamental concept: dbt is SQL-first

The core of dbt is usually just **SQL files**.

For example:

```sql
SELECT
    student_id,
    campus,
    enrollment_date,
    status
FROM raw.enrollments
WHERE status = 'ACTIVE'
```

You save this as:

```text
models/staging/stg_enrollments.sql
```

dbt converts this SQL model into an object in your data warehouse.

Depending on its configuration, it can become:

* a **view**
* a **table**
* an **incremental table**
* an **ephemeral model**
* another supported materialization

---

# 4. dbt models

A **model** is one of the most important concepts in dbt.

Usually, one `.sql` file represents one transformation.

For example:

```text
models/
├── staging/
│   ├── stg_students.sql
│   └── stg_enrollments.sql
│
├── intermediate/
│   └── int_student_enrollments.sql
│
└── marts/
    └── fact_enrollments.sql
```

This represents a transformation pipeline:

```text
Raw Data
    │
    ▼
Staging Models
    │
    ▼
Intermediate Models
    │
    ▼
Business / Analytics Models
```

For example:

```text
raw.students
       │
       ▼
stg_students
       │
       ├──────────────┐
       ▼              ▼
int_students ──► int_enrollments
                      │
                      ▼
              fact_enrollments
                      │
                      ▼
                  Power BI
```

---

# 5. The `ref()` function: the most important dbt concept

Suppose you have:

```text
models/
├── stg_students.sql
└── fact_enrollments.sql
```

You should **not** usually write the physical table name directly.

Instead of:

```sql
SELECT *
FROM analytics.stg_students
```

you use:

```sql
SELECT *
FROM {{ ref('stg_students') }}
```

The `ref()` function tells dbt:

> "This model depends on `stg_students`."

dbt then automatically understands the dependency graph.

Example:

```text
stg_students
     │
     ▼
fact_enrollments
     │
     ▼
Power BI
```

This is extremely important because dbt can:

1. Determine execution order.
2. Build dependencies automatically.
3. Refactor database names more safely.
4. Generate lineage.
5. Run only the affected models.

---

# 6. DAG: Directed Acyclic Graph

dbt automatically creates a **DAG**.

Imagine these models:

```text
stg_students
      │
      ├───────────┐
      ▼           ▼
int_courses   int_payments
      │           │
      └─────┬─────┘
            ▼
      fact_student
```

dbt knows:

```text
1. Run staging models first
2. Run intermediate models
3. Run fact_student last
```

You don't have to manually manage the execution order.

For example:

```bash
dbt run
```

dbt analyzes the dependencies and builds the models in the correct order.

---

# 7. Typical dbt architecture

A common structure is:

```text
models/
│
├── staging/
│   ├── students/
│   │   └── stg_students.sql
│   │
│   └── finance/
│       └── stg_payments.sql
│
├── intermediate/
│   ├── int_student_status.sql
│   └── int_monthly_revenue.sql
│
└── marts/
    ├── finance/
    │   ├── dim_student.sql
    │   └── fct_revenue.sql
    │
    └── academic/
        └── fct_enrollments.sql
```

The general pattern is:

```text
RAW
 ↓
STAGING
 ↓
INTERMEDIATE
 ↓
MARTS
```

---

# 8. Layer 1: Raw data

The raw layer usually comes from another ingestion process.

Example:

```text
raw.students
raw.enrollments
raw.payments
raw.courses
```

dbt usually treats these as sources.

For example:

```yaml
sources:
  - name: raw
    schema: raw
    tables:
      - name: students
      - name: enrollments
```

Then in SQL:

```sql
SELECT *
FROM {{ source('raw', 'students') }}
```

There is an important distinction:

### `source()`

Used for:

```text
External/raw data
```

Example:

```sql
{{ source('raw', 'students') }}
```

### `ref()`

Used for:

```text
Another dbt model
```

Example:

```sql
{{ ref('stg_students') }}
```

---

# 9. Layer 2: Staging

The staging layer standardizes the raw data.

Example raw table:

```text
STUDENT_ID
STUDENT_NAME
SEDE
STATUS
CREATED_AT
```

You can create:

```sql
SELECT
    STUDENT_ID AS student_id,
    STUDENT_NAME AS student_name,
    SEDE AS campus,
    LOWER(STATUS) AS status,
    CAST(CREATED_AT AS DATE) AS created_date
FROM {{ source('raw', 'students') }}
```

This becomes:

```text
stg_students
```

The staging layer typically performs:

* Column renaming.
* Type conversion.
* Basic cleaning.
* Standardization.
* Basic filtering.
* Removal of obvious duplicates.

A good staging model is usually relatively close to **1:1 with the source table**.

---

# 10. Layer 3: Intermediate

The intermediate layer contains more complex transformations.

For example:

```sql
WITH students AS (

    SELECT *
    FROM {{ ref('stg_students') }}

),

enrollments AS (

    SELECT *
    FROM {{ ref('stg_enrollments') }}

)

SELECT
    students.student_id,
    students.campus,
    enrollments.course_id,
    enrollments.enrollment_date
FROM students
LEFT JOIN enrollments
    ON students.student_id = enrollments.student_id
```

This might create:

```text
int_student_enrollments
```

Intermediate models are useful for:

* Complex joins.
* Reusable calculations.
* Business logic preparation.
* Deduplication.
* Complex aggregations before the final model.

---

# 11. Layer 4: Marts

The mart layer contains the final business datasets.

Typical dimensional modeling:

```text
DIMENSIONS
├── dim_student
├── dim_course
├── dim_campus
└── dim_date

FACTS
├── fct_enrollments
├── fct_revenue
└── fct_payments
```

For example:

```text
fct_enrollments

student_id
course_id
campus_id
date_id
enrollment_quantity
revenue
discount
```

These models are usually consumed directly by:

* Power BI.
* Tableau.
* Looker.
* ML pipelines.
* Data applications.
* Analysts.

---

# 12. Materializations

A dbt model does not always have to be physically stored in the same way.

## View

```sql
{{ config(materialized='view') }}
```

Conceptually:

```text
CREATE VIEW ...
```

Advantages:

* No duplicated storage.
* Fast to build.
* Good for lightweight transformations.

Disadvantages:

* The transformation executes when queried.

---

## Table

```sql
{{ config(materialized='table') }}
```

Conceptually:

```text
CREATE TABLE AS ...
```

Advantages:

* Faster queries.
* Useful for heavy transformations.

Disadvantages:

* Uses storage.
* Full rebuild can be expensive.

---

## Incremental

```sql
{{ config(materialized='incremental') }}
```

Instead of processing everything:

```text
2024
2025
2026
```

on every execution, dbt can process only new data.

Example concept:

```sql
SELECT *
FROM {{ source('raw', 'enrollments') }}

{% if is_incremental() %}

WHERE updated_at > (
    SELECT MAX(updated_at)
    FROM {{ this }}
)

{% endif %}
```

The first run:

```text
Process all data
```

Later runs:

```text
Process only new/updated data
```

This is especially important for large fact tables.

---

## Ephemeral

```sql
{{ config(materialized='ephemeral') }}
```

The model is not physically created as a table or view.

Instead, dbt injects the SQL as a CTE into downstream models.

Conceptually:

```text
Model A
    │
    ▼
Model B
```

becomes:

```sql
WITH model_a AS (
    SELECT ...
)

SELECT *
FROM model_a
```

Useful for:

* Small reusable logic.
* Transformations that don't need to be materialized.

---

# 13. dbt tests

One of dbt's most powerful features is **data testing**.

Example:

```yaml
models:
  - name: stg_students
    columns:
      - name: student_id
        tests:
          - not_null
          - unique
```

dbt will validate:

```text
student_id
├── Cannot be NULL
└── Cannot contain duplicates
```

Another example:

```yaml
- name: campus
  tests:
    - accepted_values:
        values:
          - LIMA
          - AREQUIPA
          - TRUJILLO
```

You can also test relationships:

```yaml
- name: student_id
  tests:
    - relationships:
        to: ref('dim_student')
        field: student_id
```

This checks referential integrity:

```text
fct_enrollments.student_id
          │
          ▼
dim_student.student_id
```

Run tests with:

```bash
dbt test
```

---

# 14. Generic tests vs custom tests

## Generic tests

Reusable tests:

```yaml
- unique
- not_null
- accepted_values
- relationships
```

## Custom singular tests

You can create your own SQL test.

Example:

```sql
SELECT
    student_id
FROM {{ ref('fct_enrollments') }}
WHERE enrollment_quantity < 0
```

If this query returns rows, the test fails.

The philosophy is:

> A test query should return **zero rows** when the data is valid.

---

# 15. Documentation

dbt lets you document models and columns.

Example:

```yaml
models:
  - name: fct_enrollments
    description: "Fact table containing student enrollment transactions."

    columns:
      - name: student_id
        description: "Unique student identifier."

      - name: enrollment_quantity
        description: "Number of enrollments."
```

Then dbt can generate documentation and lineage.

You can run:

```bash
dbt docs generate
```

and:

```bash
dbt docs serve
```

Conceptually, you get:

```text
fct_enrollments
│
├── Description
├── Columns
├── Tests
├── Upstream dependencies
└── Downstream dependencies
```

This makes dbt useful not only as a transformation tool, but also as a **data governance and documentation tool**.

---

# 16. Macros

Macros allow you to create reusable SQL logic using **Jinja**.

For example:

```sql
{% macro calculate_discount(amount, discount) %}

    {{ amount }} * (1 - {{ discount }})

{% endmacro %}
```

Then:

```sql
SELECT
    student_id,
    {{ calculate_discount('amount', 'discount_rate') }} AS net_amount
FROM {{ ref('stg_payments') }}
```

Macros are useful when:

* SQL logic is repeated.
* You support multiple databases.
* You need dynamic SQL.
* You want reusable transformations.

---

# 17. Jinja and templating

dbt combines SQL with Jinja.

Example:

```sql
SELECT
    student_id,
    course_id

FROM {{ ref('stg_enrollments') }}

WHERE enrollment_date >= '{{ var("start_date") }}'
```

dbt compiles the template before executing it.

You can use:

```text
{{ ref() }}
{{ source() }}
{{ config() }}
{{ var() }}
{{ this }}
```

And control structures:

```jinja
{% if target.name == 'prod' %}

    WHERE status = 'ACTIVE'

{% endif %}
```

This makes dbt more flexible than plain SQL scripts.

---

# 18. Compilation

dbt does not directly treat your model file as final SQL.

You write:

```sql
SELECT *
FROM {{ ref('stg_students') }}
```

dbt compiles it into database-specific SQL.

For example:

```sql
SELECT *
FROM analytics.stg_students
```

The process is:

```text
dbt Model
   │
   ▼
Jinja Rendering
   │
   ▼
Dependency Resolution
   │
   ▼
Compiled SQL
   │
   ▼
Execute in Data Warehouse
```

This is why the dbt workflow is often described as:

> **Write SQL → Compile → Execute inside the warehouse.**

---

# 19. `dbt run`, `dbt test`, `dbt build`

## Run models

```bash
dbt run
```

Runs the transformation models.

---

## Run tests

```bash
dbt test
```

Validates data quality.

---

## Build

```bash
dbt build
```

Typically executes the relevant dbt build graph, including models and their associated validation/build resources according to dependencies.

A simplified idea:

```text
dbt build
    │
    ├── Build models
    ├── Run tests
    └── Execute resources in dependency order
```

This is commonly useful in automated pipelines.

---

# 20. Select specific models

Suppose:

```text
stg_students
     │
     ▼
int_students
     │
     ▼
dim_students
```

You can select:

```bash
dbt run --select dim_students
```

You can also include its parents:

```bash
dbt run --select +dim_students
```

Or downstream dependencies:

```bash
dbt run --select dim_students+
```

Or the complete graph around it:

```bash
dbt run --select +dim_students+
```

This is extremely useful in development and CI/CD.

---

# 21. Sources and freshness

dbt can monitor whether source data is up to date.

Example:

```yaml
sources:
  - name: raw
    schema: raw

    tables:
      - name: enrollments
        loaded_at_field: updated_at

        freshness:
          warn_after:
            count: 12
            period: hour

          error_after:
            count: 24
            period: hour
```

Then:

```bash
dbt source freshness
```

Conceptually:

```text
Source last updated:
2026-08-30 01:00

Current time:
2026-08-30 10:00

Data age:
9 hours

Status:
✓ Fresh
```

This is very useful for data pipelines because you can detect:

```text
Power BI dashboard is outdated
        │
        ▼
Why?
        │
        ▼
Raw source has not been updated
```

---

# 22. Snapshots

Snapshots are used to track changes over time.

Imagine a student table:

### Today

```text
student_id | status
-----------|---------
1001       | ACTIVE
1002       | ACTIVE
```

### Next month

```text
student_id | status
-----------|---------
1001       | INACTIVE
1002       | ACTIVE
```

A snapshot can preserve the history:

```text
student_id | status   | valid_from | valid_to
-----------|----------|------------|---------
1001       | ACTIVE   | Jan        | Feb
1001       | INACTIVE | Feb        | NULL
1002       | ACTIVE   | Jan        | NULL
```

This is useful for:

* Slowly Changing Dimensions.
* Historical tracking.
* Status history.
* Audit requirements.

---

# 23. Seeds

A seed is a CSV file that dbt can load into your warehouse.

Example:

```text
seeds/
└── campuses.csv
```

```csv
campus_id,campus_name
1,Lima Centro
2,San Miguel
3,Los Olivos
```

Run:

```bash
dbt seed
```

dbt loads the CSV into the warehouse.

Seeds are useful for:

* Small lookup tables.
* Static mappings.
* Business rules.
* Configuration tables.

For example, you might have:

```text
course_category.csv
```

or:

```text
holiday_calendar.csv
```

---

# 24. A complete ELT example

Suppose you work with academic data.

## Step 1 — Sources

You have:

```text
SQL Server
├── Students
├── Courses
├── Enrollments
└── Payments
```

An ingestion tool loads them into:

```text
Data Warehouse
├── raw_students
├── raw_courses
├── raw_enrollments
└── raw_payments
```

---

## Step 2 — dbt staging

```text
models/staging/
├── stg_students.sql
├── stg_courses.sql
├── stg_enrollments.sql
└── stg_payments.sql
```

---

## Step 3 — dbt intermediate

```text
models/intermediate/
├── int_student_enrollments.sql
└── int_revenue_calculations.sql
```

---

## Step 4 — dbt marts

```text
models/marts/
├── dim_student.sql
├── dim_course.sql
├── dim_campus.sql
├── fct_enrollments.sql
└── fct_revenue.sql
```

The final architecture:

```text
                         INGESTION
Sources ───────────────────┐
                           ▼
                      RAW LAYER
                           │
                           ▼
                    dbt STAGING
                           │
                           ▼
                 dbt INTERMEDIATE
                           │
                           ▼
                     dbt MARTS
                      /       \
                     ▼         ▼
                Power BI    ML Models
```

---

# 25. Example project structure

A clean dbt project could look like:

```text
my_dbt_project/
│
├── models/
│   │
│   ├── staging/
│   │   ├── students/
│   │   │   ├── _students__models.yml
│   │   │   └── stg_students.sql
│   │   │
│   │   └── finance/
│   │       ├── _finance__models.yml
│   │       └── stg_payments.sql
│   │
│   ├── intermediate/
│   │   ├── int_student_enrollments.sql
│   │   └── int_revenue.sql
│   │
│   └── marts/
│       ├── core/
│       │   ├── dim_student.sql
│       │   └── dim_course.sql
│       │
│       └── finance/
│           └── fct_revenue.sql
│
├── macros/
├── seeds/
├── snapshots/
├── tests/
│
├── dbt_project.yml
└── profiles.yml
```

---

# 26. `dbt_project.yml`

This is the main project configuration.

Example:

```yaml
name: 'academic_analytics'
version: '1.0.0'

model-paths:
  - models

seed-paths:
  - seeds

macro-paths:
  - macros

snapshot-paths:
  - snapshots

models:

  academic_analytics:

    staging:
      +materialized: view

    intermediate:
      +materialized: view

    marts:
      +materialized: table
```

This means:

```text
staging       → views
intermediate  → views
marts         → tables
```

---

# 27. `profiles.yml`

The profile defines the connection to the data platform.

Conceptually:

```yaml
academic_analytics:

  target: dev

  outputs:

    dev:
      type: ...
      host: ...
      database: ...
      schema: ...
```

It allows you to have different environments:

```text
DEV
 │
 ├── Development
 │
 ▼
TEST
 │
 ├── Automated testing
 │
 ▼
PROD
 │
 └── Production
```

The same dbt project can run against different targets.

---

# 28. dbt and software engineering

One reason dbt is popular is that it applies software engineering practices to SQL.

## Version control

Your project can live in:

```text
Git
```

You can track changes like:

```text
Commit A:
Create stg_students

Commit B:
Add student validation

Commit C:
Change revenue calculation
```

---

## Pull requests

A team member changes:

```sql
fct_revenue.sql
```

Then:

```text
Developer
    │
    ▼
Pull Request
    │
    ▼
CI Pipeline
    │
    ├── Compile dbt
    ├── Run selected models
    └── Run tests
         │
         ▼
       Merge
```

---

# 29. dbt and CI/CD

A typical pipeline could be:

```text
Git Push
   │
   ▼
GitHub Actions / Azure DevOps
   │
   ▼
dbt deps
   │
   ▼
dbt compile
   │
   ▼
dbt build
   │
   ▼
Tests pass?
   │
   ├── No → Fail Pipeline
   │
   └── Yes
         │
         ▼
      Deploy / Run Production
```

This makes dbt transformations easier to manage like application code.

---

# 30. dbt packages

dbt supports reusable packages.

Conceptually:

```yaml
packages:
  - package: dbt-labs/dbt_utils
    version: 1.x.x
```

Then:

```bash
dbt deps
```

Packages can provide:

* Utility macros.
* Testing tools.
* Reusable models.
* Database-specific functionality.

---

# 31. What dbt does NOT do

This is important.

dbt is **not normally responsible for the complete data pipeline**.

### dbt usually does NOT handle:

```text
❌ Extracting data from Salesforce
❌ Calling REST APIs for ingestion
❌ Reading millions of source records directly from an ERP
❌ Moving files from SFTP
❌ Replacing an orchestration platform entirely
```

Instead, another tool may do:

```text
Sources
   │
   ▼
Airbyte / Fivetran / ADF / Fabric / Python
   │
   ▼
Data Warehouse
   │
   ▼
dbt
```

dbt focuses on:

```text
✓ SQL transformations
✓ Dependency management
✓ Data testing
✓ Documentation
✓ Lineage
✓ Version control workflows
✓ Reusable SQL
✓ Data modeling
```

---

# 32. dbt Core vs dbt Cloud

## dbt Core

The open-source command-line version.

You typically run:

```bash
dbt run
dbt test
dbt build
```

You manage:

* Your own environment.
* Scheduling/orchestration.
* CI/CD.
* Credentials.

Example:

```text
GitHub Actions
       │
       ▼
    dbt Core
       │
       ▼
    Snowflake
```

---

## dbt Cloud

A managed platform around dbt workflows.

It can provide capabilities such as:

```text
Development environment
        │
        ▼
Job scheduling
        │
        ▼
CI/CD integration
        │
        ▼
Documentation
        │
        ▼
Production jobs
```

The fundamental dbt development concepts remain largely the same.

---

# 33. dbt + Power BI architecture

For a typical Power BI architecture:

```text
SQL Server / APIs / Files
          │
          ▼
       Ingestion
          │
          ▼
    Data Warehouse
          │
          ▼
         dbt
          │
     ┌────┴─────┐
     ▼          ▼
 Dimensions    Facts
     │          │
     └────┬─────┘
          ▼
       Power BI
```

A good approach is often:

```text
RAW DATA
    ↓
dbt STAGING
    ↓
dbt BUSINESS LOGIC
    ↓
DIM / FACT
    ↓
Power BI Semantic Model
    ↓
Measures / DAX
    ↓
Reports
```

This separates responsibilities:

| Layer     | Responsibility                   |
| --------- | -------------------------------- |
| Ingestion | Get data                         |
| Warehouse | Store/process data               |
| dbt       | Transform and model data         |
| Power BI  | Semantic layer and visualization |

---

# 34. dbt and Python

Although dbt is primarily SQL-focused, Python can still be part of a broader data architecture.

For example:

```text
Python
  │
  ├── API ingestion
  ├── ML preprocessing
  └── Advanced transformations
         │
         ▼
      Warehouse
         │
         ▼
        dbt
         │
         ▼
    Analytics Layer
```

For your type of workflow involving **forecasting, ML models, pandas, and Power BI**, a useful architecture could be:

```text
                  SOURCE SYSTEMS
                         │
                         ▼
                   RAW DATABASE
                         │
                         ▼
                    dbt STAGING
                         │
                         ▼
                dbt ANALYTICS MART
                    /           \
                   ▼             ▼
             Power BI        ML Pipeline
                                 │
                                 ▼
                            Forecast Output
                                 │
                                 ▼
                              Warehouse
                                 │
                                 ▼
                                dbt
                                 │
                                 ▼
                             Power BI
```

For example, your ML process could generate:

```text
forecast_enrollments_raw
```

Then dbt could transform it into:

```text
fct_enrollment_forecast
```

with standardized columns such as:

```text
period
campus
course
actual
forecast
error
model_version
forecast_date
```

This creates a clean analytics layer for comparing:

```text
Actual vs Forecast
```

---

# 35. dbt execution lifecycle

When you execute:

```bash
dbt build
```

conceptually, dbt performs:

```text
1. Read project files
        │
        ▼
2. Parse models
        │
        ▼
3. Resolve ref() dependencies
        │
        ▼
4. Build DAG
        │
        ▼
5. Compile Jinja + SQL
        │
        ▼
6. Execute SQL in warehouse
        │
        ▼
7. Run tests
        │
        ▼
8. Generate artifacts/results
```

The important point is:

> **dbt is mainly the transformation and orchestration layer for SQL logic, while the data warehouse does the heavy computation.**

---

# 36. A simple mental model

Think about dbt like this:

### Without dbt

```text
SQL Script 1
SQL Script 2
SQL Script 3
SQL Script 4
```

You must manually manage:

```text
Which script runs first?
What depends on what?
Which tables should be rebuilt?
How do I test the data?
How do I document the columns?
How do I see lineage?
```

### With dbt

```text
Model A ──────┐
              ▼
Model B ───► Model D ───► Power BI
              ▲
Model C ──────┘
```

dbt manages the dependency graph and provides:

```text
SQL
+ dependencies
+ tests
+ documentation
+ lineage
+ version control
+ environments
```

---

# 37. The most important concepts to learn first

I recommend learning dbt in this order:

### Level 1 — Fundamentals

```text
1. dbt project
2. models
3. dbt run
4. source()
5. ref()
```

### Level 2 — Data modeling

```text
6. staging
7. intermediate
8. marts
9. dimensions
10. facts
```

### Level 3 — Reliability

```text
11. not_null
12. unique
13. relationships
14. accepted_values
15. source freshness
```

### Level 4 — Advanced

```text
16. incremental models
17. macros
18. Jinja
19. snapshots
20. packages
```

### Level 5 — Production

```text
21. Git
22. CI/CD
23. DEV / TEST / PROD
24. Orchestration
25. Monitoring
```

---

# Final summary

The best way to understand dbt is:

```text
dbt = SQL + Software Engineering for Data Transformations
```

Its role in ELT is:

```text
EXTRACT → Get the data
LOAD    → Put the data in the warehouse
TRANSFORM → dbt
```

And a modern architecture typically looks like:

```text
┌─────────────┐
│   Sources   │
└──────┬──────┘
       ▼
┌─────────────┐
│ Ingestion   │
└──────┬──────┘
       ▼
┌─────────────┐
│ RAW DATA    │
└──────┬──────┘
       ▼
┌─────────────┐
│ dbt Staging │
└──────┬──────┘
       ▼
┌──────────────┐
│ dbt Business │
│ Logic        │
└──────┬───────┘
       ▼
┌─────────────┐
│ Fact / Dim  │
└──────┬──────┘
       ├──────────────┐
       ▼              ▼
   Power BI       ML Models
```

For a data/ML workflow like yours, **dbt is especially useful for creating a standardized, tested analytics layer between your raw operational data and your forecasting/Power BI outputs**.
