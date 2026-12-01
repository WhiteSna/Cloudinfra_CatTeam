variable "enable_nat_c" {
  description = "Enable NAT Gateway in AZ-c for HA demonstration"
  type        = bool
  default     = false
}

resource "aws_eip" "nat_c" {
  count  = var.enable_nat_c ? 1 : 0
  domain = "vpc"

  tags = {
    Name = "stub-nat-c-eip"
  }
}

resource "aws_nat_gateway" "nat_c" {
  count = var.enable_nat_c ? 1 : 0

  allocation_id = aws_eip.nat_c[0].id
  subnet_id     = aws_subnet.public_subnet[1].id

  depends_on = [aws_internet_gateway.igw]

  tags = {
    Name = "stub-nat-c"
  }
}

resource "aws_route_table" "private_rt_c" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"

    nat_gateway_id = var.enable_nat_c ? aws_nat_gateway.nat_c[0].id : aws_nat_gateway.nat.id
  }

  tags = {
    Name = "stub-private-rt-c"
  }
}