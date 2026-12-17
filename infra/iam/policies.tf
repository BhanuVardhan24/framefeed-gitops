resource "aws_iam_role_policy" "web" {
  name = "framefeed-web-permissions"

  role = aws_iam_role.workload["web"].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "s3:GetObject"
        ]

        Resource = [
          "${local.derived_bucket_arn}/published/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "media_services" {
  for_each = toset([
    "photos",
    "reels"
  ])

  name = "framefeed-${each.key}-permissions"

  role = aws_iam_role.workload[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "RawMediaUploads"
        Effect = "Allow"

        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]

        Resource = [
          "${local.raw_bucket_arn}/raw/*"
        ]
      },
      {
        Sid    = "ProcessedMediaDownloads"
        Effect = "Allow"

        Action = [
          "s3:GetObject"
        ]

        Resource = [
          "${local.derived_bucket_arn}/published/*"
        ]
      },
      {
        Sid    = "RetryMediaProcessing"
        Effect = "Allow"

        Action = [
          "sqs:SendMessage"
        ]

        Resource = local.queue_arn
      }
    ]
  })
}

resource "aws_iam_role_policy" "worker" {
  name = "framefeed-worker-permissions"

  role = aws_iam_role.workload["worker"].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ReadRawMedia"
        Effect = "Allow"

        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]

        Resource = [
          "${local.raw_bucket_arn}/raw/*"
        ]
      },
      {
        Sid    = "WriteProcessedMedia"
        Effect = "Allow"

        Action = [
          "s3:PutObject",
          "s3:AbortMultipartUpload"
        ]

        Resource = [
          "${local.derived_bucket_arn}/published/*"
        ]
      },
      {
        Sid    = "ConsumeMediaMessages"
        Effect = "Allow"

        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:ChangeMessageVisibility",
          "sqs:GetQueueAttributes"
        ]

        Resource = local.queue_arn
      },
      {
        Sid    = "CoordinateMediaProcessing"
        Effect = "Allow"

        Action = [
          "dynamodb:GetItem",
          "dynamodb:UpdateItem",
          "dynamodb:DescribeTable"
        ]

        Resource = local.table_arn
      }
    ]
  })
}

resource "aws_iam_role_policy" "bootstrap" {
  name = "framefeed-bootstrap-permissions"

  role = aws_iam_role.workload["bootstrap"].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]

        Resource = [
          local.master_secret_arn,
          local.runtime_secret_arn
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "eso" {
  name = "framefeed-eso-permissions"

  role = aws_iam_role.workload["eso"].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret",
          "secretsmanager:ListSecretVersionIds"
        ]

        Resource = [
          local.runtime_secret_arn
        ]
      }
    ]
  })
}