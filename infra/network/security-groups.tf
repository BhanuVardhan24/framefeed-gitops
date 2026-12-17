resource "aws_security_group" "app_client" {
  name        = "${var.project_name}-app-client-sg"
  description = "FrameFeed application access to data services"

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-app-client-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "app_client_all" {
  security_group_id = aws_security_group.app_client.id

  description = "Allow outbound application connectivity"

  ip_protocol = "-1"

  cidr_ipv4 = "0.0.0.0/0"
}

resource "aws_security_group" "postgres" {
  name        = "${var.project_name}-postgres-sg"
  description = "FrameFeed PostgreSQL database"

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-postgres-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "postgres_from_app" {
  security_group_id = aws_security_group.postgres.id

  description = "PostgreSQL from FrameFeed application workloads"

  referenced_security_group_id = aws_security_group.app_client.id

  ip_protocol = "tcp"

  from_port = 5432
  to_port   = 5432
}

resource "aws_security_group" "redis" {
  name        = "${var.project_name}-redis-sg"
  description = "FrameFeed Redis cache"

  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-redis-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "redis_from_app" {
  security_group_id = aws_security_group.redis.id

  description = "Redis from FrameFeed application workloads"

  referenced_security_group_id = aws_security_group.app_client.id

  ip_protocol = "tcp"

  from_port = 6379
  to_port   = 6379
}