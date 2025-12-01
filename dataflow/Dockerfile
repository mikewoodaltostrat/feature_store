# Use the official Dataflow base image.
FROM gcr.io/dataflow-templates-base/python311-template-launcher-base

# Set the working directory in the container
WORKDIR /app

# Set environment variables for the flex template
ENV FLEX_TEMPLATE_PYTHON_PY_FILE=/template/main.py

# Create a directory for the dataflow code
RUN mkdir -p /app/dataflow

# Install pip requirements
COPY dataflow/requirements.txt /app/dataflow/
RUN pip install --no-cache-dir -r /app/dataflow/requirements.txt

# Copy the pipeline code
COPY dataflow/main.py /template/

# Create a directory for the schemas
RUN mkdir -p /app/schemas

# Copy the schema files
COPY item_schema.json /app/schemas/
COPY member_schema.json /app/schemas/

