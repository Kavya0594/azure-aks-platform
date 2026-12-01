#!/usr/bin/env bash
set -euo pipefail
terraform -chdir=infra destroy -var-file=terraform.tfvars
