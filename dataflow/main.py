import datetime
import argparse
import logging
import json
import struct

import apache_beam as beam
from apache_beam.options.pipeline_options import PipelineOptions
from google.cloud import bigtable

# Hardcoded schemas
SCHEMAS = {
    "item": [
        {"name": "entity_id", "type": "STRING"},
        {"name": "feature_timestamp", "type": "TIMESTAMP"},
        {"name": "item_id", "type": "STRING"},
        {"name": "item_price", "type": "FLOAT"},
        {"name": "item_category", "type": "STRING"},
        {"name": "item_stock_status", "type": "BOOLEAN"}
    ],
    "member": [
        {"name": "entity_id", "type": "STRING"},
        {"name": "feature_timestamp", "type": "TIMESTAMP"},
        {"name": "member_id", "type": "STRING"},
        {"name": "member_age", "type": "INTEGER"},
        {"name": "member_gender", "type": "STRING"},
        {"name": "member_location", "type": "STRING"},
        {"name": "is_premium_member", "type": "BOOLEAN"}
    ]
}

def serialize_value(value, value_type):
    if value_type == "FLOAT":
        return struct.pack('d', value)
    elif value_type == "BOOLEAN":
        return struct.pack('?', value)
    else:
        return str(value).encode('utf-8')

class ProcessFeatureData(beam.DoFn):
    def __init__(self, project_id, instance_id, table_id, schema):
        self.project_id = project_id
        self.instance_id = instance_id
        self.table_id = table_id
        self.schema = schema
        self.bigtable_client = None
        self.bigtable_instance = None
        self.bigtable_table = None

    def setup(self):
        self.bigtable_client = bigtable.Client(project=self.project_id, admin=True)
        self.bigtable_instance = self.bigtable_client.instance(self.instance_id)
        self.bigtable_table = self.bigtable_instance.table(self.table_id)

    def process(self, element):
        try:
            data = json.loads(element.decode('utf-8'))
            entity_id = data.get("entity_id")
            feature_timestamp_str = data.get("feature_timestamp")

            if not entity_id:
                logging.error(f"Skipping row due to missing 'entity_id': {data}")
                return

            row_key = entity_id.encode('utf-8')
            row = self.bigtable_table.direct_row(row_key)

            # Store all features in the 'features' column family
            for field in self.schema:
                field_name = field["name"]
                if field_name not in ["entity_id", "feature_timestamp"]:
                    value = data.get(field_name)
                    if value is not None:
                        value_type = field.get("type")
                        # Convert all values to string for Bigtable storage in the 'features' column family
                        row.set_cell(
                            "features",
                            field_name.encode('utf-8'),
                            serialize_value(value, value_type)
                        )
            
            if feature_timestamp_str:
                # Assuming feature_timestamp is in ISO format e.g., "2023-10-27T10:00:00Z"
                try:
                    feature_dt = datetime.datetime.fromisoformat(feature_timestamp_str.replace('Z', '+00:00'))
                    current_dt = datetime.datetime.now(datetime.timezone.utc)
                    latency_ms = int((current_dt - feature_dt).total_seconds() * 1000)
                    beam.metrics.Metrics.distribution('feature_freshness', 'latency_ms').update(latency_ms)
                except ValueError as ve:
                    logging.warning(f"Could not parse feature_timestamp '{feature_timestamp_str}': {ve}")

                row.set_cell(
                    "features",
                    "feature_timestamp".encode('utf-8'),
                    str(feature_timestamp_str).encode('utf-8')
                )

            row.commit()
            beam.metrics.Metrics.counter('features', 'synced_features_count').inc()
            logging.info(f"Successfully synced entity_id: {entity_id}")

        except Exception as e:
            beam.metrics.Metrics.counter('errors', 'failed_feature_sync_count').inc()
            logging.error(f"Error processing element: {element}. Error: {e}")

def run_pipeline(pipeline_args, output_bigtable_instance, output_bigtable_table, schema, input_subscription=None):
    pipeline_options = PipelineOptions(pipeline_args)

    with beam.Pipeline(options=pipeline_options) as pipeline:
        
        if input_subscription:
            pubsub_source = beam.io.ReadFromPubSub(subscription=input_subscription).with_output_types(bytes)
        else:
            raise ValueError("The --input_subscription must be provided.")

        (
            pipeline
            | "Read from Pub/Sub" >> pubsub_source
            | "Process Feature Data" >> beam.ParDo(
                ProcessFeatureData(
                    pipeline_options.get_all_options()['project'],
                    output_bigtable_instance,
                    output_bigtable_table,
                    schema
                )
            )
        )

def main():
    parser = argparse.ArgumentParser(description="Dataflow pipeline to sync features to Bigtable.")
    
    input_group = parser.add_mutually_exclusive_group(required=True)
    input_group.add_argument(
        "--input_subscription",
        help="The Pub/Sub subscription to read features from (e.g., projects/PROJECT_ID/subscriptions/SUBSCRIPTION_ID)."
    )

    parser.add_argument(
        "--pipeline_type",
        help="Specify which pipeline to run: 'item' or 'member'.",
        required=True,
        choices=['item', 'member']
    )
    parser.add_argument(
        "--output_bigtable_instance",
        help="The Bigtable instance ID.",
        required=True,
    )
    parser.add_argument(
        "--output_bigtable_table",
        help="The Bigtable table ID.",
        required=True,
    )
    
    known_args, pipeline_args = parser.parse_known_args()

    selected_schema = SCHEMAS[known_args.pipeline_type]

    run_pipeline(
        pipeline_args,
        known_args.output_bigtable_instance,
        known_args.output_bigtable_table,
        selected_schema,
        input_subscription=known_args.input_subscription
    )


if __name__ == "__main__":
    logging.getLogger().setLevel(logging.INFO)
    main()