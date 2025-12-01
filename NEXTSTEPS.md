# Proposed Next Steps for a Repeatable Feature Store Sync

This document outlines the next steps to evolve the current feature store synchronization solution into a more repeatable, scalable, and production-ready system.

## 1. Externalize and Automate Schema Management

*   **Problem:** Schemas are currently hardcoded in the `dataflow/main.py` file. This requires code changes for any new feature group or schema modification.
*   **Proposal:**
    1.  **Externalize Schemas:** Move the schema definitions from the Dataflow code to JSON files stored in a dedicated Google Cloud Storage (GCS) bucket.
    2.  **Dynamic Loading:** Modify the Dataflow pipeline to fetch the appropriate schema file from GCS at runtime based on a pipeline parameter.
    3.  **Schema Generation:** Create a script that connects to BigQuery, inspects the schema of a given table, and automatically generates the corresponding JSON schema file in the correct format.

## 2. Generalize the Dataflow Pipeline

*   **Problem:** The Dataflow pipeline has specific logic tied to the `item` and `member` feature groups.
*   **Proposal:**
    *   Refactor the `main.py` script to be completely generic. The pipeline should not contain any hardcoded references to specific feature groups.
    *   All configuration, including the input subscription, Bigtable details, and schema location, should be passed as pipeline parameters.

## 3. Create a Reusable Terraform Module

*   **Problem:** The current Terraform code is monolithic and configured for two specific feature groups.
*   **Proposal:**
    *   Create a reusable Terraform module that encapsulates all the resources required for a single feature group pipeline (e.g., Pub/Sub topic/subscription, Bigtable table, Dataflow job, and associated IAM bindings).
    *   The root Terraform configuration would then instantiate this module for each feature group, passing in variables like `feature_group_name`, `bigquery_table_id`, etc. This will make onboarding new feature groups a matter of a few lines of code.

## 4. Automate Continuous Query Creation

*   **Problem:** The BigQuery continuous queries are currently in static `.sql` files and need to be manually applied.
*   **Proposal:**
    *   Develop a Python or shell script that programmatically generates the `EXPORT DATA` SQL statement.
    *   This script would take parameters such as `project_id`, `dataset_id`, `table_id`, and `pubsub_topic` to construct the correct query.
    *   The script could then use the `bq` command-line tool or a BigQuery client library to create or update the continuous query in BigQuery.

## 5. Implement Comprehensive Testing

*   **Problem:** The project currently lacks an automated testing suite.
*   **Proposal:**
    1.  **Unit Tests:** Add `pytest` unit tests for the Dataflow `ProcessFeatureData` DoFn to verify the data serialization and transformation logic for various data types and edge cases.
    2.  **Integration Tests:** Build an integration test pipeline (e.g., using a separate Cloud Build trigger) that:
        *   Deploys the infrastructure for a test feature group.
        *   Inserts test data into a BigQuery table.
        *   Waits and verifies that the data is correctly written to the corresponding Bigtable table.
        *   Tears down the test infrastructure.

## 6. Enhance Monitoring and Alerting

*   **Problem:** While the pipeline runs, there is no dedicated monitoring or alerting for potential issues.
*   **Proposal:**
    1.  **Cloud Monitoring Dashboards:** Create a custom dashboard in Cloud Monitoring to visualize key pipeline metrics, such as:
        *   `feature_freshness` distribution (end-to-end latency).
        *   `synced_features_count` and `failed_feature_sync_count` rates.
        *   Dataflow system metrics (CPU, memory).
        *   Pub/Sub subscription backlog (`num_undelivered_messages`).
    2.  **Alerting Policies:** Configure alerting policies to send notifications (e.g., to email or Slack) if:
        *   The feature freshness latency exceeds a defined threshold.
        *   The number of failed syncs increases significantly.
        *   The Pub/Sub subscription backlog grows unexpectedly.
