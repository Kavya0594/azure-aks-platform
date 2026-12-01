#!/usr/bin/env bash
set -euo pipefail

: "${AZURE_SUBSCRIPTION_ID:?Set AZURE_SUBSCRIPTION_ID before deployment}"

az account set --subscription "$AZURE_SUBSCRIPTION_ID"
terraform -chdir=infra init
terraform -chdir=infra validate
terraform -chdir=infra plan -var-file=terraform.tfvars -out=tfplan
terraform -chdir=infra apply tfplan

RESOURCE_GROUP="$(terraform -chdir=infra output -raw resource_group_name)"
CLUSTER_NAME="$(terraform -chdir=infra output -raw aks_cluster_name)"
az aks get-credentials --resource-group "$RESOURCE_GROUP" --name "$CLUSTER_NAME" --overwrite-existing
ACR_NAME="$(terraform -chdir=infra output -raw container_registry_name)"
IMAGE="$ACR_NAME.azurecr.io/platform-api:1.0.0"
az acr login --name "$ACR_NAME"
docker build -f platform/app/Dockerfile -t "$IMAGE" platform/app
docker push "$IMAGE"
kubectl create namespace platform --dry-run=client -o yaml | kubectl apply -f -
helm upgrade --install platform-api platform/helm/platform-api --namespace platform \
  --set image.repository="$ACR_NAME.azurecr.io/platform-api" \
  --set-string "serviceAccount.annotations.azure\\.workload\\.identity/client-id=$(terraform -chdir=infra output -raw platform_api_identity_client_id)"
