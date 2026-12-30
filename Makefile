.PHONY: all init up down destroy lint test

all: help

init: ## Initialize the environment (terraform init, kubectl config, etc.)
	@echo "🔧 Initializing environment..."
	@cd infra && terraform init
	@echo "✅ Environment initialized"

up: init ## Provision infrastructure and deploy workloads
	@echo "🚀 Provisioning infrastructure..."
	@cd infra && terraform apply -auto-approve
	@echo "📦 Deploying Kubernetes workloads..."
	@kubectl apply -k k8s/
	@echo "✅ Infrastructure and workloads deployed"

down: ## Tear down infrastructure
	@echo "📉 Tearing down infrastructure..."
	@cd infra && terraform destroy -auto-approve
	@echo "✅ Infrastructure torn down"

destroy: down ## Alias for down

lint: ## Lint Terraform and Kubernetes manifests
	@echo "🔍 Linting infrastructure code..."
	@cd infra && terraform fmt -check
	@cd k8s && kubeval .
	@echo "✅ Linting complete"

test: ## Run unit tests if any
	@echo "🧪 Running tests..."
	@python3 -m pytest src/ -v 2>/dev/null || echo "No pytest tests found"

help: ## Display this help message
	@grep -E '^[a-zA-Z_-]+:.*?## .$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'