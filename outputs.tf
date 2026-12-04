output "ipv4" {
  description = "Public IPv4 address of the server."
  value       = exoscale_compute_instance.server.public_ip_address
}

output "ipv6" {
  description = "Public IPv6 address of the server."
  value       = exoscale_compute_instance.server.ipv6_address
}

output "ssh" {
  description = "How to log in. The default user depends on the template (Debian: debian)."
  value       = "ssh ${var.ssh_identity_file == null ? "" : "-i ${pathexpand(var.ssh_identity_file)} "}debian@${exoscale_compute_instance.server.public_ip_address}"
}

output "ssh_args" {
  description = "Extra arguments for ssh/scp (the identity file, if set). Used by make deploy."
  value       = var.ssh_identity_file == null ? "" : "-i ${pathexpand(var.ssh_identity_file)}"
}

output "backup_key" {
  description = "API key for uploading backups (goes into /srv/huis/backup.env)."
  value       = exoscale_iam_api_key.backup_writer.key
}

output "backup_secret" {
  description = "Secret for the backup API key. Shown only with: tofu output -raw backup_secret"
  value       = exoscale_iam_api_key.backup_writer.secret
  sensitive   = true
}
