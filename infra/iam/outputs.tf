output "workload_role_arns" {
  description = "FrameFeed workload IAM roles"

  value = {
    for name, role in aws_iam_role.workload :
    name => role.arn
  }
}

output "pod_identity_associations" {
  description = "EKS Pod Identity associations"

  value = {
    for name, association in aws_eks_pod_identity_association.workload :
    name => association.association_id
  }
}