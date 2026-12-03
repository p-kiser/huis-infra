data "exoscale_template" "os" {
  zone = var.zone
  name = var.template
}

# ----------------------------------------------------------------------------
# Firewall: only SSH, HTTP and HTTPS are reachable from outside.
# Everything else (Postgres, the app port) stays internal.
# ----------------------------------------------------------------------------
resource "exoscale_security_group" "web" {
  name        = "${var.name}-web"
  description = "SSH, HTTP and HTTPS for ${var.name}"
}

locals {
  web_rules = {
    http-v4  = { port = 80, cidr = "0.0.0.0/0" }
    http-v6  = { port = 80, cidr = "::/0" }
    https-v4 = { port = 443, cidr = "0.0.0.0/0" }
    https-v6 = { port = 443, cidr = "::/0" }
  }

  ssh_rules = { for cidr in var.ssh_allowed_cidrs : "ssh-${cidr}" => cidr }
}

resource "exoscale_security_group_rule" "web" {
  for_each = local.web_rules

  security_group_id = exoscale_security_group.web.id
  type              = "INGRESS"
  protocol          = "TCP"
  cidr              = each.value.cidr
  start_port        = each.value.port
  end_port          = each.value.port
  description       = each.key
}

resource "exoscale_security_group_rule" "ssh" {
  for_each = local.ssh_rules

  security_group_id = exoscale_security_group.web.id
  type              = "INGRESS"
  protocol          = "TCP"
  cidr              = each.value
  start_port        = 22
  end_port          = 22
  description       = each.key
}

# ----------------------------------------------------------------------------
# The server
# ----------------------------------------------------------------------------
resource "exoscale_compute_instance" "server" {
  zone = var.zone
  name = var.name

  template_id = data.exoscale_template.os.id
  type        = var.instance_type
  disk_size   = var.disk_size
  ipv6        = true

  security_group_ids = [exoscale_security_group.web.id]

  # First-boot setup: users, SSH hardening, updates, swap. See cloud-init.yaml.tftpl.
  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    ssh_public_keys = values(var.ssh_public_keys)
  })

  labels = {
    project    = var.name
    managed-by = "opentofu"
  }
}
