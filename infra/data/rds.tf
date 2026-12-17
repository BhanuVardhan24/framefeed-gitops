resource "aws_db_subnet_group" "postgres" {
  name = "${var.project_name}-postgres-subnets"

  description = "FrameFeed private PostgreSQL subnets"

  subnet_ids = local.data_subnet_ids

  tags = {
    Name = "${var.project_name}-postgres-subnets"
  }
}

resource "aws_db_instance" "postgres" {
  identifier = "${var.project_name}-postgres"

  engine         = "postgres"
  engine_version = var.db_engine_version

  instance_class = var.db_instance_class

  allocated_storage = 20
  storage_type      = "gp3"

  storage_encrypted = true

  db_name = var.db_name

  username = var.db_username

  manage_master_user_password = true

  port = 5432

  db_subnet_group_name = aws_db_subnet_group.postgres.name

  vpc_security_group_ids = [
    local.postgres_security_group_id
  ]

  publicly_accessible = false

  multi_az = false

  backup_retention_period = 3

  backup_window = "20:00-20:30"

  maintenance_window = "sun:21:00-sun:21:30"

  copy_tags_to_snapshot = true

  auto_minor_version_upgrade = true

  enabled_cloudwatch_logs_exports = [
    "postgresql",
    "upgrade"
  ]

  deletion_protection = true

  skip_final_snapshot = true

  apply_immediately = true

  tags = {
    Name = "${var.project_name}-postgres"
  }
}