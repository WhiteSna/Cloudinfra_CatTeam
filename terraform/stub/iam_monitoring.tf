resource "aws_iam_role" "mon_discovery" {
  name = "catteam-mon-discovery-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = {
    Project = "CatTeam"
    Role    = "monitoring-discovery"
    Owner   = "Infra"
  }
}

resource "aws_iam_role_policy" "mon_discovery" {
  name = "catteam-mon-discovery-policy"
  role = aws_iam_role.mon_discovery.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ec2:DescribeInstances"]
      Resource = "*"

      Condition = {
        StringEquals = {
          "aws:RequestedRegion" = "ap-northeast-2"
        }
      }
    }]
  })
}

resource "aws_iam_instance_profile" "mon_discovery" {
  name = "catteam-mon-discovery-profile"
  role = aws_iam_role.mon_discovery.name

  depends_on = [
    aws_iam_role_policy.mon_discovery
  ]
}
