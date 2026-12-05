variable "zone" {
  description = "Exoscale zone, e.g. ch-dk-2 (Zurich) or ch-gva-2 (Geneva)."
  type        = string
  default     = "ch-dk-2"
}

variable "name" {
  description = "Name of the server; also used as prefix for related resources."
  type        = string
  default     = "huis"
}

variable "instance_type" {
  description = "Instance type in <family>.<size> format. Changing it stops and restarts the server."
  type        = string
  default     = "standard.small"
}

variable "disk_size" {
  description = "Root disk in GiB. Can only grow, never shrink."
  type        = number
  default     = 20
}

variable "template" {
  description = "Name of the OS template as listed by Exoscale."
  type        = string
  default     = "Linux Debian 13 (Trixie) 64-bit"
}

variable "ssh_public_keys" {
  description = "Public SSH keys allowed to log in as the admin user, one per device (e.g. { laptop = \"ssh-ed25519 AAAA... pascal@laptop\" })."
  type        = map(string)

  validation {
    condition     = length(var.ssh_public_keys) > 0
    error_message = "At least one SSH key is required, otherwise nobody can log in."
  }
}

variable "ssh_identity_file" {
  description = "Private key for the ssh output (e.g. ~/.ssh/huis-exoscale). Leave null if your agent or ~/.ssh/config picks the key."
  type        = string
  default     = null
}

variable "ssh_allowed_cidrs" {
  description = "Networks allowed to connect via SSH. Narrow this down if you have a fixed IP."
  type        = list(string)
  default     = ["0.0.0.0/0", "::/0"]
}

variable "backup_bucket" {
  description = "Name of the backup bucket (created by hand, see README). Bucket names are global, so it must be unique."
  type        = string
  default     = "p-kiser-huis-backups"
}

variable "state_passphrase" {
  description = "Passphrase for the state encryption (set TF_VAR_state_passphrase, never in a file in this repo)."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.state_passphrase) >= 16
    error_message = "The state passphrase must be at least 16 characters long."
  }
}
