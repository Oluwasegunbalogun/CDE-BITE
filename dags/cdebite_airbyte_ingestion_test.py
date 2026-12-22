from datetime import datetime, timedelta
import os
import subprocess
import time

import requests

from airflow.decorators import dag, task
from airflow.hooks.base import BaseHook


# --------------------------------------------------
# CONFIGURATION
# --------------------------------------------------

WORKSPACE_ID = "1d4d79bd-2d50-4b83-97fa-907710eaeb0f"

DATABRICKS_JOB_ID = 1072760550084797

AIRBYTE_POLL_INTERVAL = 15
DATABRICKS_POLL_INTERVAL = 30
MAX_WAIT_SECONDS = 7200

AIRBYTE_TERMINAL_STATUSES = {
    "succeeded",
    "failed",
    "cancelled",
    "incomplete",
}

DATABRICKS_TERMINAL_STATES = {
    "TERMINATED",
    "SKIPPED",
    "INTERNAL_ERROR",
}

DBT_PROJECT_DIR = "/opt/airflow/dbt/cdebite_dbt"
DBT_PROFILES_DIR = "/opt/airflow/config/dbt"


# --------------------------------------------------
# AIRBYTE CONNECTION
# --------------------------------------------------

def get_airbyte_session():

    conn = BaseHook.get_connection("airbyte_local")

    host = conn.host.rstrip("/")

    if not host.startswith(("http://", "https://")):
        schema = conn.schema or "http"
        host = f"{schema}://{host}"

    if conn.port:
        host = f"{host}:{conn.port}"

    session = requests.Session()
    session.auth = (conn.login, conn.password)
    session.headers.update({
        "Content-Type": "application/json"
    })

    return session, host


# --------------------------------------------------
# DATABRICKS CONNECTION
# --------------------------------------------------

def get_databricks_session():

    conn = BaseHook.get_connection("databricks_cdebite")

    host = conn.host.rstrip("/")

    if not host.startswith(("http://", "https://")):
        host = f"https://{host}"

    session = requests.Session()
    session.headers.update({
        "Authorization": f"Bearer {conn.password}",
        "Content-Type": "application/json",
    })

    return session, host


# --------------------------------------------------
# TASK 1: RUN AIRBYTE
# --------------------------------------------------

@dag(
    dag_id="cdebite_airbyte_ingestion_test",
    description="Airbyte ingestion, Databricks Bronze and dbt build",
    start_date=datetime(2026, 12, 21),
    schedule=None,
    catchup=False,
    default_args={
        "owner": "airflow",
        "retries": 1,
        "retry_delay": timedelta(minutes=2),
    },
    tags=["cdebite", "airbyte", "databricks", "dbt"],
)
def cdebite_airbyte_ingestion_test():

    @task
    def run_airbyte():

        session, base_url = get_airbyte_session()

        # Find connections in the CDE-BITE workspace.
        response = session.post(
            f"{base_url}/api/v1/connections/list",
            json={
                "workspaceId": WORKSPACE_ID
            },
            timeout=30,
        )

        response.raise_for_status()

        connections = response.json().get("connections", [])

        active_connections = [
            connection
            for connection in connections
            if connection.get("status") == "active"
        ]

        # No active connections is an accepted condition.
        # Existing Landing data will feed the Bronze task.
        if not active_connections:
            print(
                "No active Airbyte connections. "
                "Continuing with existing Landing data."
            )
            return []

        completed_jobs = []

        for connection in active_connections:

            connection_id = connection["connectionId"]

            connection_name = connection.get(
                "name",
                connection_id,
            )

            print(f"Starting Airbyte sync: {connection_name}")

            sync_response = session.post(
                f"{base_url}/api/v1/connections/sync",
                json={
                    "connectionId": connection_id
                },
                timeout=30,
            )

            sync_response.raise_for_status()

            job_id = sync_response.json()["job"]["id"]

            start_time = time.time()

            while True:

                if time.time() - start_time > MAX_WAIT_SECONDS:
                    raise TimeoutError(
                        f"Airbyte job timed out: {connection_name}"
                    )

                job_response = session.post(
                    f"{base_url}/api/v1/jobs/get",
                    json={
                        "id": job_id
                    },
                    timeout=30,
                )

                job_response.raise_for_status()

                job = job_response.json()["job"]

                status = job.get("status", "").lower()

                print(
                    f"Airbyte connection: {connection_name}, "
                    f"job: {job_id}, status: {status}"
                )

                if status in AIRBYTE_TERMINAL_STATUSES:
                    break

                time.sleep(AIRBYTE_POLL_INTERVAL)

            if status != "succeeded":
                raise RuntimeError(
                    f"Airbyte sync failed for {connection_name}. "
                    f"Final status: {status}"
                )

            completed_jobs.append({
                "connection_id": connection_id,
                "connection_name": connection_name,
                "job_id": job_id,
                "status": status,
            })

        print(
            f"Airbyte completed successfully for "
            f"{len(completed_jobs)} connections."
        )

        return completed_jobs

    # --------------------------------------------------
    # TASK 2: RUN DATABRICKS BRONZE
    # --------------------------------------------------

    @task
    def run_bronze_notebook(airbyte_results):

        # Reject failed Airbyte syncs.
        # An empty list is valid when no connections are active.
        if any(
            job["status"] != "succeeded"
            for job in airbyte_results
        ):
            raise ValueError(
                "Airbyte ingestion did not complete successfully."
            )

        session, host = get_databricks_session()

        print(
            "Starting Databricks Bronze job. "
            f"Airbyte jobs completed: {len(airbyte_results)}"
        )

        response = session.post(
            f"{host}/api/2.1/jobs/run-now",
            json={
                "job_id": DATABRICKS_JOB_ID
            },
            timeout=30,
        )

        response.raise_for_status()

        run_id = response.json()["run_id"]

        start_time = time.time()

        while True:

            if time.time() - start_time > MAX_WAIT_SECONDS:
                raise TimeoutError(
                    "Databricks Bronze job timed out."
                )

            run_response = session.get(
                f"{host}/api/2.1/jobs/runs/get",
                params={
                    "run_id": run_id
                },
                timeout=30,
            )

            run_response.raise_for_status()

            run_data = run_response.json()

            state = run_data.get("state", {})

            life_cycle_state = state.get(
                "life_cycle_state",
                "",
            )

            result_state = state.get(
                "result_state",
                "",
            )

            print(
                f"Databricks run: {run_id}, "
                f"lifecycle: {life_cycle_state}, "
                f"result: {result_state}"
            )

            if life_cycle_state in DATABRICKS_TERMINAL_STATES:
                break

            time.sleep(DATABRICKS_POLL_INTERVAL)

        if (
            life_cycle_state != "TERMINATED"
            or result_state != "SUCCESS"
        ):
            raise RuntimeError(
                "Databricks Bronze job failed. "
                f"Lifecycle: {life_cycle_state}, "
                f"Result: {result_state}"
            )

        print("Databricks Bronze job completed successfully.")

        return {
            "run_id": run_id,
            "life_cycle_state": life_cycle_state,
            "result_state": result_state,
        }

    # --------------------------------------------------
    # TASK 3: RUN DBT
    # --------------------------------------------------

    @task
    def run_dbt_build(bronze_result):

        if bronze_result["result_state"] != "SUCCESS":
            raise RuntimeError(
                "Bronze did not complete successfully. "
                "Skipping dbt."
            )

        conn = BaseHook.get_connection("databricks_cdebite")

        environment = os.environ.copy()
        environment["DATABRICKS_TOKEN"] = conn.password

        print("Running dbt debug...")

        subprocess.run(
            [
                "dbt",
                "debug",
                "--project-dir",
                DBT_PROJECT_DIR,
                "--profiles-dir",
                DBT_PROFILES_DIR,
                "--target",
                "dev",
            ],
            env=environment,
            check=True,
        )

        print("Running dbt build...")

        subprocess.run(
            [
                "dbt",
                "build",
                "--project-dir",
                DBT_PROJECT_DIR,
                "--profiles-dir",
                DBT_PROFILES_DIR,
                "--target",
                "dev",
            ],
            env=environment,
            check=True,
        )

        print("dbt build completed successfully.")

    # --------------------------------------------------
    # TASK DEPENDENCIES
    # --------------------------------------------------

    airbyte_results = run_airbyte()

    bronze_result = run_bronze_notebook(
        airbyte_results
    )

    run_dbt_build(bronze_result)


cdebite_airbyte_ingestion_test()