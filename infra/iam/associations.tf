resource "aws_eks_pod_identity_association" "workload" {
  for_each = local.workloads

  cluster_name = local.cluster_name

  namespace = each.value.namespace

  service_account = each.value.service_account

  role_arn = aws_iam_role.workload[each.key].arn

  tags = {
    Name = "framefeed-${each.key}-association"
  }
}