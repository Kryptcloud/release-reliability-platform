# Release Reliability Platform - common tasks.
# Run `make help` for the list. Everything here is a thin wrapper around
# the same commands documented in the README and scripts/.

IMAGE ?= release-reliability-platform:local
NAMESPACE ?= release-reliability
KIND_CLUSTER ?= rrp

.PHONY: help
help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-18s %s\n", $$1, $$2}'

.PHONY: build
build: ## Build the workload image
	docker build -t $(IMAGE) ./app

.PHONY: kind-up
kind-up: ## Create a local kind cluster and load the image
	kind create cluster --name $(KIND_CLUSTER)
	docker build -t $(IMAGE) ./app
	kind load docker-image $(IMAGE) --name $(KIND_CLUSTER)

.PHONY: kind-down
kind-down: ## Delete the local kind cluster
	kind delete cluster --name $(KIND_CLUSTER)

.PHONY: deploy-dev
deploy-dev: ## Deploy the dev overlay with the local image
	./scripts/deploy.sh dev $(IMAGE)

.PHONY: deploy-prod
deploy-prod: ## Deploy the prod overlay (pinned image)
	./scripts/deploy.sh prod

.PHONY: smoke
smoke: ## Smoke-test the running service
	./scripts/smoke-test.sh $(NAMESPACE)

.PHONY: rollback
rollback: ## Roll back to the previous revision and verify
	./scripts/rollback.sh $(NAMESPACE)

.PHONY: monitoring-up
monitoring-up: ## Start Prometheus + Grafana + Alertmanager + app
	docker compose -f monitoring/docker-compose.yml up -d --build
	@echo "Grafana http://localhost:3000  Prometheus http://localhost:9090  Alertmanager http://localhost:9093  App http://localhost:8080"

.PHONY: monitoring-down
monitoring-down: ## Stop the monitoring stack
	docker compose -f monitoring/docker-compose.yml down

.PHONY: validate
validate: ## Render overlays and validate schemas (needs kubeconform)
	kubectl kustomize k8s/overlays/dev | kubeconform -strict -summary
	kubectl kustomize k8s/overlays/prod | kubeconform -strict -summary

.PHONY: tf-validate
tf-validate: ## Terraform fmt + init (no backend) + validate
	cd terraform/aws && terraform fmt -check -recursive && terraform init -backend=false -input=false && terraform validate

.PHONY: backup
backup: ## Snapshot config + cluster state
	./scripts/backup-config.sh $(NAMESPACE)
