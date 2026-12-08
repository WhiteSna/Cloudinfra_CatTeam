# Bastion HA - Secondary node in AZ-c
resource "aws_instance" "bastion_standby" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.public_subnet[1].id
  vpc_security_group_ids      = [aws_security_group.this["bastion"].id]
  key_name                    = aws_key_pair.admin.key_name
  associate_public_ip_address = true
  source_dest_check           = false

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_size           = 8
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name    = "stub-bastion-c"
    Role    = "bastion"
    Project = "CatTeam"
    Owner   = "Infra"
    Node    = "c"
  }
}
