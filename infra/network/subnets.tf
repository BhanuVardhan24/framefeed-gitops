resource "aws_subnet" "public" {
  for_each = var.subnets

  vpc_id = aws_vpc.main.id

  availability_zone = each.value.az

  cidr_block = each.value.public_cidr

  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-public-${each.key}"

    Tier = "public"

    "kubernetes.io/role/elb" = "1"

    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  }
}

resource "aws_subnet" "app" {
  for_each = var.subnets

  vpc_id = aws_vpc.main.id

  availability_zone = each.value.az

  cidr_block = each.value.app_cidr

  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-app-${each.key}"

    Tier = "application"

    "kubernetes.io/role/internal-elb" = "1"

    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  }
}

resource "aws_subnet" "data" {
  for_each = var.subnets

  vpc_id = aws_vpc.main.id

  availability_zone = each.value.az

  cidr_block = each.value.data_cidr

  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-data-${each.key}"

    Tier = "database"
  }
}