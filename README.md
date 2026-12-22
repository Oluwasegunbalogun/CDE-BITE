# CDE-BITE

## 1. Project Overview

CDE-BITE is an end-to-end data engineering project that integrates operational data from multiple sources into an Azure-based lakehouse.

The project demonstrates cloud infrastructure provisioning, data ingestion, data processing, transformation, orchestration, and data quality testing.

The solution uses a medallion architecture with Bronze, Silver, and Gold data layers.

## 2. Project Objectives

The project aims to:

- Integrate data from multiple operational sources.
- Automate data ingestion into Azure Data Lake Storage Gen2.
- Process raw data into Delta tables.
- Transform Bronze data into structured Silver and Gold datasets.
- Orchestrate pipeline execution using Apache Airflow.
- Implement data quality checks and reconciliation tests.
- Provision cloud infrastructure using Terraform.
- Apply version control and automated repository checks using GitHub Actions.

## 3. Architecture

The pipeline follows a medallion architecture.

### Data Sources

The project integrates data from:

- Supabase PostgreSQL.
- AWS S3 Parquet datasets.
- Private Google Sheets.

### Data Ingestion

Airbyte extracts data from the source systems and loads it into Azure Data Lake Storage Gen2.

The Landing layer stores the ingested datasets before downstream processing.

### Bronze Layer

Azure Databricks processes the landed datasets using PySpark notebooks.

The notebooks write the datasets as Delta tables in the Bronze schema.

The Bronze layer preserves source-level data for downstream transformations.

### Silver Layer

dbt transforms Bronze datasets into cleaned and structured tables.

The Silver models apply business logic, standardization, and data preparation for analytical use.

### Gold Layer

dbt builds analytical marts in the Gold schema.

The analytical models support:

- Delivery performance analysis.
- Order economics analysis.
- Promotional performance analysis.

### Orchestration

Apache Airflow coordinates the pipeline stages, including Airbyte synchronization, Databricks Bronze processing, and dbt execution.

### Architecture Flow

```text
Supabase PostgreSQL ─┐
AWS S3 ──────────────┼──> Airbyte
Google Sheets ──────┘       |
                            v
                   Azure Data Lake
                       Landing
                            |
                            v
                     Azure Databricks
                         PySpark
                            |
                            v
                         Bronze
                       Delta Lake
                            |
                            v
                           dbt
                            |
                 ┌──────────┴──────────┐
                 v                     v
               Silver                 Gold
           Cleaned Data         Analytical Marts

       Apache Airflow orchestrates pipeline execution.
       Terraform provisions Azure infrastructure.
```

## 4. Technology Stack

| Area                   | Technology                        |
| ---------------------- | --------------------------------- |
| Source systems         | PostgreSQL, AWS S3, Google Sheets |
| Data ingestion         | Airbyte                           |
| Cloud platform         | Microsoft Azure                   |
| Infrastructure as Code | Terraform                         |
| Data lake              | Azure Data Lake Storage Gen2      |
| Data processing        | Azure Databricks, PySpark         |
| Table format           | Delta Lake                        |
| Data transformation    | dbt Core, dbt-databricks          |
| Orchestration          | Apache Airflow                    |
| Version control        | Git, GitHub                       |
| Continuous Integration | GitHub Actions                    |

## 5. Cloud Infrastructure

Terraform provisions and manages the Azure infrastructure.

The deployment includes:

- Azure Resource Group.
- Azure Storage Account with hierarchical namespace enabled.
- Azure Data Lake Storage filesystem.
- Data lake directory structure.
- Azure Databricks Access Connector.
- Unity Catalog storage credential.
- Unity Catalog external location.
- Required storage access permissions.

### Azure Configuration

| Setting             | Value          |
| ------------------- | -------------- |
| Resource Group      | rg-cdebite     |
| Storage Account     | cdebiteoob     |
| Storage Filesystem  | cdebite        |
| Azure Region        | France Central |
| Unity Catalog       | cdebite        |
| Infrastructure Tool | Terraform      |

The data lake uses separate Landing, Bronze, and managed storage paths.

The Terraform backend stores remote state in Azure Storage and uses Azure CLI authentication with Microsoft Entra ID.

The project uses managed identity and role-based access control for supported storage access operations.

## 6. Data Ingestion

Airbyte handles ingestion from the three source systems.

### PostgreSQL Datasets

| Dataset     | Rows Validated |
| ----------- | -------------: |
| Users       |          2,000 |
| Restaurants |            120 |
| Couriers    |            150 |
| Orders      |         15,500 |
| Order Items |         38,754 |
| Payments    |         17,327 |

### AWS S3 Datasets

| Dataset          | Rows Validated |
| ---------------- | -------------: |
| App Events       |         77,490 |
| Driver GPS Pings |         80,073 |

### Google Sheets Datasets

| Dataset                         | Rows Validated |
| ------------------------------- | -------------: |
| Courier Shifts and Incentives   |          3,472 |
| Marketing Campaigns and Promos  |              5 |
| Restaurant Commission Contracts |            240 |
| Support Refunds and Disputes    |            662 |

The ingestion checks confirmed the expected datasets and row counts in the Landing layer.

## 7. Data Transformation

The dbt project is located at:

```text
dbt/cdebite_dbt/
```

It contains:

- Bronze source definitions.
- Staging models for the Silver layer.
- Analytical marts for the Gold layer.
- Custom schema naming logic.
- Singular SQL data quality tests.

The project uses the `cdebite` Unity Catalog.

### Silver Models

The staging models prepare source datasets for analytical processing.

### Gold Models

The analytical marts include:

- `fct_delivery_performance`
- `fct_order_economics`
- `fct_promo_performance`

The models are materialized as tables in their respective schemas.

The dbt runtime profile is maintained outside this repository to keep connection credentials separate from source control.

## 8. Orchestration

Apache Airflow coordinates pipeline execution.

The main DAG follows this sequence:

1. Trigger Airbyte synchronization.
2. Execute the Databricks Bronze notebook.
3. Run dbt transformations and tests.

A separate test DAG supports execution against existing Landing data when no active Airbyte connections are available.

Airflow runs in a separate local Docker Compose environment.

Its runtime configuration, connection definitions, and credentials remain outside this repository.

## 9. Data Quality and Validation

Data quality checks help verify data consistency, business rules, and transformation results.

The dbt test suite includes checks for:

- Delivery duration reconciliation.
- Delivery outcome mapping.
- Delivery timestamp chronology.
- Estimated distance validity.
- Gross platform revenue reconciliation.
- Order economics reconciliation.
- Order total reconciliation.
- Promotional campaign date validity.
- Promotional discount rule consistency.
- Expected promotional discount validity.
- Refund amount validity.

### Validation Results

| Validation                         | Result    |
| ---------------------------------- | --------- |
| PostgreSQL ingestion checks        | Passed    |
| AWS S3 ingestion checks            | Passed    |
| Google Sheets ingestion checks     | Passed    |
| Bronze Delta table creation        | Validated |
| dbt tests passed                   | 30        |
| dbt warnings                       | 1         |
| dbt errors                         | 0         |
| Terraform formatting               | Passed    |
| Terraform configuration validation | Passed    |

One dbt warning remains relating to promotional discount validation. No dbt test errors were recorded in the reported test run.

## 10. Repository Structure

```text
CDE-BITE/
│
├── .github/
│   └── workflows/
│       └── ci.yml
│
├── dags/
│   ├── cdebite_airbyte_ingestion.py
│   └── cdebite_airbyte_ingestion_test.py
│
├── dbt/
│   └── cdebite_dbt/
│       ├── analyses/
│       ├── macros/
│       ├── models/
│       │   ├── staging/
│       │   └── marts/
│       ├── seeds/
│       ├── snapshots/
│       ├── tests/
│       ├── dbt_project.yml
│       └── README.md
│
├── terraform/
│   ├── backend.tf
│   ├── main.tf
│   ├── provider.tf
│   └── .terraform.lock.hcl
│
├── .gitignore
├── LICENSE
└── README.md
```

## 11. Continuous Integration

GitHub Actions provides automated repository checks on pushes and pull requests targeting the `main` branch.

The current workflow checks:

1. Terraform formatting.
2. Terraform initialization without the remote backend.
3. Terraform configuration validity.

The workflow does not deploy infrastructure or execute the data pipeline.

These checks help identify Terraform configuration issues before changes are merged.

## 12. Security and Configuration Management

The repository follows these security practices:

- Secrets and local environment files are excluded from version control.
- Terraform state files and backups are excluded from version control.
- Databricks and Airflow runtime credentials remain outside the repository.
- dbt connection profiles remain outside the repository.
- Azure storage access uses Microsoft Entra ID and managed identity where supported.
- Runtime configuration is separated from application code.

No credentials or access tokens should be committed to this repository.

## 13. Getting Started

### Prerequisites

The following tools and services are required to run the project:

- Git.
- Terraform.
- Azure CLI.
- An Azure subscription with the required permissions.
- An Azure Databricks workspace.
- Airbyte.
- Apache Airflow.
- Docker and Docker Compose.
- Python.
- dbt Core.
- dbt Databricks adapter.

### Clone the Repository

```bash
git clone https://github.com/Oluwasegunbalogun/CDE-BITE.git
cd CDE-BITE
```

### Terraform Validation

Navigate to the Terraform directory:

```bash
cd terraform
```

Check formatting:

```bash
terraform fmt -check -recursive
```

Initialize Terraform without connecting to the remote backend:

```bash
terraform init -backend=false
```

Validate the configuration:

```bash
terraform validate
```

For normal infrastructure operations, configure Azure CLI authentication and ensure the remote Terraform state backend is accessible before running Terraform initialization with the backend enabled.

### dbt Validation

Navigate to the dbt project:

```bash
cd dbt/cdebite_dbt
```

Configure the external dbt profile and required environment variables before running:

```bash
dbt debug --target dev
```

Build the project:

```bash
dbt build --target dev
```

The dbt profile and credentials are maintained outside the repository.

### Airflow

The Airflow environment runs separately through Docker Compose.

Configure the required Airflow connections, runtime environment variables, and mounted dbt project and profile paths before enabling the DAGs.

## 14. Known Limitations and Outstanding Work

The following items remain outside the completed implementation or require further attention:

- Power BI reporting is outside the current implementation scope.
- Azure Storage data-plane operations currently return an `AccountIsDisabled` error. This prevents access to the remote Terraform state backend and requires resolution before further remote Terraform operations.
- The current GitHub Actions workflow validates Terraform configuration but does not deploy infrastructure or run the complete data pipeline.
- The promotional discount data quality warning requires further investigation.

The Azure Storage access issue does not change the successful Terraform configuration validation result. However, remote state access and infrastructure operations remain blocked until the storage issue is resolved.

## 15. Project Scope

CDE-BITE demonstrates an end-to-end data engineering workflow covering:

- Multi-source data ingestion.
- Azure cloud infrastructure provisioning.
- Data lake storage.
- PySpark and Delta Lake processing.
- Bronze, Silver, and Gold data layers.
- dbt transformations and data quality testing.
- Apache Airflow orchestration.
- Git-based version control.
- GitHub Actions continuous integration.
