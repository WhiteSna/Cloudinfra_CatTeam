# Independent management recovery path for Bastion HA.

resource "aws_security_group" "eice" {
  name        = "catteam-eice-sg"
  description = "SSH recovery access to CatTeam Bastion nodes"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name    = "catteam-eice-sg"
    Project = "CatTeam"
    Role    = "management-recovery"
  }
}

resource "aws_vpc_security_group_egress_rule" "eice_to_bastion" {
  security_group_id            = aws_security_group.eice.id
  referenced_security_group_id = aws_security_group.this["bastion"].id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  description                  = "Allow SSH only to Bastion nodes"
}

resource "aws_vpc_security_group_ingress_rule" "bastion_from_eice" {
  security_group_id            = aws_security_group.this["bastion"].id
  referenced_security_group_id = aws_security_group.eice.id
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  description                  = "Allow SSH from recovery endpoint"
}

resource "aws_ec2_instance_connect_endpoint" "bastion_recovery" {
  subnet_id          = aws_subnet.public_subnet[1].id
  security_group_ids = [aws_security_group.eice.id]
  preserve_client_ip = false

  depends_on = [
    aws_vpc_security_group_egress_rule.eice_to_bastion,
    aws_vpc_security_group_ingress_rule.bastion_from_eice
  ]

  tags = {
    Name    = "catteam-bastion-recovery"
    Project = "CatTeam"
    Role    = "management-recovery"
  }
}
