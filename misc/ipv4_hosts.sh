# Run this in your Cloud Shell terminal
sudo tee -a /etc/hosts > /dev/null <<'EOF'

# Force IPv4 for Google APIs
EOF

apis=(
  googleapis.com
  www.googleapis.com
  storage.googleapis.com
  iam.googleapis.com
  container.googleapis.com
  cloudresourcemanager.googleapis.com
  compute.googleapis.com
  servicemanagement.googleapis.com
  serviceusage.googleapis.com
  appengine.googleapis.com
  sqladmin.googleapis.com
  pubsub.googleapis.com                                                                                                                   
  artifactregistry.googleapis.com                                                                                                         
  dataflow.googleapis.com                                                                                                                 
  bigtable.googleapis.com                                                                                                                 
  bigtableadmin.googleapis.com                                                                                                            
  cloudbuild.googleapis.com
)

for api in "${apis[@]}"; do
  ipv4=$(dig +short A $api | head -n 1)
  if [ -n "$ipv4" ]; then
    echo "Adding $ipv4 for $api"
    echo "$ipv4 $api" | sudo tee -a /etc/hosts > /dev/null
  else
    echo "Warning: Could not resolve IPv4 for $api"
  fi
done
