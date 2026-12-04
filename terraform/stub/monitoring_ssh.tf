# Monitoring EC2에서 DB EC2로 Ansible SSH 접속 허용
resource "aws_vpc_security_group_egress_rule" "mon_db_ssh" {
  security_group_id            = aws_security_group.this["mon"].id
  referenced_security_group_id = aws_security_group.this["db"].id

  description = "Monitoring to DB Ansible SSH"

  ip_protocol = "tcp"
  from_port   = 22
  to_port     = 22
}

# DB EC2에서 Monitoring EC2의 SSH 요청 허용
resource "aws_vpc_security_group_ingress_rule" "db_mon_ssh" {
  security_group_id            = aws_security_group.this["db"].id
  referenced_security_group_id = aws_security_group.this["mon"].id

  description = "Allow Ansible SSH from Monitoring"

  ip_protocol = "tcp"
  from_port   = 22
  to_port     = 22
}
