# GEMINI.md - Project Summary & Technical Deep Dive

This document provides a comprehensive overview of the "Vertex Feature Store Generator for Online Serving" project. It details the architecture, technology stack, and implementation approach used to create a custom, highly available online feature store using Google Cloud components.

## 1. Project Overview

**Name:** Vertex Feature Store Generator for Online Serving

**Goal:** To build a robust and scalable online feature serving solution that replicates data from BigQuery feature groups to regional Bigtable instances. This project was initiated to create a more resilient alternative to the default zonal Bigtable instances provided by Vertex AI's Continuous Sync, addressing the need for higher availability in production environments.

**Core Objectives:**
*   **High Availability:** Deploy a multi-zone regional Bigtable instance to serve features, ensuring resilience against zonal failures.
*   **Vertex AI Compatibility:** Maintain schema and data format compatibility with the existing Vertex AI Feature Store online serving pattern.
*   **Real-time Sync:** Implement a low-latency data synchronization mechanism from BigQuery to Bigtable using a streaming architecture.
*   **Infrastructure as Code:** Define and manage all cloud resources using Terraform for consistency and reproducibility.
*   **Automated Deployment:** Utilize Cloud Build to automate the build and deployment of Dataflow Flex Templates.

## 2. Architecture

The architecture is designed as a streaming pipeline that captures changes in BigQuery tables and propagates them to a Bigtable instance for low-latency online serving.

The data flow is as follows:
1.  **Data Source:** Feature data is stored in BigQuery tables (e.g., `item`, `member`).
2.  **Change Data Capture (CDC):** BigQuery continuous queries are used to detect new records appended to the source tables.
3.  **Messaging Queue:** The captured changes are published as JSON messages to dedicated Pub/Sub topics.
4.  **Stream Processing:** A streaming Dataflow pipeline, deployed as a Flex Template, subscribes to the Pub/Sub topics.
5.  **Data Transformation & Sink:** The Dataflow pipeline processes the incoming messages, serializes the feature values, and writes them to the appropriate Bigtable tables. The Bigtable schema is designed for efficient feature lookup, with `entity_id` as the row key and each feature as a separate column.
6.  **Online Serving:** The regional Bigtable instance serves the feature data to online applications with low latency.

## 3. Technology Stack

*   **Languages:** Python 3.11
*   **Frameworks:** Apache Beam (for Dataflow)
*   **Database/Storage:**
    *   **Source:** BigQuery
    *   **Sink:** Bigtable
    *   **Staging/Temp:** Google Cloud Storage (GCS)
*   **Infrastructure:** Terraform, Docker, Cloud Build
*   **Messaging:** Pub/Sub
*   **Testing:** Pytest (planned)

## 4. Implementation Details

### Infrastructure as Code (Terraform)

The `terraform/` directory contains all the Terraform configurations to provision the necessary Google Cloud resources:
*   **Networking:** A custom VPC and subnetwork for the Dataflow jobs.
*   **Bigtable:** A regional Bigtable instance with multiple clusters for high availability, along with the feature tables (`item_features`, `member_features`).
*   **Pub/Sub:** Topics and subscriptions for the CDC pipeline.
*   **IAM:** Service accounts and IAM policies to grant the necessary permissions for Dataflow and BigQuery continuous queries.
*   **Artifact Registry:** A Docker repository to store the Dataflow Flex Template container images.
*   **Google Cloud Storage:** A GCS bucket for Dataflow templates and temporary files.
*   **Dataflow:** The Dataflow Flex Template jobs are defined and managed by Terraform.

### Data Ingestion (BigQuery Continuous Queries)

The SQL files (`item_continuous_query.sql`, `member_continuous_query.sql`) define the BigQuery continuous queries. These queries use the `APPENDS` function to capture new rows in the source tables and `EXPORT DATA` to send them to a Pub/Sub topic as JSON payloads.

### Data Processing (Dataflow)

The `dataflow/` directory contains the source code for the streaming pipeline:
*   **`main.py`:** The Apache Beam pipeline logic. It reads from a Pub/Sub subscription, parses the JSON message, and writes the data to Bigtable. The pipeline is designed to be generic and can handle different feature schemas. It uses command-line arguments to determine which pipeline to run (`item` or `member`).
*   **`Dockerfile`:** Used to containerize the Dataflow pipeline code.
*   **`flex_template_metadata.json`:** Metadata file for the Dataflow Flex Template.
*   **Serialization:** The `ProcessFeatureData` DoFn in `main.py` handles the serialization of feature values into a format suitable for Bigtable, using `struct.pack` for numerical and boolean types to ensure data is stored efficiently and compatibly with Vertex AI's expectations.

### CI/CD (Cloud Build)

The `cloudbuild.yaml` file defines the continuous integration and deployment pipeline:
1.  **Build Image:** Builds the Docker image for the Dataflow Flex Template.
2.  **Push Image:** Pushes the image to the Artifact Registry.
3.  **Build Flex Template:** Creates the Dataflow Flex Template specification file and stores it in GCS. This template can then be used by Terraform to launch the Dataflow jobs.

## 5. Directory Structure

*   `dataflow/`: Contains the Python code and Docker configuration for the Dataflow pipeline.
*   `terraform/`: Contains the Terraform code for infrastructure provisioning.
*   `*.sql`: SQL files for BigQuery continuous queries.
*   `*.json`: Schema definitions for the feature groups.
*   `cloudbuild.yaml`: The Cloud Build pipeline definition.
*   `GEMINI.md`: This file.
