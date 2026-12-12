#!/usr/bin/env bash
# Restore test: downloads the latest backup, decrypts it and restores it into a
# throwaway Postgres container on this machine. Production is not touched.
#
# Usage: copy the age private key (AGE-SECRET-KEY-1...) from the password manager
# to the clipboard, then run: scripts/restore-test.sh
set -euo pipefail

BUCKET="${BACKUP_BUCKET:-p-kiser-huis-backups}"
ENDPOINT="https://sos-ch-dk-2.exo.io"
CONTAINER="huis-restore-test"

export AWS_PROFILE="${AWS_PROFILE:-exo}"
export AWS_PAGER=""
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

work="$(mktemp -d)"
cleanup() {
    docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT

latest="$(aws s3api --endpoint-url "$ENDPOINT" list-objects-v2 --bucket "$BUCKET" --prefix postgres/ \
    --query 'sort_by(Contents, &LastModified)[-1].Key' --output text)"
echo "Latest backup: ${latest}"
aws s3api --endpoint-url "$ENDPOINT" get-object --bucket "$BUCKET" --key "$latest" "$work/backup.dump.age" >/dev/null

# The identity is read from stdin (-i -), so the private key never lands in a file.
pbpaste | age --decrypt --identity - --output "$work/backup.dump" "$work/backup.dump.age"
pbcopy </dev/null # clear the clipboard again
echo "Decrypted: $(wc -c <"$work/backup.dump") bytes"

docker run --detach --name "$CONTAINER" -e POSTGRES_PASSWORD=restore-test postgres:18-alpine >/dev/null
# Check over TCP: during initialisation Postgres only listens on its Unix socket.
until docker exec "$CONTAINER" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; do sleep 1; done

docker exec "$CONTAINER" createdb -U postgres huis
# --no-privileges: the dump grants to huis_app, a role this throwaway container doesn't have.
docker exec -i "$CONTAINER" pg_restore -U postgres --dbname=huis --no-owner --no-privileges --exit-on-error <"$work/backup.dump"
# One count per feature table: a table missing from the dump fails here instead of going unnoticed.
docker exec "$CONTAINER" psql -U postgres -d huis --set ON_ERROR_STOP=1 -c '
    select (select count(*) from users) as users,
           (select count(*) from households) as households,
           (select count(*) from items) as items,
           (select count(*) from notes) as notes,
           (select count(*) from expenses) as expenses,
           (select count(*) from recurring_expenses) as recurring;'

echo "Restore test passed."
