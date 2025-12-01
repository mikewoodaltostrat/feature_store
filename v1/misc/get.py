import os
import sys
import logging
import io

# --- Suppress TensorFlow/XLA C++ logs ---
os.environ['CUDA_VISIBLE_DEVICES'] = '-1'
os.environ['TF_CPP_MIN_LOG_LEVEL'] = '3'
logging.getLogger('absl').setLevel(logging.FATAL)

# --- Redirect STDERR at the File Descriptor level ---
#original_stderr_fd = os.dup(sys.stderr.fileno())
#devnull = open(os.devnull, 'w')

# Redirect STDERR's file descriptor to /dev/null
#os.dup2(devnull.fileno(), sys.stderr.fileno())


# Import libraries known to depend on TensorFlow
print("Importing aiplatform...")
from google.cloud import aiplatform
print("Importing vertexai.resources.preview.feature_store...")
from vertexai.resources.preview import feature_store
print("Imports done.")
from google.cloud import aiplatform, bigquery
from typing import Dict, Optional
from vertexai.resources.preview import feature_store
from typing import List
from google.api_core import exceptions
from google.cloud.aiplatform_v1.types import feature as gca_feature_types


def get_bq_schema(project_id: str, bq_uri: str) -> Optional[Dict[str, str]]:
    """Fetches the schema from BigQuery table and returns a name:type map."""
    if not bq_uri.startswith("bq://"):
        print(f"  Invalid BigQuery URI: {bq_uri}")
        return None

    uri_parts = bq_uri[5:].split('.')
    if len(uri_parts) != 3:
        print(f"Could not parse BigQuery URI: {bq_uri}")
        return None

    bq_project, dataset_id, table_id = uri_parts
    print(f"Fetching schema for BQ table: {bq_project}.{dataset_id}.{table_id}")

    try:
        # If the BQ project is different from the current context project
        bq_client = bigquery.Client(project=bq_project)
        table_ref = f"{bq_project}.{dataset_id}.{table_id}"
        table = bq_client.get_table(table_ref)

        schema_map = {field.name: field.field_type for field in table.schema}
        return schema_map
    except exceptions.NotFound:
        print(f"  BigQuery table not found: {table_ref}")
        return None
    except Exception as e:
        print(f"  Error fetching BigQuery schema for {table_ref}: {e}")
        return None

def list_all_feature_groups(
    project_id: str,
    location: str,
) -> List[feature_store.FeatureGroup]:
    """
    Lists all Feature Groups in a given project and location.

    Args:
        project_id: Your Google Cloud project ID.
        location: The region where your Feature Groups are located (e.g., 'us-central1').

    Returns:
        A list of feature_store.FeatureGroup objects.
    """

    aiplatform.init(project=project_id, location=location)

    try:
        feature_groups = feature_store.FeatureGroup.list()

        if not feature_groups:
            print("No feature_groups found.")
            return []

        return feature_groups

    except Exception as e:
        print(f"An unexpected error occurred: {e}")
        return []

# PLEASE REPLACE THESE PLACEHOLDER VALUES
PROJECT_ID = "ck-vfs-testing"
LOCATION = "us-central1"

# Example call:
results = list_all_feature_groups(
    project_id=PROJECT_ID,
    location=LOCATION
)

if results:
    for fg in results:
            print(f"Name:{fg.name}, resource={fg.resource_name}")
            print(f"\tsource: {fg.source.uri}, entity_id: {list(fg.source.entity_id_columns)}")
            schema = get_bq_schema(project_id=PROJECT_ID, bq_uri=fg.source.uri)
            for x in fg.list_features():
                type_name = schema[x.gca_resource.version_column_name]
                #type_name = gca_feature_types.Feature.ValueType(x.gca_resource.value_type).name
                print(f"\t\tname: {x.name}, type: {type_name}, col_name: {x.gca_resource.version_column_name}")
                #print(f"\t\tcolumn_name: {x.gca_resource.version_column_name}")
else:
    print(f"No Feature Groups found in {PROJECT_ID}")

