# infra

Infrastructure for my self-hosted apps (currently [huis](../huis-app)) on [Exoscale](https://www.exoscale.com), managed with [OpenTofu](https://opentofu.org).

## What it creates

| Resource | Purpose |
|---|---|
| `exoscale_compute_instance.server` | Debian 13 VM (default `standard.small`, 2 GB) with IPv4 + IPv6 |
| `exoscale_security_group.web` | Firewall: only 22 (SSH), 80, 443 from outside |
| `exoscale_ssh_key.admin` | Public key allowed to log in |

## Prerequisites

- [OpenTofu](https://opentofu.org/docs/intro/install/) ≥ 1.10
- An Exoscale API key with a role limited to compute (later also DNS and object storage)
- An SSH key pair: `ssh-keygen -t ed25519 -f ~/.ssh/huis-exoscale -C huis-exoscale`

## Usage

```bash
cp .envrc.example .envrc     # fill in the API key, then: direnv allow
make init
make plan
make apply
make ssh
```

The VM is billed per second while it exists. During development, `make destroy` when you're done for the day.

## State

The state is local for now (`terraform.tfstate`, gitignored). It contains resource IDs and IP addresses and must never be committed.
Moving it to Exoscale object storage is a planned next step.
