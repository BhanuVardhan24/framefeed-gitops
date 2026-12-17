output "cluster_name" {
  value = aws_eks_cluster.main.name
}

output "cluster_arn" {
  value = aws_eks_cluster.main.arn
}

output "cluster_endpoint" {
  value = aws_eks_cluster.main.endpoint
}

output "cluster_version" {
  value = aws_eks_cluster.main.version
}

output "cluster_status" {
  value = aws_eks_cluster.main.status
}

output "cluster_security_group_id" {
  value = aws_eks_cluster.main.vpc_config[0].cluster_security_group_id
}

output "cluster_oidc_issuer" {
  value = aws_eks_cluster.main.identity[0].oidc[0].issuer
}

output "cluster_role_arn" {
  value = aws_iam_role.cluster.arn
}

output "node_group_name" {
  value = aws_eks_node_group.main.node_group_name
}

output "node_group_status" {
  value = aws_eks_node_group.main.status
}

output "node_role_arn" {
  value = aws_iam_role.nodes.arn
}

output "ebs_csi_role_arn" {
  value = aws_iam_role.ebs_csi.arn
}

output "launch_template_id" {
  value = aws_launch_template.nodes.id
}

output "app_client_security_group_id" {
  value = local.app_client_security_group_id
}

output "vpc_id" {
  value = local.vpc_id
}

output "app_subnet_ids" {
  value = local.app_subnet_ids
}

output "addon_versions" {
  value = {
    for name, addon in data.aws_eks_addon_version.compatible :
    name => addon.version
  }
}