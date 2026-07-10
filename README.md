<p align="center">
  <h1 align="center">⚙️ ProcessIQ</h1>
  <p align="center"><strong>Enterprise Process Intelligence Platform</strong></p>
  <p align="center">
    <em>End-to-end analytics engineering project transforming raw e-commerce data into actionable business intelligence and process optimization insights.</em>
  </p>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Python-3.10+-blue?logo=python&logoColor=white" alt="Python">
  <img src="https://img.shields.io/badge/PostgreSQL-15+-336791?logo=postgresql&logoColor=white" alt="PostgreSQL">
  <img src="https://img.shields.io/badge/Power%20BI-Desktop-F2C811?logo=powerbi&logoColor=black" alt="Power BI">
  <img src="https://img.shields.io/badge/pandas-2.2-150458?logo=pandas&logoColor=white" alt="pandas">
  <img src="https://img.shields.io/badge/SQLAlchemy-2.0-red?logo=sqlalchemy&logoColor=white" alt="SQLAlchemy">
  <img src="https://img.shields.io/badge/License-MIT-green" alt="MIT License">
</p>

---

## 📋 Overview

**ProcessIQ** is a production-quality analytics engineering project that analyzes the [Olist Brazilian E-Commerce Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (100K+ orders) and delivers:

- 🏗️ **Normalized PostgreSQL database** with staging and production schemas
- 🐍 **Modular Python ETL pipeline** with cleaning, validation, and error handling
- 📊 **75+ SQL analytics queries** using CTEs, window functions, and advanced techniques
- ⚙️ **Process Intelligence metrics** inspired by Celonis (cycle time, bottlenecks, SLA)
- 📈 **10 Power BI report pages** with 100+ DAX measures and complete design specifications
- 📖 **Enterprise documentation** including architecture, ER diagrams, and data dictionary

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        ProcessIQ Platform                        │
│                                                                   │
│  ┌──────────┐    ┌──────────────┐    ┌──────────────────────┐   │
│  │ CSV Files │───▶│ Python ETL   │───▶│ PostgreSQL Database  │   │
│  │ (9 files) │    │ Pipeline     │    │ ┌────────┐┌────────┐ │   │
│  └──────────┘    │ • Extract    │    │ │Staging ││Analytics│ │   │
│                   │ • Clean      │    │ │Schema  ││Schema   │ │   │
│                   │ • Validate   │    │ └────────┘└────────┘ │   │
│                   │ • Load       │    │ ┌────────┐┌────────┐ │   │
│                   └──────────────┘    │ │Views   ││Mat.    │ │   │
│                                       │ │        ││Views   │ │   │
│                                       │ └────────┘└────────┘ │   │
│                                       └──────────┬───────────┘   │
│                                                   │               │
│                    ┌──────────────────────────────┼──────┐        │
│                    │         SQL Analytics        │      │        │
│                    │  • 52 Business Queries       │      │        │
│                    │  • 23 Process Intelligence   │      │        │
│                    └──────────────────────────────┘      │        │
│                                                   │               │
│                                       ┌───────────▼───────────┐  │
│                                       │      Power BI         │  │
│                                       │  • Star Schema Model  │  │
│                                       │  • 100+ DAX Measures  │  │
│                                       │  • 10 Report Pages    │  │
│                                       └───────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🛠️ Tech Stack

| Layer | Technology |
|-------|-----------|
| **Database** | PostgreSQL 15+ |
| **ETL** | Python 3.10+, pandas, NumPy |
| **ORM** | SQLAlchemy 2.0, psycopg2 |
| **Visualization** | Power BI Desktop, DAX, Power Query (M) |
| **Version Control** | Git |
| **IDE** | VS Code |

---

## 📁 Project Structure

```
processiq-enterprise-intelligence/
│
├── 📂 data/
│   └── raw/                          # Olist CSV files (not committed)
│
├── 📂 src/                           # Python ETL pipeline
│   ├── __init__.py                   # Package metadata
│   ├── config.py                     # Centralized settings from .env
│   ├── logger.py                     # Structured logging (console + file)
│   ├── utils.py                      # Shared utilities and decorators
│   ├── database.py                   # DB connection and schema management
│   ├── cleaning.py                   # Per-table data cleaning functions
│   ├── validation.py                 # Data quality validation framework
│   ├── etl.py                        # ETL orchestrator (extract/transform/load)
│   └── main.py                       # CLI entry point
│
├── 📂 sql/
│   ├── ddl/                          # Database schema definitions
│   │   ├── 01_create_schema.sql      # Schema creation
│   │   ├── 02_staging_tables.sql     # Raw landing tables
│   │   ├── 03_production_tables.sql  # Typed, constrained tables
│   │   ├── 04_indexes.sql           # Performance indexes
│   │   ├── 05_views.sql             # Analytical views
│   │   └── 06_materialized_views.sql # Pre-computed aggregations
│   │
│   ├── analytics/                    # Business analytics queries (52)
│   │   ├── 01_revenue_analytics.sql
│   │   ├── 02_customer_analytics.sql
│   │   ├── 03_product_analytics.sql
│   │   ├── 04_seller_analytics.sql
│   │   ├── 05_payment_analytics.sql
│   │   ├── 06_review_analytics.sql
│   │   └── 07_geographical_analytics.sql
│   │
│   └── process_intelligence/         # Celonis-inspired metrics (23)
│       ├── 01_order_lifecycle.sql
│       ├── 02_delivery_performance.sql
│       ├── 03_bottleneck_analysis.sql
│       ├── 04_payment_process.sql
│       └── 05_customer_journey.sql
│
├── 📂 powerbi/                       # Power BI design documentation
│   ├── data_model.md                 # Star schema design
│   ├── power_query_transformations.md # M code for all tables
│   ├── dax_measures.md              # 100+ DAX measures
│   └── report_design.md            # 10 page specifications
│
├── 📂 docs/                          # Project documentation
│   ├── architecture.md               # System architecture diagrams
│   ├── er_diagram.md                 # Entity-relationship diagram
│   ├── data_dictionary.md           # Column-level documentation
│   ├── database_guide.md            # PostgreSQL setup and admin
│   ├── installation_guide.md        # Step-by-step setup
│   └── business_questions.md        # 75 questions catalog
│
├── 📂 logs/                          # Pipeline logs (auto-generated)
│
├── .env.example                      # Environment variable template
├── .gitignore                        # Git ignore rules
├── requirements.txt                  # Python dependencies
└── README.md                         # This file
```

---

## 🚀 Quick Start

### 1. Prerequisites

- Python 3.10+
- PostgreSQL 15+
- [Olist Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) CSVs in `data/raw/`

### 2. Setup

```bash
# Clone
git clone https://github.com/your-username/processiq-enterprise-intelligence.git
cd processiq-enterprise-intelligence

# Virtual environment
python -m venv venv
venv\Scripts\activate          # Windows
# source venv/bin/activate     # macOS/Linux

# Dependencies
pip install -r requirements.txt

# Configure
cp .env.example .env
# Edit .env with your PostgreSQL credentials
```

### 3. Run

```bash
# Full pipeline
python -m src.main

# Individual steps
python -m src.main --step schema     # Create database objects
python -m src.main --step extract    # CSV → staging
python -m src.main --step transform  # staging → analytics
python -m src.main --step refresh    # Refresh materialized views
```

---

## 📊 Features

### Database Design
- ✅ Normalized schema with staging and production layers
- ✅ 9 production tables with PKs, FKs, CHECK constraints
- ✅ 22+ indexes for query performance
- ✅ 5 analytical views
- ✅ 4 materialized views with refresh support

### ETL Pipeline
- ✅ Modular Python architecture (8 modules)
- ✅ CSV → staging → cleaning → validation → production
- ✅ Per-table cleaning (type casting, deduplication, normalization)
- ✅ Validation framework (nulls, uniqueness, ranges, FK integrity)
- ✅ Structured logging with file rotation
- ✅ CLI with individual step support

### Business Analytics (52 queries)
- ✅ Revenue trends, growth, Pareto analysis
- ✅ RFM segmentation, CLV, cohort retention
- ✅ Product performance, category analysis
- ✅ Seller scorecards, fulfillment rates
- ✅ Payment method analysis, installment patterns
- ✅ Review correlation, response time analysis
- ✅ Geographical insights, cross-state shipping

### Process Intelligence (23 queries)
- ✅ Order-to-Delivery Cycle Time
- ✅ SLA Compliance with severity classification
- ✅ Process Bottleneck identification
- ✅ Late delivery root cause analysis
- ✅ Payment-to-approval delay analysis
- ✅ Customer journey mapping
- ✅ Churn risk signals

### Power BI (Design Ready)
- ✅ Star schema data model
- ✅ Power Query M code for all tables
- ✅ 100+ DAX measures across all domains
- ✅ 10 report page specifications with visual layouts

---

## 📈 Report Pages

| # | Page | Focus |
|---|------|-------|
| 1 | Executive Dashboard | High-level KPIs, revenue trend, payment split |
| 2 | Sales Analytics | Revenue deep-dive, growth, AOV, categories |
| 3 | Customer Analytics | RFM segmentation, CLV, retention, acquisition |
| 4 | Product Analytics | Category performance, Pareto, freight analysis |
| 5 | Delivery Analytics | SLA compliance, delivery funnel, bottlenecks |
| 6 | Seller Analytics | Seller scorecards, fulfillment, concentration |
| 7 | Payment Analytics | Payment methods, installments, approval times |
| 8 | Review Analytics | Score distribution, satisfaction trends, NPS |
| 9 | Process Intelligence | Celonis-inspired process mining dashboard |
| 10 | Executive Insights | Narrative summary, forecasts, action items |

---

## 🗄️ SQL Techniques Demonstrated

| Technique | Count |
|-----------|-------|
| JOIN (INNER, LEFT, CROSS) | 75 |
| Common Table Expressions (CTE) | 45+ |
| Window Functions (SUM/AVG/COUNT OVER) | 30+ |
| RANK / DENSE_RANK / ROW_NUMBER | 15+ |
| LAG / LEAD | 12+ |
| CASE expressions | 40+ |
| NTILE | 3 |
| PERCENTILE_CONT | 10+ |
| COUNT FILTER (PostgreSQL) | 20+ |
| Subqueries | 15+ |

---

## 🔮 Future Improvements

- [ ] **dbt Integration** — Replace raw SQL analytics with dbt models and tests
- [ ] **Apache Airflow** — Orchestrate ETL on a scheduled basis
- [ ] **Real-time Dashboard** — Streamlit or Dash for live web dashboards
- [ ] **Machine Learning** — Churn prediction, demand forecasting, anomaly detection
- [ ] **Data Quality Framework** — Great Expectations integration
- [ ] **CI/CD Pipeline** — GitHub Actions for automated testing
- [ ] **Docker** — Containerized PostgreSQL and Python environment
- [ ] **API Layer** — FastAPI endpoints for KPI access
- [ ] **Incremental Loading** — CDC-based ETL for ongoing updates
- [ ] **Automated Reports** — Scheduled PDF/email report generation

---

## 📄 Documentation

| Document | Description |
|----------|-------------|
| [Architecture](docs/architecture.md) | System architecture with Mermaid diagrams |
| [ER Diagram](docs/er_diagram.md) | Entity-relationship diagram |
| [Data Dictionary](docs/data_dictionary.md) | Column-level table documentation |
| [Database Guide](docs/database_guide.md) | PostgreSQL setup and administration |
| [Installation Guide](docs/installation_guide.md) | Step-by-step setup instructions |
| [Business Questions](docs/business_questions.md) | Catalog of 75 analytics questions |

---

## 📜 License

This project is licensed under the MIT License.

---

## 🙏 Acknowledgments

- **Dataset**: [Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) by Olist
- **Inspiration**: Process mining concepts from [Celonis](https://www.celonis.com/)
