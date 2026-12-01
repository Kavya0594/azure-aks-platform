.PHONY: test fmt validate plan apply destroy helm-lint

test:
	python -m pytest

fmt:
	terraform -chdir=infra fmt -recursive

validate:
	terraform -chdir=infra init -backend=false
	terraform -chdir=infra validate

plan:
	terraform -chdir=infra init
	terraform -chdir=infra plan -var-file=terraform.tfvars

apply:
	terraform -chdir=infra apply -var-file=terraform.tfvars

destroy:
	terraform -chdir=infra destroy -var-file=terraform.tfvars

helm-lint:
	helm lint platform/helm/platform-api
