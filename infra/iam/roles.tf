locals {
  workloads = {
    web = {
      namespace       = "framefeed"
      service_account = "framefeed-web"
    }

    photos = {
      namespace       = "framefeed"
      service_account = "framefeed-photos"
    }

    reels = {
      namespace       = "framefeed"
      service_account = "framefeed-reels"
    }

    worker = {
      namespace       = "framefeed"
      service_account = "framefeed-worker"
    }

    bootstrap = {
      namespace       = "framefeed"
      service_account = "framefeed-bootstrap"
    }

    eso = {
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
  }
}

resource "aws_iam_role" "workload" {
  for_each = local.workloads

  name = "framefeed-${each.key}-role"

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
            "aws:RequestTag/eks-cluster-name"           = local.cluster_name
            "aws:RequestTag/kubernetes-namespace"       = each.value.namespace
            "aws:RequestTag/kubernetes-service-account" = each.value.service_account
          }
        }
      }
    ]
  })

  tags = {
    Name     = "framefeed-${each.key}-role"
    Workload = each.key
  }
}