resource "aws_elasticache_subnet_group" "redis" {
  name = "${var.project_name}-redis-subnets"

  description = "FrameFeed private Redis subnets"

  subnet_ids = local.data_subnet_ids
}

resource "random_password" "redis" {
  length  = 40
  special = false
}

resource "aws_elasticache_replication_group" "redis" {
  replication_group_id = "${var.project_name}-redis"

  description = "FrameFeed timeline cache"

  engine         = "redis"
  engine_version = var.redis_engine_version

  node_type = var.redis_node_type

  port = 6379

  num_cache_clusters = 1

  preferred_cache_cluster_azs = [
    "ap-south-1a"
  ]

  automatic_failover_enabled = false

  multi_az_enabled = false

  at_rest_encryption_enabled = true

  transit_encryption_enabled = true

  auth_token = random_password.redis.result

  subnet_group_name = aws_elasticache_subnet_group.redis.name

  security_group_ids = [
    local.redis_security_group_id
  ]

  parameter_group_name = "default.redis7"

  snapshot_retention_limit = 0

  auto_minor_version_upgrade = true

  apply_immediately = true

  tags = {
    Name = "${var.project_name}-redis"
  }
}