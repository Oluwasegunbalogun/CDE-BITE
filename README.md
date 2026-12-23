# CDE-BITE

CDE-BITE is an end-to-end data engineering project for a food delivery business operating in Lisbon, Porto, Braga and Coimbra. It brings data from three source systems into an Azure lakehouse and models it for delivery, order economics and promotion analysis.

## Contents

- [Business problems](#business-problems)
- [Architecture](#architecture)
- [Technology stack](#technology-stack)
- [Data sources](#data-sources)
- [Transformation layers](#transformation-layers)
- [Business and calculation assumptions](#business-and-calculation-assumptions)
- [Orchestration](#orchestration)
- [Data quality](#data-quality)
- [Infrastructure and security](#infrastructure-and-security)
- [Continuous integration](#continuous-integration)
- [Repository structure](#repository-structure)
- [Getting started](#getting-started)
- [Limitations and next steps](#limitations-and-next-steps)

## Business problems

| Problem | Question the data should answer | Gold model |
|---|---|---|
| Order profitability is unclear | What does each order contribute after refunds and other order-level amounts? | `fct_order_economics` |
| Delivery delays are hard to explain | How long do deliveries take, and what was the outcome? | `fct_delivery_performance` |
| Promotion results are hard to verify | Which promotions were used, and did they follow campaign rules? | `fct_promo_performance` |

Data quality runs across all three. Retried payments, repeated GPS pings and hand-maintained spreadsheets distort the numbers unless one set of rules handles them.

## Architecture

![CDE-BITE architecture](docs/architecture.png)

Apache Airflow orchestrates the Airbyte sync, the Databricks Bronze notebook and the dbt run. Terraform provisions the Azure infrastructure.

## Technology stack

| Area | Technology |
|---|---|
| Source systems | PostgreSQL, AWS S3, Google Sheets |
| Ingestion | Airbyte |
| Cloud platform | Microsoft Azure |
| Infrastructure as code | Terraform |
| Data lake | Azure Data Lake Storage Gen2 |
| Processing | Azure Databricks, PySpark |
| Table format | Delta Lake |
| Transformation and testing | dbt Core, dbt-databricks |
| Orchestration | Apache Airflow |
| Containers | Docker, Docker Compose |
| Version control and CI | Git, GitHub Actions |

## Data sources

The project ingests 12 datasets and 235,793 records.

| Source | Dataset | Rows validated |
|---|---|---:|
| Supabase PostgreSQL | users | 2,000 |
| Supabase PostgreSQL | restaurants | 120 |
| Supabase PostgreSQL | couriers | 150 |
| Supabase PostgreSQL | orders | 15,500 |
| Supabase PostgreSQL | order_items | 38,754 |
| Supabase PostgreSQL | payments | 17,327 |
| AWS S3 | app_events | 77,490 |
| AWS S3 | driver_gps_pings | 80,073 |
| Google Sheets | courier_shifts_incentives | 3,472 |
| Google Sheets | marketing_campaigns_promos | 5 |
| Google Sheets | restaurant_commission_contracts | 240 |
| Google Sheets | support_refunds_disputes | 662 |

The counts were checked in the Landing layer.

## Transformation layers

| Layer | Built with | What happens |
|---|---|---|
| Landing | Airbyte | Stores the extracted files |
| Bronze | PySpark | Expands the Airbyte JSON payload into Delta tables and drops Airbyte metadata columns. Business values stay as received |
| Silver | dbt staging models | Cleans and standardises the data and applies business rules |
| Gold | dbt marts | Builds the three analytical fact tables |

The dbt project is in `dbt/cdebite_dbt/` and uses the `cdebite` Unity Catalog. The runtime profile stays outside the repository.

## Business and calculation assumptions

These rules shape the numbers in the Silver and Gold layers.

| Area | Assumption or rule | Effect on the numbers |
|---|---|---|
| Payment revenue | Only payments with `payment_status = 'succeeded'` count as collected | Failed attempts add no revenue |
| Refunds | Refunds are classified by status. Approved and pending amounts stay separate | A refund request is not treated as a completed refund |
| Delivery duration | Measured from `picked_up_at` to `delivered_at` | The metric covers the delivery leg, not preparation time |
| Timestamps | Order timestamps are the source of truth | Orders are not forced to match courier shift records |
| Courier base pay | Shift-level base pay is excluded from order profitability | Order contribution is stated before courier base pay |
| Courier shifts | Shift and incentive records are kept separately | Shift costs are not allocated to orders without reliable evidence |
| GPS pings | Repeats are removed by ping ID, keeping the earliest receipt | Duplicate pings do not inflate activity |

Order contribution is a partial measure. It is not accounting profit.

## Orchestration

The main DAG, `dags/cdebite_airbyte_ingestion.py`, runs three stages in order:

1. Trigger the Airbyte syncs.
2. Run the Databricks Bronze notebook.
3. Run dbt transformations and tests.

The test DAG, `dags/cdebite_airbyte_ingestion_test.py`, runs against existing Landing data when no Airbyte connection is active. Airflow runs locally with Docker Compose. Connections and credentials stay outside the repository.

## Data quality

The dbt project defines 31 tests. In the reported run, 30 passed, 1 raised a warning and none failed. The warning relates to promotional discount validation.

The checks cover:

- Delivery duration, outcome mapping and timestamp order
- Estimated distance validity
- Order totals, order economics and gross platform revenue reconciliation
- Promotion campaign dates, discount rules and expected discounts
- Refund amounts

## Infrastructure and security

Terraform provisions the resource group, a storage account with hierarchical namespace, the Data Lake filesystem and directories, the Databricks Access Connector, the Unity Catalog storage credential and external location, and the required access permissions.

| Setting | Value |
|---|---|
| Resource group | `rg-cdebite` |
| Storage filesystem | `cdebite` |
| Region | France Central |
| Unity Catalog | `cdebite` |

Terraform state is stored remotely in Azure Storage and accessed through Azure CLI authentication with Microsoft Entra ID.

- Secrets, local environment files and Terraform state are excluded from version control.
- Databricks, Airflow and dbt credentials stay outside the repository.
- Azure storage access uses Microsoft Entra ID and managed identity where supported.

## Continuous integration

GitHub Actions runs four checks on pushes and pull requests to `main`:

1. Terraform formatting and configuration validation
2. Python validation
3. dbt project parsing
4. Airflow and Docker validation

The workflow does not deploy infrastructure or run the data pipeline.

## Repository structure

```text
CDE-BITE/
├── .github/workflows/ci.yml
├── docs/architecture.png
├── dags/
├── dbt/cdebite_dbt/
│   ├── macros/
│   ├── models/staging/
│   ├── models/marts/
│   └── tests/
├── terraform/
├── .gitignore
├── LICENSE
└── README.md
```

## Getting started

### Prerequisites

- Git, Python, Docker and Docker Compose
- Terraform and Azure CLI
- An Azure subscription and Databricks workspace
- Airbyte, Apache Airflow, dbt Core and the dbt-databricks adapter

### Clone the repository

```bash
git clone https://github.com/Oluwasegunbalogun/CDE-BITE.git
cd CDE-BITE
```

### Validate Terraform

```bash
cd terraform
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
cd ..
```

To change real infrastructure, sign in with Azure CLI and initialise with the remote backend enabled.

### Build the dbt models

Set up your dbt profile and environment variables first.

```bash
cd dbt/cdebite_dbt
dbt debug --target dev
dbt build --target dev
```

### Run Airflow

Configure the Airflow connections, environment variables and the mounted dbt project and profile paths. Start the containers, then enable the DAG.

## Limitations and next steps

- The full Airflow run has not yet passed end to end. DAG import checks pass, and the dbt execution step needs a fix.
- The promotional discount warning needs investigation.
- Bronze infers each JSON schema from one sample record. Fields absent from that record are dropped. Inferring from all rows would fix this.
- Bronze overwrites its tables on every run. Incremental loading is a next step.
- Airflow runs on a local machine.
- Power BI reporting is outside the current scope.

## Author

Oluwasegun Balogun
