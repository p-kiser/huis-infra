# huis-infra

Infrastructure for my self-hosted household apps (currently [huis-app](https://github.com/p-kiser/huis-app)) on [Exoscale](https://www.exoscale.com), managed with [OpenTofu](https://opentofu.org).

## What it creates

| Resource | Purpose |
|---|---|
| `exoscale_compute_instance.server` | Debian 13 VM (default `standard.small`, 2 GB) with IPv4 + IPv6 |
| `exoscale_security_group.web` | Firewall: only 22 (SSH), 80, 443 from outside |
| `cloud-init.yaml.tftpl` | First boot: SSH keys and hardening, automatic security updates, swap, Docker |
| `backup.tf` | IAM role + API key that may only upload into the backup bucket |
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
openssl rand -hex 32                       # APP_DB_PASSWORD
echo "base64:$(openssl rand -base64 32)"   # APP_KEY
nano /srv/huis/.env                        # fill in all three values
exit
```

Keep these values in a password manager as well: without `APP_KEY` sessions and encrypted values are lost, without the database password a backup is useless.

Then start the stack and watch it come up:

```bash
make deploy
make logs     # migrate exits with 0, app starts, Caddy obtains the certificate
```

### Database roles

The app and the scheduler connect as `huis_app`, which may only read and write rows.
Only `migrate` connects as the owner `huis` and changes the schema. The one-shot
service `db-roles` runs `server/huis/db/roles.sql` before every migration: it creates
`huis_app` on a new server, sets its password from `APP_DB_PASSWORD` and grants access
to the tables, also to those that later migrations create.

To change `APP_DB_PASSWORD`: edit `/srv/huis/.env`, then `make deploy`.

## Households and users

There is no registration. Create households and users on the server:

```bash
make ssh
cd /srv/huis
docker compose exec app /app/huis-app household:create "Some Household"
docker compose exec app /app/huis-app user:create --household some-household [--owner]
docker compose exec app /app/huis-app household:add-user some-household someone@example.com
```

## Deploying changes

```bash
make deploy   # copies compose.yaml and Caddyfile, pulls the images, restarts what changed, reloads Caddy
make logs
```

`.env` is never touched by a deploy. To pin a specific build, set `APP_TAG=sha-<commit>` in `/srv/huis/.env`; without it the stack runs `latest`.

## Automatic deployment (CI)

Pushes to `master` of huis-app deploy themselves: CI builds `ghcr.io/p-kiser/huis-app:sha-<commit>`
and calls the server over SSH. Every Monday, CI also rebuilds the current commit on fresh base
images (Debian security patches) and deploys it as `sha-<commit>-<yyyymmdd>`, after the tests
passed; a tag never changes its image, so rollbacks stay exact. The CI key can do exactly one thing:

| Piece | What it does |
|---|---|
| user `deploy` | no password, not in the docker group, no sudo except the line below |
| forced command (`authorized_keys`) | whatever CI sends, only `huis-deploy "<command>"` runs; no shell, no tunnels |
| `/etc/sudoers.d/huis-deploy` | `deploy` may run `/usr/local/bin/huis-deploy` as `debian`, nothing else |
| `huis-deploy sha-<40 hex>[-<yyyymmdd>]` | rejects any other argument; backup, pin `APP_TAG` in `.env`, pull, up, wait for `/up` |

Set up once (and again after changing anything in `server/huis/deploy/`):

```bash
ssh-keygen -t ed25519 -f ~/.ssh/huis-deploy -C huis-deploy -N ""   # key for CI only
make deploy-user DEPLOY_KEY=~/.ssh/huis-deploy.pub
```

Rollback to an earlier build: `make rollback TAG=sha-<commit>` (or `sha-<commit>-<yyyymmdd>`).
`compose.yaml` and the `Caddyfile` are not deployed by CI; that stays `make deploy`.

## Scheduled tasks

The `scheduler` service runs the app's scheduled tasks (`#[schedule::tasks]` in huis-app's
`src/console/mod.rs`), currently the nightly `expenses:recurring` at 02:00 UTC.
It's the app image with the command `schedule:work`, deployed together with the app.

```sh
docker compose logs scheduler                                  # what ran (the output: see Monitoring)
docker compose run --rm scheduler schedule:list                # the schedule and next runs (UTC)
docker compose run --rm scheduler expenses:recurring           # run a task by hand
```

## Backups

Daily, encrypted `pg_dump` of the database into an Exoscale object storage bucket.

| Who | Can do |
|---|---|
| Server (`huis-backup-writer` key, managed in `backup.tf`) | upload into the backup bucket — nothing else: no read, list or delete |
| You (personal SOS key, laptop only) | create the bucket, list, download, clean up |
| Object lock (governance, 30 days) | protects every backup against delete and overwrite, even with a compromised server |

### Creating the bucket (once, by hand)

The OpenTofu provider can't create buckets, and object lock can only be enabled at creation.
Use the AWS CLI (SOS speaks the S3 API) with a personal API key that has access to SOS
(create it in the portal under IAM, keep it in the password manager):

```bash
brew install awscli
aws configure --profile exo       # SOS key, SOS secret, region ch-dk-2, output json
scripts/create-backup-bucket.sh   # creates p-kiser-huis-backups, prints lock and versioning status
```

Old backups are kept for now: a dump is a few KB, a year of daily backups costs less than a cent.

### Setting up the backup job (once)

Backups are encrypted with [age](https://age-encryption.org) before they leave the server.
The server only has the public key; the private key is needed for every restore.

The key must be a classic X25519 key (`age1...`, about 62 characters): Debian 13 ships age 1.2,
which can't encrypt to post-quantum keys (`age1pq1...`). Newer `age-keygen` versions may create
post-quantum keys by default, so generate it with age 1.2.1 itself:

```bash
brew install age
go run filippo.io/age/cmd/age-keygen@v1.2.1 -o huis-backup.key   # prints the public key (age1...)
# Store the whole content of huis-backup.key in the password manager, then: rm huis-backup.key
```

On the server, `age` comes with cloud-init. On a VM created before that: `sudo apt install age`.
Then create `/srv/huis/backup.env` from `server/huis/backup.env.example` (chmod 600) with the
upload key (`tofu output -raw backup_key`, `tofu output -raw backup_secret`) and the public age key.

```bash
make deploy   # installs /usr/local/bin/huis-backup and the systemd timer (daily around 03:15)
make backup   # run once now and show the log
```

### Monitoring the backups

A check on healthchecks.io receives a ping at the start, on success and on failure, see
[Monitoring](#monitoring).

### Restore test

A backup only counts once it has been restored. On the laptop (needs Docker, the AWS CLI
profile `exo` and `age`), copy the age private key to the clipboard and run:

```bash
scripts/restore-test.sh   # latest backup -> decrypt -> throwaway Postgres container -> row counts
```

Production is not touched; the container and the decrypted dump are removed afterwards.

### Restoring production

```bash
# download and decrypt the backup as restore-test.sh does, then:
scp $(tofu output -raw ssh_args) backup.dump debian@<ipv4>:/tmp/
make ssh
cd /srv/huis
# The scheduler too: it writes to the database and would hold locks pg_restore needs.
docker compose stop app scheduler
docker compose exec -T db pg_restore -U huis -d huis --clean --if-exists --no-owner < /tmp/backup.dump
docker compose start app scheduler
rm /tmp/backup.dump
```

## Monitoring

Three checks on [healthchecks.io](https://healthchecks.io) (free plan). Each one waits for pings and
alerts when a ping says "failed", or when none arrives in time: that also covers a dead server.

| Check | Pinged by | Period / grace | URL goes into |
|---|---|---|---|
| backup | `huis-backup` (`/start`, success, `/fail`) | 1 day / 2 hours | `BACKUP_PING_URL` in `/srv/huis/backup.env` |
| nightly task | the scheduler, after `expenses:recurring` (success or `/fail`, with the task's output) | 1 day / 2 hours | `RECURRING_PING_URL` in `/srv/huis/.env` |
| uptime | `huis-uptime.timer`, every 5 minutes: `/up` through DNS, Caddy and TLS | 5 minutes / 10 minutes | `UPTIME_PING_URL` in `/srv/huis/uptime.env` |

All three are optional: without a URL, nothing is reported. The uptime check runs on the server
itself, so it doesn't notice what only breaks outside (firewall, DNS seen from elsewhere); when the
server is gone, its pings stop and that alerts too. It retries for 30 seconds or more, so the
restart during a deploy doesn't count as an outage.

Set up once: create the checks on healthchecks.io, then on the server create
`/srv/huis/uptime.env` from `server/huis/uptime.env.example` (chmod 600) and add
`RECURRING_PING_URL` to `/srv/huis/.env`. `make deploy` installs the timer and restarts the scheduler
with the new URL.

```bash
make uptime                                                    # run the uptime check now, show its log
```

The nightly check's log on healthchecks.io shows the task's output, e.g. "2 recurring expense(s)
created", or which recurring expense failed. That's the only place it shows up: the scheduler
doesn't put a task's output into `docker compose logs`.

## State

OpenTofu keeps its state in the versioned bucket `p-kiser-huis-tfstate` on SOS (`state.tf`).
OpenTofu encrypts it before upload (pbkdf2 passphrase + AES-GCM), so the bucket never sees IDs, IPs or the backup secret in plain text.
A lock file in the bucket prevents two concurrent `apply`s.

Needed in `.envrc` (see `.envrc.example`):

- `AWS_PROFILE=exo`: personal SOS key for the bucket.
- `TF_VAR_state_passphrase`: the encryption passphrase. **Without it the state is unreadable**; it lives in the password manager.

New machine: install OpenTofu and the AWS CLI, set up the profile `exo` and `.envrc`, then `make init`.

Restoring an older state version (e.g. after a broken `apply`):

```sh
aws s3api --endpoint-url https://sos-ch-dk-2.exo.io list-object-versions \
  --bucket p-kiser-huis-tfstate --prefix huis/terraform.tfstate
aws s3api --endpoint-url https://sos-ch-dk-2.exo.io get-object \
  --bucket p-kiser-huis-tfstate --key huis/terraform.tfstate --version-id <id> old.tfstate
```

The downloaded file is still encrypted; upload it again with `tofu state push -force old.tfstate` (`-force` because its serial is older than the current one).
The bucket was created once by hand with `scripts/create-state-bucket.sh`.
