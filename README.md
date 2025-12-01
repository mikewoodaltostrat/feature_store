## Deployment Instructions

This project sets up a feature serving pipeline from BigQuery to Bigtable using Dataflow and Pub/Sub, orchestrated with Terraform.

### Prerequisites

1.  **Google Cloud Project**: Ensure you have an active Google Cloud Project (`ck-vfs-testing` by default, configurable via `terraform/variables.tf`).
2.  **gcloud CLI**: Install and configure the `gcloud` command-line tool. Ensure you are authenticated and have the correct project selected.
3.  **Terraform CLI**: Install the Terraform CLI.

**Note**: The necessary Google Cloud APIs will be enabled automatically by Terraform.

### 1. BigQuery Source Tables

This solution assumes you have two BigQuery tables as source for feature data, named:
*   `ck-vfs-testing.feature_store.item`
*   `ck-vfs-testing.feature_store.member`

These tables should contain at least an `entity_id` and `feature_timestamp` column, along with other feature columns as defined in `item_schema.json` and `member_schema.json`.

### 2. Terraform Deployment

Navigate to the `terraform` directory:
```bash
cd terraform
```

Initialize Terraform:
```bash
terraform init
```

Review the plan:
```bash
terraform plan
```

Apply the Terraform configuration to deploy the infrastructure:
```bash
terraform apply
```
This will deploy:
*   **Pub/Sub Topics**: `feature-group-item-cdc` and `feature-group-member-cdc` for Change Data Capture (CDC).
*   **Bigtable Instance**: `vfs-feature-store` with a regional cluster.
*   **Bigtable Tables**: `item_features` and `member_features` with a `features` column family.
*   **Artifact Registry Repository**: `vfs-dataflow-images` for storing Dataflow Flex Template Docker images.
*   **Cloud Build Trigger**: The terraform code for the Cloud Build trigger is commented out. You can manually trigger a build using `gcloud builds submit`.
*   **GCS Bucket**: `ck-vfs-dataflow-templates` for Dataflow staging and templates.
*   **Service Accounts**:
    *   `dataflow-vfs-sa`: For Dataflow jobs with necessary permissions (Dataflow Worker, Bigtable User, Pub/Sub Subscriber/Viewer, Storage Object Admin, Artifact Registry Reader).
    *   `bq-transfer-vfs-sa`: For BigQuery Data Transfer Service with necessary permissions (BigQuery Data Viewer, Pub/Sub Publisher, BigQuery User).
*   **Dataflow Flex Template Jobs**: Two continuous jobs (`vfs-feature-sync-item-features-sync` and `vfs-feature-sync-member-features-sync`) that read from their respective Pub/Sub topics and write to Bigtable.
*   **BigQuery Data Transfer Configs**: Two scheduled queries that read from your BigQuery source tables (`item_features_source` and `member_features_source`) and publish data as JSON messages to the corresponding Pub/Sub topics.

### 3. Testing the Pipeline

After deploying the infrastructure, you can test the pipeline by manually publishing a message to the Pub/Sub topics.

1.  **Trigger the Cloud Build:**

    ```bash
    gcloud builds submit --config cloudbuild.yaml .
    ```

2.  **Publish a sample message to the `item` topic:**

    ```bash
    gcloud pubsub topics publish feature-group-item-cdc --message '{"entity_id": "test-item-1", "runner": true, "cyclist": false, "swimmer": false, "requires_garmin": true, "requires_heartrate": false, "requires_power_meter": false, "premium": true, "activity_type_mtb": false, "activity_type_gravel": true, "feature_timestamp": "2025-11-25T10:00:00Z"}'
    ```

3.  **Verify the data in the `item_features` Bigtable table:**

    You can use the `cbt` command-line tool to read the data from the table.

    ```bash
    cbt -project ck-vfs-testing -instance vfs-feature-store read item_features
    ```

    You should see an output similar to this:

    ```
    ----------------------------------------
    test-item-1
      features:activity_type_gravel      @ 2025/11/25-10:00:00.000000
        "true"
      features:activity_type_mtb       @ 2025/11/25-10:00:00.000000
        "false"
      ...
    ```

4.  **Publish a sample message to the `member` topic:**

    ```bash
    gcloud pubsub topics publish feature-group-member-cdc --message '{"entity_id": "test-member-1", "runner": true, "cyclist": true, "swimmer": false, "weight": 80.5, "height": 180.0, "premium": true, "feature_timestamp": "2025-11-25T10:00:00Z"}'
    ```

5.  **Verify the data in the `member_features` Bigtable table:**

    ```bash
    cbt -project ck-vfs-testing -instance vfs-feature-store read member_features
    ```

### 4. Monitoring

The Dataflow pipelines are configured to emit custom metrics:
*   `features/synced_features_count`: A counter for successfully synced features.
*   `feature_freshness/latency_ms`: A distribution metric that captures the latency (in milliseconds) between the `feature_timestamp` in the incoming data and the time the feature is processed by the Dataflow pipeline. This can be used to track freshness percentiles (e.g., p50, p90, p95, p99) in Cloud Monitoring.

### 4. Dataflow Pipeline Details

The Python code in `dataflow/main.py` defines a flexible pipeline that can process either `item` or `member` features. The `Dockerfile` specifies how to containerize this pipeline, and the `cloudbuild.yaml` orchestrates the build and deployment of the Flex Template.

### 5. Cleaning Up

To destroy the deployed infrastructure, navigate to the `terraform` directory and run:
```bash
terraform destroy
```

**Note**: You may need to manually delete the contents of the GCS bucket (`ck-vfs-dataflow-templates`) and stop any running Dataflow jobs before `terraform destroy` can fully succeed, as these resources might have dependencies or lifecycle rules that prevent automatic deletion.
