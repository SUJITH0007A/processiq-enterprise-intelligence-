# ProcessIQ — Installation Guide

## Prerequisites

| Tool | Minimum Version | Download |
|------|----------------|----------|
| Python | 3.10+ | [python.org](https://www.python.org/downloads/) |
| PostgreSQL | 15+ | [postgresql.org](https://www.postgresql.org/download/) |
| Git | 2.30+ | [git-scm.com](https://git-scm.com/downloads) |
| Power BI Desktop | Latest | [Microsoft Store](https://aka.ms/pbidesktopstore) |
| VS Code | Latest (optional) | [code.visualstudio.com](https://code.visualstudio.com/) |

---

## Step 1 — Clone the Repository

```bash
git clone https://github.com/your-username/processiq-enterprise-intelligence.git
cd processiq-enterprise-intelligence
```

---

## Step 2 — Set Up Python Environment

```bash
# Create virtual environment
python -m venv venv

# Activate (Windows)
venv\Scripts\activate

# Activate (macOS/Linux)
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt
```

---

## Step 3 — Prepare the Dataset

Download the [Olist Brazilian E-Commerce Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) from Kaggle and place the CSV files in `data/raw/`:

```
data/raw/
├── olist_customers_dataset.csv
├── olist_geolocation_dataset.csv
├── olist_order_items_dataset.csv
├── olist_order_payments_dataset.csv
├── olist_order_reviews_dataset.csv
├── olist_orders_dataset.csv
├── olist_products_dataset.csv
├── olist_sellers_dataset.csv
└── product_category_name_translation.csv
```

If you have the `dataset.zip` file, extract it:

```bash
# Windows
Expand-Archive -Path dataset.zip -DestinationPath data/raw/

# macOS/Linux
unzip dataset.zip -d data/raw/
```

---

## Step 4 — Configure PostgreSQL

### Create the database

```sql
-- Using psql
CREATE DATABASE processiq;
```

### Configure connection

Copy the environment template and edit with your credentials:

```bash
cp .env.example .env
```

Edit `.env`:

```env
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=processiq
POSTGRES_USER=postgres
POSTGRES_PASSWORD=your_password_here
```

---

## Step 5 — Run the ETL Pipeline

### Full pipeline (recommended for first run)

```bash
python -m src.main
```

This will:
1. Create schemas (staging + analytics)
2. Create all tables, indexes, views, materialized views
3. Load CSVs into staging tables
4. Clean and validate data
5. Load into production (analytics) tables
6. Refresh materialized views

### Individual steps

```bash
python -m src.main --step schema      # DDL only
python -m src.main --step extract     # CSV → staging only
python -m src.main --step transform   # staging → analytics only
python -m src.main --step refresh     # Refresh materialized views only
```

---

## Step 6 — Run Analytics Queries

Execute the business analytics and process intelligence queries:

```bash
# Using psql
psql -U postgres -d processiq -f sql/analytics/01_revenue_analytics.sql
psql -U postgres -d processiq -f sql/process_intelligence/01_order_lifecycle.sql
```

---

## Step 7 — Set Up Power BI

1. Open **Power BI Desktop**
2. Get Data → **PostgreSQL database**
3. Enter server: `localhost`, database: `processiq`
4. Import the `analytics` schema tables
5. Follow the Power Query transformations in `powerbi/power_query_transformations.md`
6. Create measures from `powerbi/dax_measures.md`
7. Build report pages following `powerbi/report_design.md`

---

## Troubleshooting

### Common Issues

| Issue | Solution |
|-------|---------|
| `psycopg2` install fails | Use `pip install psycopg2-binary` (already in requirements.txt) |
| Connection refused | Verify PostgreSQL is running: `pg_isready` |
| Permission denied | Grant privileges: `GRANT ALL ON DATABASE processiq TO your_user` |
| CSV not found | Verify files are in `data/raw/` with exact Olist filenames |
| Encoding errors | Ensure CSVs are UTF-8 encoded |

### Logs

Pipeline logs are written to `logs/processiq.log` with rotation (5 MB × 5 files).

```bash
# Tail logs (Windows PowerShell)
Get-Content logs/processiq.log -Tail 50 -Wait

# Tail logs (macOS/Linux)
tail -f logs/processiq.log
```
