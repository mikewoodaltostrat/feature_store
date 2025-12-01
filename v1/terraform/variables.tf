variable "project_id" {
  description = "The Google Cloud project ID."
  type        = string
  default     = "ck-vfs-testing"
}

variable "region" {
  description = "The Google Cloud region to deploy resources."
  type        = string
  default     = "us-central1"
}

variable "artifact_registry_repo_name" {
  description = "The name of the Artifact Registry repository for Dataflow images."
  type        = string
  default     = "vfs-dataflow-images"
}

variable "dataflow_job_name_prefix" {
  description = "Prefix for Dataflow job names."
  type        = string
  default     = "vfs-feature-sync"
}

variable "gcs_bucket_name" {
  description = "The name of the GCS bucket for Dataflow templates and staging."
  type        = string
  default     = "ck-vfs-dataflow-templates" # Needs to be globally unique
}

variable "dataflow_service_account_name" {
  description = "The name of the service account for Dataflow jobs."
  type        = string
  default     = "dataflow-vfs-sa"
}

variable "bq_transfer_service_account_name" {
  description = "The name of the service account for BigQuery Data Transfer Service."
  type        = string
  default     = "bq-transfer-vfs-sa"
}

variable "bq_continuous_query_sa_name" {
  description = "The name of the service account for BigQuery Continuous Queries."
  type        = string
  default     = "bq-continuous-query-sa"
}
