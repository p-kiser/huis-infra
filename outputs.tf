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
  value       = "ssh -i ${trimsuffix(pathexpand(var.ssh_public_key_path), ".pub")} debian@${exoscale_compute_instance.server.public_ip_address}"
}
