# infra

Infrastructure for my self-hosted apps (currently [huis](../huis-app)) on [Exoscale](https://www.exoscale.com), managed with [OpenTofu](https://opentofu.org).

## What it creates

| Resource | Purpose |
|---|---|
| `exoscale_compute_instance.server` | Debian 13 VM (default `standard.small`, 2 GB) with IPv4 + IPv6 |
| `exoscale_security_group.web` | Firewall: only 22 (SSH), 80, 443 from outside |
| `cloud-init.yaml.tftpl` | First boot: SSH keys and hardening, automatic security updates, swap, Docker |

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

The VM is billed per second while it exists. During development, `make destroy` when you're done for the day.

## State

The state is local for now (`terraform.tfstate`, gitignored). It contains resource IDs and IP addresses and must never be committed.
Moving it to Exoscale object storage is a planned next step.
