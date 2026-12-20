resource "aws_cloudwatch_log_group" "application" {
  name = "/framefeed/production/application"

  retention_in_days = 7
}

resource "aws_iam_role" "fluent_bit" {
  name = "framefeed-fluent-bit-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "pods.eks.amazonaws.com"
        }

        Action = [
          "sts:AssumeRole",
          "sts:TagSession"
        ]

        Condition = {
          StringEquals = {
            "aws:RequestTag/eks-cluster-name"           = "framefeed-mumbai"
            "aws:RequestTag/kubernetes-namespace"       = "monitoring"
            "aws:RequestTag/kubernetes-service-account" = "framefeed-fluent-bit"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "fluent_bit" {
  name = "framefeed-cloudwatch-log-writer"

  role = aws_iam_role.fluent_bit.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "logs:CreateLogStream",
          "logs:DescribeLogStreams",
          "logs:PutLogEvents"
        ]

        Resource = [
          aws_cloudwatch_log_group.application.arn,
          "${aws_cloudwatch_log_group.application.arn}:*"
        ]
      }
    ]
  })
}

resource "aws_eks_pod_identity_association" "fluent_bit" {
  cluster_name = "framefeed-mumbai"

  namespace = "monitoring"

  service_account = "framefeed-fluent-bit"

  role_arn = aws_iam_role.fluent_bit.arn

  depends_on = [
    aws_iam_role_policy.fluent_bit
  ]
}