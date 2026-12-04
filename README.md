# huis-infra

Infrastructure for my self-hosted household apps (currently [huis-app](https://github.com/p-kiser/huis-app)) on [Exoscale](https://www.exoscale.com), managed with [OpenTofu](https://opentofu.org).

## What it creates

| Resource | Purpose |
|---|---|
| `exoscale_compute_instance.server` | Debian 13 VM (default `standard.small`, 2 GB) with IPv4 + IPv6 |
| `exoscale_security_group.web` | Firewall: only 22 (SSH), 80, 443 from outside |
| `cloud-init.yaml.tftpl` | First boot: SSH keys and hardening, automatic security updates, swap, Docker |
| `server/huis/` | Production stack in `/srv/huis`: Caddy (HTTPS), app, migrations, Postgres |

## Prerequisites

- [OpenTofu](https://opentofu.org/docs/intro/install/) ≥ 1.10
- An Exoscale API key with a role limited to compute (later also DNS and object storage)
- One SSH key per device, listed in `terraform.tfvars` (see `terraform.tfvars.example`)

## Usage

```bash
cp .envrc.example .envrc     # fill in the API key, then: direnv allow
cp terraform.tfvars.example terraform.tfvars   # add your public keys
make init
make plan
make apply
make ssh
```

The VM is billed per second while it exists. Every rebuild gives it a new IP address, so the DNS records must be updated afterwards.

## DNS

The zone `huis.lu` stays at Infomaniak. Point the records for the app at the server (`make output`):

```
new.huis.lu.   A      <ipv4>
new.huis.lu.   AAAA   <ipv6>
```

Caddy needs these records to obtain its certificate.

## First deployment

Secrets never go into this repository or CI. They live only in `/srv/huis/.env` on the server, created once by hand:

```bash
scp $(tofu output -raw ssh_args) server/huis/.env.example debian@<ipv4>:/tmp/env
make ssh
```

On the server:

```bash
sudo install -d -o debian -g debian /srv/huis
mv /tmp/env /srv/huis/.env && chmod 600 /srv/huis/.env
openssl rand -hex 32                       # POSTGRES_PASSWORD (hex keeps the database URL valid)
echo "base64:$(openssl rand -base64 32)"   # APP_KEY
nano /srv/huis/.env                        # fill in both values
exit
```

Keep both values in a password manager as well: without `APP_KEY` sessions and encrypted values are lost, without the database password a backup is useless.

Then start the stack and watch it come up:

```bash
make deploy
make logs     # migrate exits with 0, app starts, Caddy obtains the certificate
```

## Users

There is no registration. Create users on the server:

```bash
make ssh
cd /srv/huis && docker compose exec app /app/huis-app user:create
```

## Deploying changes

```bash
make deploy   # copies compose.yaml and Caddyfile, pulls the images, restarts what changed
make logs
```

`.env` is never touched by a deploy. To pin a specific build, set `APP_TAG=sha-<commit>` in `/srv/huis/.env`; without it the stack runs `latest`.

## State

The state is local for now (`terraform.tfstate`, gitignored). It contains resource IDs and IP addresses and must never be committed.
Moving it to Exoscale object storage is a planned next step.
