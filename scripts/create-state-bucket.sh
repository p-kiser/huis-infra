#!/usr/bin/env bash
# Creates the versioned bucket for the OpenTofu state and shows its settings.
# Run once from your laptop with a personal SOS key in the AWS CLI profile "exo":
#   scripts/create-state-bucket.sh [bucket]
# OpenTofu can't create the bucket it stores its own state in, so this stays manual.
set -euo pipefail

BUCKET="${1:-p-kiser-huis-tfstate}"
ZONE="ch-dk-2"

export AWS_PROFILE="${AWS_PROFILE:-exo}"
# Print output directly instead of opening it in a pager (less).
export AWS_PAGER=""
# Newer AWS CLIs send checksums that some S3-compatible services reject.
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

s3() { aws s3api --endpoint-url "https://sos-${ZONE}.exo.io" "$@"; }

echo "Using profile ${AWS_PROFILE}:"
aws configure list

echo "Creating bucket ${BUCKET}..."
s3 create-bucket --bucket "$BUCKET"

# Every write keeps the previous state as an older version: a broken state can be restored.
echo "Enabling versioning..."
s3 put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled

echo "Result:"
s3 get-bucket-versioning --bucket "$BUCKET"
s3 get-bucket-acl --bucket "$BUCKET"
