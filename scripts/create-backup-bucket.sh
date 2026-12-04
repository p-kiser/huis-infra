#!/usr/bin/env bash
# Creates the backup bucket with object lock (30 days, governance) and shows its settings.
# Run once from your laptop with a personal SOS key in the AWS CLI profile "exo":
#   aws configure --profile exo
#   scripts/create-backup-bucket.sh [bucket]
set -euo pipefail

BUCKET="${1:-p-kiser-huis-backups}"
ZONE="ch-dk-2"
RETENTION_DAYS=30

export AWS_PROFILE="${AWS_PROFILE:-exo}"
# Print output directly instead of opening it in a pager (less).
export AWS_PAGER=""
# Newer AWS CLIs send checksums that some S3-compatible services reject.
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

s3() { aws s3api --endpoint-url "https://sos-${ZONE}.exo.io" "$@"; }

echo "Using profile ${AWS_PROFILE}:"
aws configure list

echo "Creating bucket ${BUCKET} with object lock..."
s3 create-bucket --bucket "$BUCKET" --object-lock-enabled-for-bucket

echo "Setting default retention: ${RETENTION_DAYS} days, governance..."
s3 put-object-lock-configuration --bucket "$BUCKET" --object-lock-configuration \
  "{\"ObjectLockEnabled\":\"Enabled\",\"Rule\":{\"DefaultRetention\":{\"Mode\":\"GOVERNANCE\",\"Days\":${RETENTION_DAYS}}}}"

echo "Result:"
s3 get-object-lock-configuration --bucket "$BUCKET"
s3 get-bucket-versioning --bucket "$BUCKET"
