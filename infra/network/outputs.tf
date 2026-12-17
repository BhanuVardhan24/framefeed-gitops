output "vpc_id" {
  description = "FrameFeed VPC ID"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "FrameFeed VPC CIDR"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs"

  value = [
    for subnet in aws_subnet.public : subnet.id
  ]
}

output "app_subnet_ids" {
  description = "Private EKS application subnet IDs"

  value = [
    for subnet in aws_subnet.app : subnet.id
  ]
}

output "data_subnet_ids" {
  description = "Private database subnet IDs"

  value = [
    for subnet in aws_subnet.data : subnet.id
  ]
}

output "internet_gateway_id" {
  description = "Internet gateway ID"
  value       = aws_internet_gateway.main.id
}

output "nat_gateway_id" {
  description = "NAT gateway ID"
  value       = aws_nat_gateway.main.id
}

output "nat_public_ip" {
  description = "NAT gateway public IP"
  value       = aws_eip.nat.public_ip
}

output "nat_eip_allocation_id" {
  description = "NAT Elastic IP allocation ID"
  value       = aws_eip.nat.id
}

output "public_route_table_id" {
  value = aws_route_table.public.id
}

output "app_route_table_id" {
  value = aws_route_table.app.id
}

output "data_route_table_id" {
  value = aws_route_table.data.id
}

output "s3_endpoint_id" {
  value = aws_vpc_endpoint.s3.id
}

output "dynamodb_endpoint_id" {
  value = aws_vpc_endpoint.dynamodb.id
}

output "app_client_security_group_id" {
  value = aws_security_group.app_client.id
}

output "postgres_security_group_id" {
  value = aws_security_group.postgres.id
}

output "redis_security_group_id" {
  value = aws_security_group.redis.id
}

output "availability_zones" {
  value = [
    for subnet in var.subnets : subnet.az
  ]
}