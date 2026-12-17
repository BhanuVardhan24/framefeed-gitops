resource "aws_eks_access_entry" "admin" {
  cluster_name = aws_eks_cluster.main.name

  principal_arn = var.admin_principal_arn

  type = "STANDARD"

  tags = {
    Name = "${var.project_name}-cluster-admin"
  }
}

resource "aws_eks_access_policy_association" "admin" {
  cluster_name = aws_eks_cluster.main.name

  principal_arn = aws_eks_access_entry.admin.principal_arn

  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}