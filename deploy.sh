#!/bin/bash
set -e

echo "Starting Infrastructure as Code Deployment..."

# 1. Initialize Terraform
echo "Initializing Terraform..."
terraform init

# 2. Apply Infrastructure
echo "Applying Terraform Configuration..."
terraform apply -auto-approve

# 3. Get names from Terraform Outputs
echo "Reading Configuration..."
WEBAPP_NAME=$(terraform output -raw webapp_name)
RG_NAME=$(terraform output -raw resource_group_name)

echo "Infrastructure Ready!"
echo "   Resource Group: $RG_NAME"
echo "   Web App: $WEBAPP_NAME"

# 4. Deploy Application Code
echo "Zipping and Deploying Python Flask App..."
rm -f site.zip

# Exclude fișiere neesențiale
zip -r site.zip . \
  -x "*.git/*" \
  -x "*. terraform/*" \
  -x "*__pycache__/*" \
  -x "*. pyc" \
  -x "site.zip" \
  -x "local_store.json" \
  -x "*. tfstate*" \
  -x "*. tfvars"

echo "Pushing code to Azure..."
az webapp deploy --resource-group $RG_NAME --name $WEBAPP_NAME --src-path site.zip --type zip

echo "Waiting for deployment to complete..."
sleep 15

echo "------------------------------------------------"
echo "BONUS MISSION COMPLETE"
echo "   Infrastructure created via Terraform."
echo "   Cosmos DB Database & Container created."
echo "   Security rules applied via IaC Trigger."
echo "   Python Flask app deployed successfully."
echo "------------------------------------------------"
echo "Website URL: https://$WEBAPP_NAME.azurewebsites. net"
echo ""
echo "Testing endpoint..."
curl -I https://$WEBAPP_NAME.azurewebsites.net || echo "App might still be starting up..."