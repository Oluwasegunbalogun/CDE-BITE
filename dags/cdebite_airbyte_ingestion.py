from datetime import datetime, timedelta
import os
import subprocess
import time

import requests
from airflow.sdk import dag, task, BaseHook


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


# --------------------------------------------------
# CONNECTION HELPERS
# --------------------------------------------------

def get_airbyte_session():
    connection = BaseHook.get_connection("airbyte_local")

    scheme = connection.schema or "http"
    host = connection.host.rstrip("/")

    if not host.startswith(("http://", "https://")):
        host = f"{scheme}://{host}"

    base_url = host

    if connection.port:
        base_url = f"{base_url}:{connection.port}"

    session = requests.Session()
    session.auth = (connection.login, connection.password)
    session.headers.update({
        "Content-Type": "application/json"
    })

    return session, base_url


def get_databricks_session():
    connection = BaseHook.get_connection("databricks_cdebite")

    host = connection.host.rstrip("/")

    if not host.startswith(("http://", "https://")):
        host = f"https://{host}"

    session = requests.Session()
    session.headers.update({
        "Authorization": f"Bearer {connection.password}",
        "Content-Type": "application/json",
    })

    return session, host


# --------------------------------------------------
# DAG DEFINITION
# --------------------------------------------------

@dag(
    dag_id="cdebite_airbyte_ingestion",
    start_date=datetime(2026, 12, 20),
    schedule=None,
    catchup=False,
    tags=["cdebite", "airbyte", "databricks", "dbt"],
)
def cdebite_airbyte_ingestion():

    # --------------------------------------------------
    # TASK 1: AIRBYTE INGESTION
    # --------------------------------------------------

    @task(execution_timeout=timedelta(hours=3))
    def run_airbyte():

        session, base_url = get_airbyte_session()

        # Discover active connections

        response = session.post(
            f"{base_url}/api/v1/connections/list",
            json={"workspaceId": WORKSPACE_ID},
            timeout=30,
        )
        response.raise_for_status()

        connections = response.json().get("connections", [])

        active_connections = [
            {
                "name": connection["name"],
                "connectionId": connection["connectionId"],
            }
            for connection in connections
            if connection.get("status", "").lower() == "active"
        ]

        if not active_connections:
            raise ValueError(
                "No active Airbyte connections found."
            )

        print(
            f"Found {len(active_connections)} active connections."
        )

        # Trigger all active connections

        jobs = []

        for connection in active_connections:

            response = session.post(
                f"{base_url}/api/v1/connections/sync",
                json={
                    "connectionId": connection["connectionId"]
                },
                timeout=30,
            )
            response.raise_for_status()

            job = response.json()["job"]

            jobs.append({
                "name": connection["name"],
                "connectionId": connection["connectionId"],
                "jobId": job["id"],
            })

            print(
                f"Triggered {connection['name']}. "
                f"Job ID: {job['id']}"
            )

        # Monitor all Airbyte jobs

        pending_jobs = {
            job["jobId"]: job
            for job in jobs
        }

        completed_jobs = []
        start_time = time.monotonic()

        while pending_jobs:

            if time.monotonic() - start_time > MAX_WAIT_SECONDS:
                raise TimeoutError(
                    "Airbyte sync monitoring exceeded the time limit."
                )

            for job_id, job_info in list(pending_jobs.items()):

                response = session.post(
                    f"{base_url}/api/v1/jobs/get",
                    json={"id": job_id},
                    timeout=30,
                )
                response.raise_for_status()

                job_status = (
                    response.json()
                    .get("job", {})
                    .get("status", "")
                    .lower()
                )

                print(
                    f"{job_info['name']}: {job_status}"
                )

                if job_status in AIRBYTE_TERMINAL_STATUSES:

                    completed_jobs.append({
                        **job_info,
                        "status": job_status,
                    })

                    del pending_jobs[job_id]

            if pending_jobs:
                time.sleep(AIRBYTE_POLL_INTERVAL)

        # Validate final results

        failed_jobs = [
            job for job in completed_jobs
            if job["status"] != "succeeded"
        ]

        if failed_jobs:
            raise RuntimeError(
                f"Airbyte sync failures: {failed_jobs}"
            )

        print(
            f"All {len(completed_jobs)} Airbyte syncs succeeded."
        )

        return completed_jobs

    # --------------------------------------------------
    # TASK 2: DATABRICKS BRONZE PROCESSING
    # --------------------------------------------------

    @task(execution_timeout=timedelta(hours=3))
    def run_bronze_notebook(airbyte_results):

        if not airbyte_results:
            raise ValueError(
                "No Airbyte results received."
            )

        if any(
            job["status"] != "succeeded"
            for job in airbyte_results
        ):
            raise ValueError(
                "Airbyte ingestion did not complete successfully."
            )

        session, host = get_databricks_session()

        # Trigger Databricks job

        response = session.post(
            f"{host}/api/2.1/jobs/run-now",
            json={"job_id": DATABRICKS_JOB_ID},
            timeout=30,
        )
        response.raise_for_status()

        run_id = response.json()["run_id"]

        print(
            f"Databricks run started. Run ID: {run_id}"
        )

        # Monitor Databricks job

        start_time = time.monotonic()

        while True:

            if time.monotonic() - start_time > MAX_WAIT_SECONDS:
                raise TimeoutError(
                    "Databricks Bronze job exceeded the time limit."
                )

            response = session.get(
                f"{host}/api/2.1/jobs/runs/get",
                params={"run_id": run_id},
                timeout=30,
            )
            response.raise_for_status()

            run_data = response.json()
            state = run_data.get("state", {})

            lifecycle_state = state.get("life_cycle_state")
            result_state = state.get("result_state")

            print(
                f"Databricks lifecycle: {lifecycle_state}, "
                f"result: {result_state}"
            )

            if lifecycle_state in DATABRICKS_TERMINAL_STATES:

                if (
                    lifecycle_state != "TERMINATED"
                    or result_state != "SUCCESS"
                ):
                    raise RuntimeError(
                        f"Bronze job failed. State: {state}"
                    )

                print(
                    "Bronze processing completed successfully."
                )

                return {
                    "run_id": run_id,
                    "lifecycle_state": lifecycle_state,
                    "result_state": result_state,
                }

            time.sleep(DATABRICKS_POLL_INTERVAL)

    # --------------------------------------------------
    # TASK 3: DBT SILVER AND GOLD
    # --------------------------------------------------

    @task(execution_timeout=timedelta(hours=3))
    def run_dbt_build(bronze_result):

        if bronze_result["result_state"] != "SUCCESS":
            raise ValueError(
                "Bronze processing did not succeed."
            )

        connection = BaseHook.get_connection(
            "databricks_cdebite"
        )

        env = os.environ.copy()
        env["DATABRICKS_TOKEN"] = connection.password

        project_dir = "/opt/airflow/dbt/cdebite_dbt"
        profiles_dir = "/opt/airflow/config/dbt"

        commands = [
            [
                "dbt",
                "debug",
                "--project-dir", project_dir,
                "--profiles-dir", profiles_dir,
                "--target", "dev",
            ],
            [
                "dbt",
                "build",
                "--project-dir", project_dir,
                "--profiles-dir", profiles_dir,
                "--target", "dev",
            ],
        ]

        for command in commands:

            subprocess.run(
                command,
                cwd=project_dir,
                env=env,
                check=True,
            )

        print(
            "dbt models and tests completed successfully."
        )

    # --------------------------------------------------
    # TASK DEPENDENCIES
    # --------------------------------------------------

    airbyte_results = run_airbyte()

    bronze_result = run_bronze_notebook(
        airbyte_results
    )

    run_dbt_build(bronze_result)


cdebite_airbyte_ingestion()