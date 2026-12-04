# DB EC2 전용 S3 백업 IAM Role
resource "aws_iam_role" "db_backup" {
  name = "catteam-db-backup-role"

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
    Role    = "db-backup"
    Owner   = "Infra"
  }
}

# S3 백업 전용 최소 권한 정책
resource "aws_iam_role_policy" "db_backup" {
  name = "catteam-db-backup-policy"
  role = aws_iam_role.db_backup.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid      = "GetBackupBucketLocation"
        Effect   = "Allow"
        Action   = "s3:GetBucketLocation"
        Resource = aws_s3_bucket.backup.arn
      },
      {
        Sid      = "ListBackupPrefix"
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = aws_s3_bucket.backup.arn

        Condition = {
          StringLike = {
            "s3:prefix" = [
              "postgresql/",
              "postgresql/*"
            ]
          }
        }
      },
      {
        Sid    = "UploadAndRestoreBackup"
        Effect = "Allow"

        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts"
        ]

        Resource = "${aws_s3_bucket.backup.arn}/postgresql/*"
      }
    ]
  })
}

# DB EC2와 IAM Role 연결
resource "aws_iam_instance_profile" "db_backup" {
  name = "catteam-db-backup-profile"
  role = aws_iam_role.db_backup.name

  depends_on = [
    aws_iam_role_policy.db_backup
  ]
}
