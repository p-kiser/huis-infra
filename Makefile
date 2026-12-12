.DEFAULT_GOAL := help

# Evaluated lazily (=), so tofu only runs for targets that need it.
SERVER   = debian@$(shell tofu output -raw ipv4)
SSH_ARGS = $(shell tofu output -raw ssh_args)

.PHONY: help init fmt validate plan apply rebuild destroy ssh output cloud-init deploy logs backup uptime deploy-user rollback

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

deploy: ## Copy server/huis to /srv/huis and (re)start the stack
	ssh $(SSH_ARGS) $(SERVER) 'sudo install -d -o debian -g debian /srv/huis /srv/huis/db'
	scp $(SSH_ARGS) server/huis/compose.yaml server/huis/Caddyfile $(SERVER):/srv/huis/
	scp $(SSH_ARGS) server/huis/db/roles.sql $(SERVER):/srv/huis/db/
	scp $(SSH_ARGS) server/huis/backup/* server/huis/uptime/* $(SERVER):/tmp/
	ssh $(SSH_ARGS) $(SERVER) 'sudo install -m 755 /tmp/huis-backup /tmp/huis-uptime /usr/local/bin/ \
	  && sudo install -m 644 /tmp/huis-backup.service /tmp/huis-backup.timer \
	       /tmp/huis-uptime.service /tmp/huis-uptime.timer /etc/systemd/system/ \
	  && sudo systemctl daemon-reload && sudo systemctl enable --now huis-backup.timer huis-uptime.timer'
	ssh $(SSH_ARGS) $(SERVER) 'cd /srv/huis && docker compose pull && docker compose up -d --remove-orphans'
	@# Caddy reads the Caddyfile only at startup, and `up` doesn't restart it for a changed file.
	ssh $(SSH_ARGS) $(SERVER) 'cd /srv/huis && docker compose exec -T caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile'

logs: ## Follow the logs of the huis stack
	ssh -t $(SSH_ARGS) $(SERVER) 'cd /srv/huis && docker compose logs -f --tail=100'

backup: ## Run a backup now and show its log
	ssh $(SSH_ARGS) $(SERVER) 'sudo systemctl start huis-backup.service; sudo journalctl -u huis-backup -n 20 --no-pager'

uptime: ## Run the uptime check now and show its log
	ssh $(SSH_ARGS) $(SERVER) 'sudo systemctl start huis-uptime.service; sudo journalctl -u huis-uptime -n 10 --no-pager'

deploy-user: ## Set up the restricted CI deploy user (DEPLOY_KEY=~/.ssh/huis-deploy.pub)
	@test -n "$(DEPLOY_KEY)" || { echo "usage: make deploy-user DEPLOY_KEY=~/.ssh/huis-deploy.pub"; exit 1; }
	scp $(SSH_ARGS) server/huis/deploy/* $(SERVER):/tmp/
	ssh $(SSH_ARGS) $(SERVER) 'sudo bash /tmp/setup-deploy-user' < $(DEPLOY_KEY)

rollback: ## Deploy an earlier app image (TAG=sha-<commit>[-<yyyymmdd>])
	@test -n "$(TAG)" || { echo "usage: make rollback TAG=sha-<commit>"; exit 1; }
	ssh $(SSH_ARGS) $(SERVER) '/usr/local/bin/huis-deploy $(TAG)'
