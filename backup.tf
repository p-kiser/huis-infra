# ----------------------------------------------------------------------------
# Backups: the server may only upload into the backup bucket.
#
# The bucket itself is created once by hand (with object lock, see README):
# the provider can't create buckets, and backups should outlive anything
# OpenTofu manages here.
# ----------------------------------------------------------------------------

resource "exoscale_iam_role" "backup_writer" {
  name        = "${var.name}-backup-writer"
  description = "Upload-only access to ${var.backup_bucket}: no read, list or delete"
  editable    = true

  policy = {
    default_service_strategy = "deny"
    services = {
      sos = {
        type = "rules"
        rules = [
          {
            action     = "allow"
            expression = "operation == 'put-object' && parameters.bucket == '${var.backup_bucket}'"
          },
        ]
      }
    }
  }
}

# The secret ends up in the state (encrypted on SOS, see state.tf); read it with
# `tofu output -raw backup_secret` and put it into /srv/huis/backup.env.
resource "exoscale_iam_api_key" "backup_writer" {
  name    = "${var.name}-backup-writer"
  role_id = exoscale_iam_role.backup_writer.id
}
