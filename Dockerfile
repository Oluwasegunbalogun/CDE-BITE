FROM apache/airflow:3.3.2

RUN pip install --no-cache-dir \
    apache-airflow-providers-postgres \
    psycopg2-binary \
    python-dotenv \
    gspread \
    google-auth \
    dbt-core==1.12.7 \
    dbt-databricks==1.13.1
