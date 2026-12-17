# ----------------------------------------
# Discover compatible add-on versions
# ----------------------------------------

locals {
  addon_names = toset([
    "vpc-cni",
    "kube-proxy",
    "coredns",
    "eks-pod-identity-agent",
    "aws-ebs-csi-driver"
  ])
}

data "aws_eks_addon_version" "compatible" {
  for_each = local.addon_names

  addon_name = each.value

  kubernetes_version = var.cluster_version

  most_recent = true
}

# ----------------------------------------
# VPC CNI
# ----------------------------------------

resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.main.name

  addon_name = "vpc-cni"

  addon_version = data.aws_eks_addon_version.compatible["vpc-cni"].version

  resolve_conflicts_on_create = "OVERWRITE"

  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_iam_role_policy_attachment.nodes
  ]
}

# ----------------------------------------
# Kube Proxy
# ----------------------------------------

resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.main.name

  addon_name = "kube-proxy"

  addon_version = data.aws_eks_addon_version.compatible["kube-proxy"].version

  resolve_conflicts_on_create = "OVERWRITE"

  resolve_conflicts_on_update = "PRESERVE"
}

# ----------------------------------------
# CoreDNS
# ----------------------------------------

resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.main.name

  addon_name = "coredns"

  addon_version = data.aws_eks_addon_version.compatible["coredns"].version

  resolve_conflicts_on_create = "OVERWRITE"

  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_eks_node_group.main
  ]
}

# ----------------------------------------
# EKS Pod Identity Agent
# ----------------------------------------

resource "aws_eks_addon" "pod_identity" {
  cluster_name = aws_eks_cluster.main.name

  addon_name = "eks-pod-identity-agent"

  addon_version = data.aws_eks_addon_version.compatible["eks-pod-identity-agent"].version

  resolve_conflicts_on_create = "OVERWRITE"

  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_eks_node_group.main
  ]
}

# ----------------------------------------
# EBS CSI Driver
# ----------------------------------------

resource "aws_eks_addon" "ebs_csi" {
  cluster_name = aws_eks_cluster.main.name

  addon_name = "aws-ebs-csi-driver"

  addon_version = data.aws_eks_addon_version.compatible["aws-ebs-csi-driver"].version

  resolve_conflicts_on_create = "OVERWRITE"

  resolve_conflicts_on_update = "PRESERVE"

  pod_identity_association {
    role_arn = aws_iam_role.ebs_csi.arn

    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [
    aws_eks_addon.pod_identity,
    aws_eks_addon.coredns,
    aws_iam_role_policy_attachment.ebs_csi
  ]
}