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

variable "ssh_public_key_path" {
  description = "Path to the public SSH key that may log in to the server."
  type        = string
  default     = "~/.ssh/huis-exoscale.pub"
}

variable "ssh_allowed_cidrs" {
  description = "Networks allowed to connect via SSH. Narrow this down if you have a fixed IP."
  type        = list(string)
  default     = ["0.0.0.0/0", "::/0"]
}
