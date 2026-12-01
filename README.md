# Azure AKS Platform Engineering with Terraform and GitOps

A portfolio-grade reference platform that provisions an Azure Kubernetes Service (AKS) foundation with reusable Terraform modules, Azure CNI Overlay powered by Cilium, workload identity federation, a private-by-default application identity model, and Argo CD/Helm delivery controls.

> **Portfolio/lab scope:** this repository is designed to be reproducible and reviewable. The default AKS API endpoint is public to make a short-lived lab easier to access; set `private_cluster_enabled = true` for a private control plane and provide private network connectivity before using it in a production design. Key Vault is also left reachable through its public endpoint in this lab; production hardening should add private endpoints, private DNS, and restricted network ACLs.

## Architecture

![Azure AKS platform architecture](docs/screenshots/01-azure-platform-architecture.png)

### What is implemented

- **Terraform platform foundation:** resource group, VNet, dedicated AKS subnet, NSG, Log Analytics workspace, ACR, Key Vault, AKS, and user-assigned workload identity.
- **AKS operations model:** separate system and application node pools, autoscaling, Azure RBAC, disabled local accounts, Azure Policy add-on, Azure CNI Overlay, and Cilium network policy/data plane.
- **Identity and secrets:** OIDC issuer and Workload Identity enabled; Kubernetes service account federates to a user-assigned managed identity; ACR admin account disabled; AKS kubelet identity receives `AcrPull`; application identity receives `Key Vault Secrets User` only.
- **GitOps workload:** Helm chart with non-root execution, read-only root filesystem, dropped Linux capabilities, CPU/memory requests and limits, liveness/readiness probes, HPA, PDB, and NetworkPolicy.
- **Delivery:** Argo CD Application with automated sync, prune, and self-heal; GitLab CI and GitHub Actions examples.
- **Observable sample service:** standard-library Python service exposing `/healthz`, `/readyz`, `/metrics`, and `/` endpoints.

## Repository structure

```text
infra/
  main.tf, variables.tf, outputs.tf, versions.tf
  modules/network/       # VNet, AKS subnet, NSG
  modules/aks/           # AKS cluster and autoscaling user node pool
platform/
  app/                   # runnable Python service and Dockerfile
  helm/platform-api/     # production-minded Helm chart
  argocd/application.yaml
scripts/                 # Bash deploy and destroy helpers
 tests/                  # runtime tests and infrastructure contract tests
docs/screenshots/        # architecture and local test evidence
```

## Local validation (no Azure account required)

Requirements: Python 3.10+ and `pip`.

```bash
python -m pip install pytest
python -m pytest -q
```

The local suite contains **12 passing tests**: six service behavior checks and six platform contract checks. They cover liveness/readiness behavior, HTTP status handling, Prometheus-format metrics, workload identity/OIDC settings, distinct node pools, least-privilege role assignments, workload security context, HPA/PDB/NetworkPolicy presence, and Argo CD self-heal/prune behavior.

![Local test output](docs/screenshots/02-local-test-results.png)

These are executable application tests plus static infrastructure/manifest contract tests. They do **not** replace `terraform validate`, a Helm render against a real cluster, an Azure deployment, or live AKS conformance testing.

## Prerequisites for cloud deployment

- Terraform CLI `>= 1.9.0`
- Azure CLI, an Azure subscription, and an identity allowed to create resource groups, networking, AKS, ACR, Key Vault, managed identities, and role assignments
- `kubectl`, Helm 3, and Docker (for building/pushing the sample image)
- AKS quota and the requested VM SKU available in the chosen Azure region

### 1. Authenticate and configure Terraform

From the repository root in Git Bash/WSL:

```bash
az login
az account set --subscription "<SUBSCRIPTION_ID>"
cp infra/terraform.tfvars.example infra/terraform.tfvars
```

Edit `infra/terraform.tfvars`. Change `name_suffix` to a globally unique 3-6 character lowercase suffix because Azure Container Registry and Key Vault names are globally unique. Choose a supported region and VM size. Keep `private_cluster_enabled = false` only for a short-lived lab where public API access is acceptable.

### 2. Plan and provision

```bash
terraform -chdir=infra init
terraform -chdir=infra fmt -recursive
terraform -chdir=infra validate
terraform -chdir=infra plan -var-file=terraform.tfvars -out=tfplan
terraform -chdir=infra apply tfplan
```

Commit the generated `infra/.terraform.lock.hcl` file to the repository after the first successful `terraform init`; it records the selected provider build for repeatable runs.

Grant the signed-in operator an AKS RBAC role before using `kubectl` (replace values with Terraform outputs):

```bash
AKS_ID=$(az aks show -g "$(terraform -chdir=infra output -raw resource_group_name)" \
  -n "$(terraform -chdir=infra output -raw aks_cluster_name)" --query id -o tsv)
USER_ID=$(az ad signed-in-user show --query id -o tsv)
az role assignment create --assignee "$USER_ID" \
  --role "Azure Kubernetes Service RBAC Cluster Admin" --scope "$AKS_ID"
az aks get-credentials \
  --resource-group "$(terraform -chdir=infra output -raw resource_group_name)" \
  --name "$(terraform -chdir=infra output -raw aks_cluster_name)" --overwrite-existing
```

Role assignment propagation can take a short time. Keep the scope limited to the cluster and use a less privileged role for routine operations.

### 3. Build and push the sample container

```bash
ACR_NAME=$(terraform -chdir=infra output -raw container_registry_name)
IMAGE="$ACR_NAME.azurecr.io/platform-api:1.0.0"
az acr login --name "$ACR_NAME"
docker build -f platform/app/Dockerfile -t "$IMAGE" platform/app
docker push "$IMAGE"
```

### 4. Deploy with Helm

```bash
CLIENT_ID=$(terraform -chdir=infra output -raw platform_api_identity_client_id)
helm upgrade --install platform-api platform/helm/platform-api \
  --namespace platform --create-namespace \
  --set image.repository="$ACR_NAME.azurecr.io/platform-api" \
  --set image.tag="1.0.0" \
  --set serviceAccount.annotations.azure\.workload\.identity/client-id="$CLIENT_ID"
kubectl rollout status deployment/platform-api -n platform
kubectl get pods,svc,hpa,pdb,networkpolicy -n platform
```

The chart's NetworkPolicy permits ingress only from the configured ingress namespace, DNS egress to `kube-system`, and TCP/443 egress. Change `networkPolicy.ingressNamespace` to match the ingress controller namespace installed in the cluster.

### 5. Optional Argo CD GitOps adoption

Install Argo CD using the official chart, update `platform/argocd/application.yaml` with the actual repository URL, and apply it:

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
helm upgrade --install argocd argo/argo-cd --namespace argocd --create-namespace
kubectl apply -f platform/argocd/application.yaml
```

For a private GitHub repository, configure repository credentials in Argo CD using a deploy key or a supported Git credential mechanism. Update the chart values with the real ACR image and identity client ID before enabling automated sync.

### 6. Clean up billable resources

```bash
terraform -chdir=infra destroy -var-file=terraform.tfvars
```

AKS node pools, Log Analytics ingestion, ACR storage, and other Azure resources can incur charges. Destroy the lab after validation and verify the resource group is removed.

## GitHub Actions and GitLab CI

- `.github/workflows/validate.yml` runs the local Python contract suite on pushes and pull requests.
- `.gitlab-ci.yml` includes Terraform formatting/validation, Python tests, Helm lint, and a container build example.
- The GitLab Docker-in-Docker build requires a Linux runner configured to permit Docker-in-Docker. Add Azure authentication as short-lived workload identity/OIDC credentials rather than committing service-principal secrets.

## Design decisions and production follow-ups

1. **Cilium over legacy Azure NPM:** the cluster uses Azure CNI Overlay with Cilium for network-policy enforcement and the data plane. Microsoft's current AKS guidance recommends Azure CNI Overlay and Cilium for new designs. See [AKS network policy guidance](https://learn.microsoft.com/en-us/azure/aks/use-network-policies) and [Azure CNI Overlay overview](https://learn.microsoft.com/en-us/azure/aks/concepts-network-azure-cni-overlay).
2. **Workload identity over static cloud credentials:** Kubernetes service-account tokens are exchanged through the AKS OIDC issuer for a scoped managed identity. See [AKS Workload Identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview).
3. **Private production topology:** for a real enterprise landing zone, add private AKS API access, private endpoints for ACR/Key Vault, private DNS zones, egress control (firewall/NAT design), central policy, backup/restore, cluster upgrade windows, and a remote Terraform backend with state locking.
4. **Operational governance:** add alert rules/SLO dashboards, maintenance windows, policy assignment exemptions where justified, image retention, admission controls, disaster recovery tests, and environment-specific approvals.

## Resume-ready project entry (use only after completing the implementation)

**Enterprise Azure Kubernetes Platform with Terraform and GitOps | Terraform, Azure AKS, Cilium, Helm, Argo CD, Azure Workload Identity**

- Architected reusable Terraform modules provisioning Azure networking, AKS system/application node pools, ACR, Key Vault, and Log Analytics, establishing repeatable environment foundations with autoscaling and resource tagging.
- Enabled Azure CNI Overlay with Cilium, OIDC workload identity federation, Azure RBAC, and least-privilege ACR/Key Vault permissions, eliminating static registry administrator credentials from the application deployment path.
- Implemented an Argo CD/Helm GitOps workload with non-root containers, probes, CPU/memory controls, HPA, PDB, and network policies; verified 12 automated runtime and infrastructure-contract tests across security and release invariants.

**Impact substantiation:** the 12-test count is the actual local suite count. Do not claim production uptime, cloud cost reduction, deployment speed improvement, or incident reduction unless measured during a real Azure deployment.

## License

MIT. See `LICENSE`.
