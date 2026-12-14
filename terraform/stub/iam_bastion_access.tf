variable "sanghoon_trusted_principal_arn" {
  description = "Trusted external IAM user ARN for Bastion administration"
  type        = string
}

resource "aws_iam_role" "sanghoon_bastion_access" {
  name                 = "catteam-sanghoon-bastion-role"
  description          = "Cross-account EICE access for CatTeam leader"
  max_session_duration = 3600

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        AWS = var.sanghoon_trusted_principal_arn
      }
      Action = "sts:AssumeRole"
      Condition = {
        Bool = {
          "aws:MultiFactorAuthPresent" = "true"
        }
      }
    }]
  })

  tags = {
    Project = "CatTeam"
    Role    = "bastion-access"
    Owner   = "Infra"
  }
}

resource "aws_iam_role_policy" "sanghoon_bastion_access" {
  name = "catteam-sanghoon-eice-policy"
  role = aws_iam_role.sanghoon_bastion_access.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "AllowDescribeEICE"
      Effect   = "Allow"
      Action   = "ec2:DescribeInstanceConnectEndpoints"
      Resource = "*"
      Condition = {
        StringEquals = {
          "aws:RequestedRegion" = "ap-northeast-2"
        }
      }
      }, {
      Sid      = "AllowRestrictedBastionTunnel"
      Effect   = "Allow"
      Action   = "ec2-instance-connect:OpenTunnel"
      Resource = aws_ec2_instance_connect_endpoint.bastion_recovery.arn

      Condition = {
        NumericEquals = {
          "ec2-instance-connect:remotePort" = 22
        }

        IpAddress = {
          "ec2-instance-connect:privateIpAddress" = [
            "${aws_instance.bastion_ec2.private_ip}/32",
            "${aws_instance.bastion_standby.private_ip}/32"
          ]
        }

        NumericLessThanEquals = {
          "ec2-instance-connect:maxTunnelDuration" = 3600
        }
      }
    }]
  })
}
