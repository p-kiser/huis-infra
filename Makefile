.DEFAULT_GOAL := help
.PHONY: help init fmt validate plan apply rebuild destroy ssh output cloud-init

help: ## Show this help
	@grep -E '^[a-zA-Z_/-]+:.*?## ' $(MAKEFILE_LIST) | \
	  awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-11s\033[0m %s\n", $$1, $$2}'

init: ## Download providers (run once, and after changing versions.tf)
	tofu init

fmt: ## Format all .tf files
	tofu fmt -recursive

validate: ## Check formatting and configuration
	tofu fmt -check -recursive
	tofu validate

plan: ## Show what would change
	tofu plan

apply: ## Apply the changes (asks for confirmation)
	tofu apply

rebuild: ## Replace the VM (needed after changing cloud-init; asks for confirmation)
	tofu apply -replace=exoscale_compute_instance.server

destroy: ## Delete everything managed here (asks for confirmation)
	tofu destroy

output: ## Show IPs and the SSH command
	tofu output

ssh: ## Log in to the server
	@$$(tofu output -raw ssh)

cloud-init: ## Wait for cloud-init on the server and show its result
	@$$(tofu output -raw ssh) 'cloud-init status --wait --long'
