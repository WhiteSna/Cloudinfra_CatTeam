terraform {
  required_version = "~>1.17.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "az" {
  type    = list(string)
  default = ["ap-northeast-2a", "ap-northeast-2c"]
}

locals {
  bastion_in = {
    wire_guard = { prt = "udp", port = "51820", cidr = "0.0.0.0/0" }
    mon_node   = { prt = "tcp", port = "9100", sg = "mon" }
  }

  bastion_out = {
    db_ssh      = { port = 22, sg = "db" }
    db_pg       = { port = 5432, sg = "db" }
    mon_ssh     = { port = 22, sg = "mon" }
    mon_grafana = { port = 3000, sg = "mon" }
    mon_prom    = { port = 9090, sg = "mon" }
    net_http    = { port = 80, cidr = "0.0.0.0/0" }
    net_https   = { port = 443, cidr = "0.0.0.0/0" }
  }

  db_in = {
    bastion_ssh = { port = 22, sg = "bastion" }
    bastion_pg  = { port = 5432, sg = "bastion" }
    mon_node    = { port = 9100, sg = "mon" }
    mon_pg      = { port = 9187, sg = "mon" }
    db_pg       = { port = 5432, sg = "db" }
  }

  mon_out = {
    bastion_node = { port = 9100, sg = "bastion" }
    db_node      = { port = 9100, sg = "db" }
    db_pg        = { port = 9187, sg = "db" }
    net_http     = { port = 80, cidr = "0.0.0.0/0" }
    net_https    = { port = 443, cidr = "0.0.0.0/0" }
  }
}

provider "aws" {
  region = "ap-northeast-2"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags = {
    Name = "stub-vpc"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "stub-igw"
  }
}

resource "aws_subnet" "public_subnet" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.${count.index}.0/24"
  availability_zone       = var.az[count.index]
  map_public_ip_on_launch = true
  tags = {
    Name = "stub-public-subnet${count.index}"
  }
}

resource "aws_subnet" "private_subnet" {
  count             = 4
  vpc_id            = aws_vpc.main.id
  cidr_block        = count.index < 2 ? "10.0.${count.index + 10}.0/24" : "10.0.${count.index - 2 + 100}.0/24"
  availability_zone = var.az[count.index % 2]

  tags = {
    Name = count.index < 2 ? "stub-private-app-subnet${count.index}" : "stub-private-data-subnet${count.index - 2}"
  }
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public_subnet[count.index].id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "stub-nat-eip" }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_subnet[0].id
  tags = {
    Name = "stub-nat"
  }
  depends_on = [aws_internet_gateway.igw]
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
}

resource "aws_route_table_association" "private" {
  count     = 4
  subnet_id = aws_subnet.private_subnet[count.index].id

  route_table_id = count.index % 2 == 0 ? aws_route_table.private_rt.id : aws_route_table.private_rt_c.id
}

resource "aws_security_group" "this" {
  for_each = toset(["bastion", "db", "mon"])

  name   = "stub-${each.key}-sg"
  vpc_id = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "bastion_in" {
  for_each = local.bastion_in

  security_group_id            = aws_security_group.this["bastion"].id
  ip_protocol                  = each.value.prt
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = try(aws_security_group.this[each.value.sg].id, null)
  cidr_ipv4                    = try(each.value.cidr, null)
}

resource "aws_vpc_security_group_egress_rule" "bastion_out" {
  for_each = local.bastion_out

  security_group_id            = aws_security_group.this["bastion"].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = try(aws_security_group.this[each.value.sg].id, null)
  cidr_ipv4                    = try(each.value.cidr, null)
}

# db in 보안 그룹 규칙 추가
resource "aws_vpc_security_group_ingress_rule" "db_in" {
  for_each = local.db_in

  security_group_id            = aws_security_group.this["db"].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = aws_security_group.this[each.value.sg].id
}

# db out 보안그룹 규칙 추가
resource "aws_vpc_security_group_egress_rule" "db_out" {
  for_each = toset(["80", "443"])

  security_group_id = aws_security_group.this["db"].id
  ip_protocol       = "tcp"
  from_port         = each.key
  to_port           = each.key
  cidr_ipv4         = "0.0.0.0/0"
}

# mon_in 보안그룹 규칙 추가
resource "aws_vpc_security_group_ingress_rule" "mon_in" {
  for_each = toset(["22", "3000", "9090"])

  security_group_id            = aws_security_group.this["mon"].id
  ip_protocol                  = "tcp"
  from_port                    = each.key
  to_port                      = each.key
  referenced_security_group_id = aws_security_group.this["bastion"].id
}

# mon_out 보안그룹 규칙 추가
resource "aws_vpc_security_group_egress_rule" "mon_out" {
  for_each = local.mon_out

  security_group_id            = aws_security_group.this["mon"].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = try(aws_security_group.this[each.value.sg].id, null)
  cidr_ipv4                    = try(each.value.cidr, null)
}

# rocky ami 조회
data "aws_ami" "rocky" {
  filter {
    name   = "image-id"
    values = ["ami-015dc263f405fc73c"]
  }
  owners = ["792107900819"]
  filter {
    name   = "name"
    values = ["Rocky-8-EC2-Base-8.10*"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# ubuntu ami 조회
data "aws_ami" "ubuntu" {
  filter {
    name   = "image-id"
    values = ["ami-05c9f734cdafdd03a"]
  }
  owners = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

# db ec2 생성
resource "aws_instance" "data_ec2" {
  count = 2

  ami                    = data.aws_ami.rocky.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private_subnet[count.index + 2].id
  vpc_security_group_ids = [aws_security_group.this["db"].id]
  key_name               = aws_key_pair.admin.key_name
  iam_instance_profile   = aws_iam_instance_profile.db_backup.name
  tags = {
    Name = count.index == 0 ? "stub-db-a" : "stub-db-c",
    Role = "db"
  }
}

# mon ec2 생성
resource "aws_instance" "mon_ec2" {
  ami                    = data.aws_ami.rocky.id
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.private_subnet[1].id
  vpc_security_group_ids = [aws_security_group.this["mon"].id]
  key_name               = aws_key_pair.admin.key_name
  iam_instance_profile   = aws_iam_instance_profile.mon_discovery.name
  tags = {
    Name = "stub-mon-c"
    Role = "mon"
  }
}

# bastion 생성
resource "aws_instance" "bastion_ec2" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public_subnet[0].id
  vpc_security_group_ids = [aws_security_group.this["bastion"].id]
  key_name               = aws_key_pair.admin.key_name
  source_dest_check      = false

  tags = {
    Name = "stub-bastion-a"
    Role = "bastion"
  }
}

# bastion 탄력적 ip 할당
resource "aws_eip" "bastion" {
  instance = aws_instance.bastion_ec2.id
  domain   = "vpc"
  tags     = { Name = "stub-bastion-eip" }

  # Runtime EIP failover is managed outside Terraform.
  lifecycle {
    ignore_changes  = [instance]
    prevent_destroy = true
  }
}

# s3 버킷 생성
resource "aws_s3_bucket" "backup" {
  bucket_prefix = "catteam-db-backup-"
  force_destroy = false
}

# 엔드 포인트 생성과 프라이빗 라우팅 테이블 붙이기
resource "aws_vpc_endpoint" "s3" {
  vpc_id       = aws_vpc.main.id
  service_name = "com.amazonaws.ap-northeast-2.s3"

  route_table_ids = [
    aws_route_table.private_rt.id,
    aws_route_table.private_rt_c.id
  ]
}

output "vpc_id" { value = aws_vpc.main.id }
output "public_subnet_ids" { value = aws_subnet.public_subnet[*].id }
output "app_subnet_ids" { value = slice(aws_subnet.private_subnet[*].id, 0, 2) }
output "sg_ids" { value = { for k, v in aws_security_group.this : k => v.id } }
output "bastion_public_ip" { value = aws_eip.bastion.public_ip }
output "db_private_ip" { value = aws_instance.data_ec2[*].private_ip }
# DB 스트리밍 복제용: db SG 끼리 5432 (in 은 db_in 의 db_pg)
resource "aws_vpc_security_group_egress_rule" "db_repl_out" {
  security_group_id            = aws_security_group.this["db"].id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.this["db"].id
}

# 백업 버킷: 30일 지난 백업 자동 삭제
resource "aws_s3_bucket_lifecycle_configuration" "backup" {
  bucket = aws_s3_bucket.backup.id

  rule {
    id     = "expire-30d"
    status = "Enabled"
    filter {}
    expiration {
      days = 30
    }
  }
}
