resource "aws_launch_template" "nodes" {
  name_prefix = "${var.project_name}-eks-workers-"

  description = "FrameFeed EKS managed worker configuration"

  update_default_version = true

  vpc_security_group_ids = [
    aws_eks_cluster.main.vpc_config[0].cluster_security_group_id,
    local.app_client_security_group_id
  ]

  metadata_options {
    http_endpoint = "enabled"

    http_tokens = "required"

    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size = var.node_disk_size

      volume_type = "gp3"

      encrypted = true

      delete_on_termination = true
    }
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name        = "${var.project_name}-eks-worker"
      Project     = "FrameFeed"
      Environment = "production"
      ManagedBy   = "Terraform"
    }
  }

  tag_specifications {
    resource_type = "volume"

    tags = {
      Name      = "${var.project_name}-eks-worker-disk"
      Project   = "FrameFeed"
      ManagedBy = "Terraform"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_eks_node_group" "main" {
  cluster_name = aws_eks_cluster.main.name

  node_group_name = "${var.project_name}-workers"

  node_role_arn = aws_iam_role.nodes.arn

  subnet_ids = local.app_subnet_ids

  version = var.cluster_version

  ami_type = "AL2023_x86_64_STANDARD"

  capacity_type = "ON_DEMAND"

  instance_types = var.node_instance_types

  scaling_config {
    min_size     = var.node_min_size
    desired_size = var.node_desired_size
    max_size     = var.node_max_size
  }

  update_config {
    max_unavailable = 1
  }

  launch_template {
    id = aws_launch_template.nodes.id

    version = tostring(aws_launch_template.nodes.latest_version)
  }

  labels = {
    workload    = "general"
    environment = "production"
    project     = "framefeed"
  }

  depends_on = [
    aws_iam_role_policy_attachment.nodes,
    aws_eks_addon.vpc_cni,
    aws_eks_addon.kube_proxy
  ]

  tags = {
    Name = "${var.project_name}-workers"
  }
}