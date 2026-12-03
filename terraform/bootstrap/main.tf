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

variable "domain" { 
    type    = string
}

resource "aws_route53_zone" "this" {
    name = var.domain
    lifecycle {
        prevent_destroy = true
    }
}

output "name_servers" {
    value = aws_route53_zone.this.name_servers
}