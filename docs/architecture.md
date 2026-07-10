# ProcessIQ — System Architecture

## High-Level Architecture

```mermaid
graph TB
    subgraph Data Sources
        CSV[("Olist CSV Files<br/>data/raw/")]
    end

    subgraph Python ETL Pipeline
        MAIN["main.py<br/>CLI Entry Point"]
        CONFIG["config.py<br/>Settings"]
        DB["database.py<br/>Connection Manager"]
        ETL["etl.py<br/>Orchestrator"]
        CLEAN["cleaning.py<br/>Data Cleaning"]
        VALID["validation.py<br/>Data Validation"]
        LOG["logger.py<br/>Logging"]
        UTIL["utils.py<br/>Utilities"]
    end

    subgraph PostgreSQL Database
        STG[("Staging Schema<br/>Raw TEXT tables")]
        PROD[("Analytics Schema<br/>Typed & constrained")]
        VIEWS["Views<br/>Pre-joined analytical"]
        MVIEWS["Materialized Views<br/>Pre-aggregated KPIs"]
    end

    subgraph SQL Analytics
        BIZ["Business Analytics<br/>52 queries"]
        PI["Process Intelligence<br/>23 queries"]
    end

    subgraph Power BI
        PQ["Power Query<br/>Data Transformation"]
        DM["Data Model<br/>Star Schema"]
        DAX["DAX Measures<br/>100+ measures"]
        REPORTS["10 Report Pages"]
    end

    CSV -->|Extract| ETL
    ETL -->|Load raw| STG
    STG -->|Clean & Validate| CLEAN
    CLEAN --> VALID
    VALID -->|Insert| PROD
    PROD --> VIEWS
    PROD --> MVIEWS
    VIEWS --> BIZ
    VIEWS --> PI
    PROD -->|Direct Query / Import| PQ
    PQ --> DM
    DM --> DAX
    DAX --> REPORTS

    MAIN --> CONFIG
    MAIN --> DB
    MAIN --> ETL
    ETL --> CLEAN
    ETL --> VALID
    ETL --> DB
    CONFIG --> LOG
    DB --> LOG
    ETL --> LOG
```

---

## Data Flow

```mermaid
flowchart LR
    A["9 CSV Files"] -->|pandas.read_csv| B["Staging Tables<br/>(TEXT columns)"]
    B -->|Clean & Validate| C["Production Tables<br/>(Typed, Constrained)"]
    C -->|SQL Aggregation| D["Views &<br/>Materialized Views"]
    D -->|Power Query| E["Power BI<br/>Star Schema"]
    E -->|DAX| F["Dashboards<br/>& Reports"]
```

---

## Module Dependency Graph

```mermaid
graph TD
    main --> config
    main --> database
    main --> etl
    main --> logger

    etl --> database
    etl --> cleaning
    etl --> validation
    etl --> config
    etl --> logger
    etl --> utils

    database --> config
    database --> logger
    database --> utils

    cleaning --> logger
    validation --> logger

    utils --> logger

    config --> dotenv[python-dotenv]
    database --> sqlalchemy[SQLAlchemy]
    cleaning --> pandas[pandas]
    cleaning --> numpy[numpy]
```

---

## Database Schema Architecture

```mermaid
graph TB
    subgraph Staging Schema
        S1[stg_customers]
        S2[stg_sellers]
        S3[stg_geolocation]
        S4[stg_products]
        S5[stg_orders]
        S6[stg_order_items]
        S7[stg_order_payments]
        S8[stg_order_reviews]
        S9[stg_product_category_translation]
    end

    subgraph Analytics Schema - Tables
        T1[customers]
        T2[sellers]
        T3[geolocation]
        T4[products]
        T5[orders]
        T6[order_items]
        T7[order_payments]
        T8[order_reviews]
        T9[product_category_translation]
    end

    subgraph Analytics Schema - Views
        V1[v_order_details]
        V2[v_customer_orders]
        V3[v_seller_performance]
        V4[v_product_performance]
        V5[v_delivery_performance]
    end

    subgraph Analytics Schema - Materialized Views
        MV1[mv_monthly_revenue]
        MV2[mv_customer_rfm]
        MV3[mv_seller_scorecard]
        MV4[mv_delivery_sla]
    end

    S1 -.->|ETL| T1
    S2 -.->|ETL| T2
    S3 -.->|ETL| T3
    S4 -.->|ETL| T4
    S5 -.->|ETL| T5
    S6 -.->|ETL| T6
    S7 -.->|ETL| T7
    S8 -.->|ETL| T8
    S9 -.->|ETL| T9

    T1 --> V1
    T5 --> V1
    T6 --> V1
    T4 --> V1
    T2 --> V1

    T1 --> V2
    T5 --> V2

    T2 --> V3
    T5 --> V3

    T4 --> V4
    T6 --> V4

    T5 --> V5
    T1 --> V5
```

---

## Technology Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| **Storage** | PostgreSQL 15+ | Relational database with advanced analytics functions |
| **ETL** | Python 3.10+ | Pipeline orchestration, cleaning, validation |
| **ORM** | SQLAlchemy 2.0 | Database connection management and query execution |
| **Data Processing** | pandas, NumPy | DataFrame operations, type casting, aggregation |
| **Visualization** | Power BI Desktop | Interactive dashboards and reports |
| **Query Language** | SQL (PostgreSQL) | Analytics queries, views, materialized views |
| **Transformation** | Power Query (M) | Power BI data shaping and calendar generation |
| **Measures** | DAX | Business logic and KPI calculations |
| **Version Control** | Git | Source code management |
