# enable_https = false 면 아래 전부 안 만들어짐 (count = 0)

data "aws_route53_zone" "main" {
  count        = var.enable_https ? 1 : 0
  name         = var.domain
  private_zone = false
}

# ① ACM 인증서 신청
resource "aws_acm_certificate" "app" {
  count             = var.enable_https ? 1 : 0
  domain_name       = var.domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# ② 주인 확인용 레코드
resource "aws_route53_record" "cert" {
  for_each = {
    for o in flatten(aws_acm_certificate.app[*].domain_validation_options) :
    o.domain_name => o
  }

  zone_id         = data.aws_route53_zone.main[0].zone_id
  name            = each.value.resource_record_name
  type            = each.value.resource_record_type
  records         = [each.value.resource_record_value]
  ttl             = 60
  allow_overwrite = true
}

# ② 검증 끝날 때까지 대기
resource "aws_acm_certificate_validation" "app" {
  count                   = var.enable_https ? 1 : 0
  certificate_arn         = aws_acm_certificate.app[0].arn
  validation_record_fqdns = [for r in aws_route53_record.cert : r.fqdn]
}

# ③ 443 리스너
resource "aws_lb_listener" "https" {
  count             = var.enable_https ? 1 : 0
  load_balancer_arn = aws_lb.app.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.app[0].certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# ③ 443 에도 /metrics 차단
resource "aws_lb_listener_rule" "block_metrics_https" {
  count        = var.enable_https ? 1 : 0
  listener_arn = aws_lb_listener.https[0].arn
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

# ③ alb SG 443 허용
resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  count             = var.enable_https ? 1 : 0
  security_group_id = local.sg["alb"]
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

# ④ 도메인 → ALB
resource "aws_route53_record" "app" {
  count   = var.enable_https ? 1 : 0
  zone_id = data.aws_route53_zone.main[0].zone_id
  name    = var.domain
  type    = "A"

  alias {
    name                   = aws_lb.app.dns_name
    zone_id                = aws_lb.app.zone_id
    evaluate_target_health = true
  }
}

output "url" {
  value = var.enable_https ? "https://${var.domain}" : "http://${aws_lb.app.dns_name}"
}