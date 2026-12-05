# Where OpenTofu keeps its state: a versioned bucket on Exoscale SOS (created by
# scripts/create-state-bucket.sh), encrypted by OpenTofu before it leaves the laptop.
#
# Backend credentials: the personal SOS key from the AWS CLI profile in AWS_PROFILE (see .envrc.example).
# Encryption passphrase: TF_VAR_state_passphrase. Without it the state can't be read, so keep it in the password manager.
terraform {
  backend "s3" {
    bucket = "p-kiser-huis-tfstate"
    key    = "huis/terraform.tfstate"
    region = "ch-dk-2"

    endpoints = {
      s3 = "https://sos-ch-dk-2.exo.io"
    }

    # SOS speaks S3, but has no AWS account, STS or metadata API.
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true

    # Lock file in the bucket (SOS supports the conditional writes this needs).
    use_lockfile = true
  }

  encryption {
    # Never rename these two once the state is encrypted: the names are stored with the state.
    key_provider "pbkdf2" "passphrase" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "default" {
      keys = key_provider.pbkdf2.passphrase
    }

    # Only for the one-time migration: lets OpenTofu read the old, unencrypted state.
    # Remove after the migration (see README, State).
    method "unencrypted" "migrate" {}

    state {
      method = method.aes_gcm.default
      fallback {
        method = method.unencrypted.migrate
      }
    }

    plan {
      method = method.aes_gcm.default
      fallback {
        method = method.unencrypted.migrate
      }
    }
  }
}
