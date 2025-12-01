## Building the Dataflow Flex Template

To successfully build the Dataflow Flex Template using `gcloud dataflow flex-template build` in Cloud Build, the following arguments are required:

*   `--sdk-language=PYTHON`
*   `--py-path=dataflow/main.py`
*   `--flex-template-base-image=gcr.io/dataflow-templates-base/python3-template-launcher-base`
*   `--env=FLEX_TEMPLATE_PYTHON_PY_FILE=/app/dataflow/main.py`
*   `--temp-location=<gcs_path>` (e.g., `gs://<project-id>_cloudbuild/tmp`)

Additionally, ensure the GCS bucket for the template file exists (e.g., `gs://<project-id>`).

The final successful command in `cloudbuild.yaml` was:

```yaml
- name: 'gcr.io/google.com/cloudsdktool/cloud-sdk'
  entrypoint: 'bash'
  args:
    - '-c'
    - 'gcloud dataflow flex-template build gs://${PROJECT_ID}/dataflow-templates/flex/vfs-feature-sync-template.json --image-gcr-path=us-central1-docker.pkg.dev/${PROJECT_ID}/${_AR_REPO_NAME}/dataflow-flex-template:latest --metadata-file=dataflow/flex_template_metadata.json --sdk-language=PYTHON --py-path=dataflow/main.py --flex-template-base-image=gcr.io/dataflow-templates-base/python3-template-launcher-base --env=FLEX_TEMPLATE_PYTHON_PY_FILE=/app/dataflow/main.py --temp-location=gs://${PROJECT_ID}_cloudbuild/tmp'
```
