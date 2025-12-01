resource "google_project_service" "project_services" {
  for_each = toset([
    "compute.googleapis.com",
    "pubsub.googleapis.com",
    "bigtable.googleapis.com",
    "bigtableadmin.googleapis.com",
    "dataflow.googleapis.com",
    "cloudbuild.googleapis.com",
    "artifactregistry.googleapis.com",
    "storage.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "bigquery.googleapis.com",
    "bigquerydatatransfer.googleapis.com"
  ])

  project = var.project_id
  service = each.value

  disable_dependent_services = true
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

resource "google_pubsub_topic" "item_cdc_topic" {
  project = var.project_id
  name    = "feature-group-item-cdc"
}

resource "google_pubsub_topic" "member_cdc_topic" {
  project = var.project_id
  name    = "feature-group-member-cdc"
}

resource "google_pubsub_subscription" "item_features_subscription" {
  project = var.project_id
  name    = "item-features-sync-sub"
  topic   = google_pubsub_topic.item_cdc_topic.name
}

resource "google_pubsub_subscription" "member_features_subscription" {
  project = var.project_id
  name    = "member-features-sync-sub"
  topic   = google_pubsub_topic.member_cdc_topic.name
}







resource "google_bigtable_instance" "vfs_feature_store_instance" {
  name        = "vfs-feature-store"
  project     = var.project_id
  cluster {
    cluster_id   = "vfs-feature-store-cluster-a"
    zone         = "us-central1-a"
    num_nodes    = 1
    storage_type = "SSD"
  }
  cluster {
    cluster_id   = "vfs-feature-store-cluster-b"
    zone         = "us-central1-b"
    num_nodes    = 1
    storage_type = "SSD"
  }
  cluster {
    cluster_id   = "vfs-feature-store-cluster-c"
    zone         = "us-central1-c"
    num_nodes    = 1
    storage_type = "SSD"
  }
  labels = {
    env = "development"
  }
}

resource "google_bigtable_table" "item_features_table" {
  name          = "item_features"
  instance_name = google_bigtable_instance.vfs_feature_store_instance.name
  project       = var.project_id
  column_family {
    family = "features"
  }
}

resource "google_bigtable_table" "member_features_table" {
  name          = "member_features"
  instance_name = google_bigtable_instance.vfs_feature_store_instance.name
  project       = var.project_id
  column_family {
    family = "features"
  }
}


resource "google_artifact_registry_repository" "dataflow_images_repo" {
  location      = var.region
  repository_id = var.artifact_registry_repo_name
  description   = "Docker repository for Dataflow Flex Template images"
  format        = "DOCKER"
}

# resource "google_cloudbuild_trigger" "dataflow_flex_template_build" {
#   project  = var.project_id
#   location = var.region
#   name     = "${var.dataflow_job_name_prefix}-template-build"
#   description = "Cloud Build trigger to build Dataflow Flex Template image"
# 
#   trigger_template {
#     branch_name = "main" # Assuming the main branch for simplicity
#     repo_name   = "feature-store" # This assumes the repo name is feature-store
#                           # User will need to ensure this is correct or update.
#   }
# 
#   filename = "cloudbuild.yaml" # We will create this file next
# }


resource "google_storage_bucket" "dataflow_bucket" {
  project                     = var.project_id
  name                        = var.gcs_bucket_name
  location                    = "US" # Buckets are multi-regional or regional, not zonal
  uniform_bucket_level_access = true
  force_destroy               = false
}

resource "google_compute_network" "dataflow_network" {
  project                 = var.project_id
  name                    = "dataflow-network"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "dataflow_subnetwork" {
  project       = var.project_id
  name          = "dataflow-subnetwork"
  ip_cidr_range = "10.0.0.0/24"
  region        = var.region
  network       = google_compute_network.dataflow_network.id
  private_ip_google_access = true
}

resource "google_service_account" "dataflow_service_account" {
  account_id   = var.dataflow_service_account_name
  display_name = "Service Account for Dataflow VFS Pipelines"
  project      = var.project_id
}

# Grant necessary roles to the Dataflow Service Account
resource "google_project_iam_member" "dataflow_admin_role" {
  project = var.project_id
  role    = "roles/dataflow.admin"
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}

resource "google_project_iam_member" "dataflow_worker_role" {
  project = var.project_id
  role    = "roles/dataflow.worker"
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}

resource "google_project_iam_member" "bigtable_user_role" {
  project = var.project_id
  role    = "roles/bigtable.user"
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}

resource "google_project_iam_member" "pubsub_subscriber_role" {
  project = var.project_id
  role    = "roles/pubsub.subscriber" # Dataflow needs to subscribe to topics
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}

resource "google_project_iam_member" "pubsub_viewer_role" {
  project = var.project_id
  role    = "roles/pubsub.viewer" # For metadata and topic discovery
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}

resource "google_project_iam_member" "storage_object_admin_role" {
  project = var.project_id
  role    = "roles/storage.objectAdmin" # For reading/writing to GCS bucket for staging/templates
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}

resource "google_project_iam_member" "artifact_registry_reader_role" {
  project = var.project_id
  role    = "roles/artifactregistry.reader" # For pulling Flex Template images
  member  = "serviceAccount:${google_service_account.dataflow_service_account.email}"
}


resource "google_dataflow_flex_template_job" "item_features_dataflow_job" {
  provider = google-beta
  project = var.project_id
  name    = "${var.dataflow_job_name_prefix}-item-features-sync"
  container_spec_gcs_path = "gs://${var.gcs_bucket_name}/dataflow-templates/flex/vfs-feature-sync-template-v2.json"
  
  parameters = {
    input_subscription        = google_pubsub_subscription.item_features_subscription.id
    output_bigtable_instance  = google_bigtable_instance.vfs_feature_store_instance.name
    output_bigtable_table     = google_bigtable_table.item_features_table.name
    pipeline_type             = "item"
  }

  launcher_machine_type = "e2-standard-2" # A general purpose machine type
  temp_location         = "gs://${var.gcs_bucket_name}/dataflow-tmp"
  on_delete             = "drain" # or "cancel"
  # Set service account for the Dataflow job
  service_account_email = google_service_account.dataflow_service_account.email
  network                 = google_compute_network.dataflow_network.name
  subnetwork              = google_compute_subnetwork.dataflow_subnetwork.self_link
  additional_experiments  = ["use_runner_v2", "no_use_public_ips"]
  ip_configuration        = "WORKER_IP_PRIVATE"

  enable_streaming_engine = true
}

# Member Features Dataflow Job
resource "google_dataflow_flex_template_job" "member_features_dataflow_job" {
  provider = google-beta
  project = var.project_id
  name    = "${var.dataflow_job_name_prefix}-member-features-sync"
  container_spec_gcs_path = "gs://${var.gcs_bucket_name}/dataflow-templates/flex/vfs-feature-sync-template-v2.json"
  
  parameters = {
    input_subscription        = google_pubsub_subscription.member_features_subscription.id
    output_bigtable_instance  = google_bigtable_instance.vfs_feature_store_instance.name
    output_bigtable_table     = google_bigtable_table.member_features_table.name
    pipeline_type             = "member"
  }

  launcher_machine_type = "e2-standard-2" # A general purpose machine type
  temp_location         = "gs://${var.gcs_bucket_name}/dataflow-tmp"
  on_delete             = "drain" # or "cancel"
  # Set service account for the Dataflow job
  service_account_email = google_service_account.dataflow_service_account.email
  network                 = google_compute_network.dataflow_network.name
  subnetwork              = google_compute_subnetwork.dataflow_subnetwork.self_link
  additional_experiments  = ["use_runner_v2", "no_use_public_ips"]
  ip_configuration        = "WORKER_IP_PRIVATE"
  enable_streaming_engine = true
}

resource "google_service_account" "bq_continuous_query_sa" {
  account_id   = var.bq_continuous_query_sa_name
  display_name = "Service Account for BigQuery Continuous Queries"
  project      = var.project_id
}

resource "google_pubsub_topic_iam_member" "item_cdc_topic_publisher" {
  project = var.project_id
  topic   = google_pubsub_topic.item_cdc_topic.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_service_account.bq_continuous_query_sa.email}"
}

resource "google_pubsub_topic_iam_member" "member_cdc_topic_publisher" {
  project = var.project_id
  topic    = google_pubsub_topic.member_cdc_topic.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_service_account.bq_continuous_query_sa.email}"
}

resource "google_pubsub_topic_iam_member" "item_cdc_topic_viewer" {
  project = var.project_id
  topic   = google_pubsub_topic.item_cdc_topic.name
  role    = "roles/pubsub.viewer"
  member  = "serviceAccount:${google_service_account.bq_continuous_query_sa.email}"
}

resource "google_pubsub_topic_iam_member" "member_cdc_topic_viewer" {
  project = var.project_id
  topic   = google_pubsub_topic.member_cdc_topic.name
  role    = "roles/pubsub.viewer"
  member  = "serviceAccount:${google_service_account.bq_continuous_query_sa.email}"
}



resource "google_bigquery_table_iam_member" "item_table_viewer" {
  project    = var.project_id
  dataset_id = "feature_store"
  table_id   = "item"
  role       = "roles/bigquery.dataViewer"
  member     = "serviceAccount:${google_service_account.bq_continuous_query_sa.email}"
}

resource "google_bigquery_table_iam_member" "member_table_viewer" {
  project    = var.project_id
  dataset_id = "feature_store"
  table_id   = "member"
  role       = "roles/bigquery.dataViewer"
  member     = "serviceAccount:${google_service_account.bq_continuous_query_sa.email}"
}


