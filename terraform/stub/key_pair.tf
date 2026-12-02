# 관리자 SSH 공개키 경로
variable "admin_public_key_path" {
  description = "Path to the administrator SSH public key"
  type        = string
  default     = "~/.ssh/catteam_aws.pub"
}

# AWS EC2 Key Pair 자동 등록
resource "aws_key_pair" "admin" {
  key_name   = "catteam-admin"
  public_key = trimspace(file(pathexpand(var.admin_public_key_path)))
}

# HA Terraform 연동용 Output
output "key_name" {
  value = aws_key_pair.admin.key_name
}
