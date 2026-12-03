terraform {
  required_version = "~>1.17.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-northeast-2"
}

# ── 성우님 stub 리소스를 이름으로 찾기 (State 공유 X) ──
data "aws_vpc" "stub" {
  tags = { Name = "stub-vpc" }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.stub.id]
  }
  tags = { Name = "stub-public-subnet*" }
}

data "aws_subnets" "app" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.stub.id]
  }
  tags = { Name = "stub-private-app-subnet*" }
}

data "aws_security_group" "stub" {
  for_each = toset(["bastion", "db", "mon"])
  vpc_id   = data.aws_vpc.stub.id
  name     = "stub-${each.key}-sg"
}

locals {
  stub = {
    vpc_id            = data.aws_vpc.stub.id
    public_subnet_ids = sort(data.aws_subnets.public.ids)
    app_subnet_ids    = sort(data.aws_subnets.app.ids)
    sg_ids            = { for k, v in data.aws_security_group.stub : k => v.id }
    key_name          = "catteam-admin"
  }

  sg = merge(local.stub.sg_ids, { for k, v in aws_security_group.this : k => v.id })

  app_in = {
    mon_node    = { port = 9100, sg = "mon" }
    mon_nginx   = { port = 9113, sg = "mon" }
    mon_metrics = { port = 80, sg = "mon" }
    alb_http    = { port = 80, sg = "alb" }
    bastion_ssh = { port = 22, sg = "bastion" }
  }

  app_out = {
    db_pg     = { port = 5432, sg = "db" }
    net_http  = { port = 80, cidr = "0.0.0.0/0" }
    net_https = { port = 443, cidr = "0.0.0.0/0" }
  }

  pair_out = {
    bastion_ssh = { port = 22, sg = "bastion" }
    mon_nginx   = { port = 9113, sg = "mon" }
    mon_metrics = { port = 80, sg = "mon" }
    mon_node    = { port = 9100, sg = "mon" }
  }
}

resource "aws_security_group" "this" {
  for_each = toset(["alb", "app"])
  name     = "ha-${each.key}-sg"
  vpc_id   = local.stub.vpc_id
}

resource "aws_lb_target_group" "app" {
  name     = "ha-app-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = local.stub.vpc_id

  health_check {
    path                = "/healthz"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb" "app" {
  name               = "ha-alb"
  load_balancer_type = "application"
  subnets            = local.stub.public_subnet_ids
  security_groups    = [local.sg["alb"]]
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = var.enable_https ? "redirect" : "forward"
    target_group_arn = var.enable_https ? null : aws_lb_target_group.app.arn

    dynamic "redirect" {
      for_each = var.enable_https ? [1] : []
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_in" {
  security_group_id = local.sg["alb"]
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_out" {
  security_group_id            = local.sg["alb"]
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = local.sg["app"]
}

resource "aws_vpc_security_group_ingress_rule" "app_in" {
  for_each = local.app_in

  security_group_id            = local.sg["app"]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = local.sg[each.value.sg]
}

resource "aws_vpc_security_group_egress_rule" "app_out" {
  for_each = local.app_out

  security_group_id            = local.sg["app"]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = try(local.sg[each.value.sg], null)
  cidr_ipv4                    = try(each.value.cidr, null)
}

resource "aws_vpc_security_group_ingress_rule" "pair_in" {
  security_group_id            = local.sg["db"]
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = local.sg["app"]
}

resource "aws_vpc_security_group_egress_rule" "pair_out" {
  for_each = local.pair_out

  security_group_id            = local.sg[each.value.sg]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  referenced_security_group_id = local.sg["app"]
}

data "aws_ami" "rocky" {
  most_recent = true
  owners      = ["792107900819"]
  filter {
    name   = "name"
    values = ["Rocky-8-EC2-Base-8.10*"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_launch_template" "app" {
  name                   = "ha-app-lt"
  image_id               = data.aws_ami.rocky.id
  instance_type          = "t3.small"
  key_name               = local.stub.key_name
  vpc_security_group_ids = [local.sg["app"]]

  user_data = base64encode(templatefile("${path.module}/user_data.sh.tftpl", {
    repo_url    = var.repo_url
    repo_branch = var.repo_branch
    db_url      = "postgresql+psycopg://${var.db_user}:${urlencode(var.db_password)}@${var.db_host}:5432/${var.db_name}"
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "ha-app", Role = "app" }
  }
}

resource "aws_autoscaling_group" "app" {
  name                = "ha-app-asg"
  min_size            = 2
  max_size            = 4
  desired_capacity    = 2
  vpc_zone_identifier = local.stub.app_subnet_ids

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version # "$Latest" → 이걸로
  }

  target_group_arns         = [aws_lb_target_group.app.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 600 # 300 → 600

  instance_refresh { # 새로 추가
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }
}

resource "aws_autoscaling_policy" "req" {
  name                   = "ha-req-per-target-100"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ALBRequestCountPerTarget"
      resource_label         = "${aws_lb.app.arn_suffix}/${aws_lb_target_group.app.arn_suffix}"
    }
    target_value = 100
  }
}

resource "aws_autoscaling_policy" "cpu" {
  name                   = "ha-cpu-60"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 60
  }
}

resource "aws_lb_listener_rule" "block_metrics" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 10

  condition {
    path_pattern {
      values = ["/metrics", "/metrics/*"]
    }
  }

  action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      status_code  = "403"
      message_body = "Forbidden"
    }
  }
}

output "alb_dns" {
  value = aws_lb.app.dns_name
}
