# Bastion 초기 SSH 접속 허용 IP
variable "bastion_ssh_allowed_cidrs" {
  description = "Approved administrator IPv4 addresses for temporary SSH access"
  type        = set(string)
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.bastion_ssh_allowed_cidrs :
      can(cidrnetmask(cidr)) && endswith(cidr, "/32")
    ])

    error_message = "Only valid IPv4 /32 CIDRs are allowed."
  }
}

# 승인된 관리자 IP만 Bastion SSH 허용
resource "aws_vpc_security_group_ingress_rule" "bastion_bootstrap_ssh" {
  for_each = var.bastion_ssh_allowed_cidrs

  security_group_id = aws_security_group.this["bastion"].id
  description       = "Temporary administrator SSH access"

  ip_protocol = "tcp"
  from_port   = 22
  to_port     = 22
  cidr_ipv4   = each.value
}