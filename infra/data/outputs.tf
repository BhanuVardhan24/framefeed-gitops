output "postgres_identifier" {
  value = aws_db_instance.postgres.identifier
}

output "postgres_address" {
  value = aws_db_instance.postgres.address
}

output "postgres_port" {
  value = aws_db_instance.postgres.port
}

output "postgres_database" {
  value = aws_db_instance.postgres.db_name
}

output "postgres_master_secret_arn" {
  value = aws_db_instance.postgres.master_user_secret[0].secret_arn
}

output "redis_replication_group_id" {
  value = aws_elasticache_replication_group.redis.replication_group_id
}

output "redis_primary_endpoint" {
  value = aws_elasticache_replication_group.redis.primary_endpoint_address
}

output "redis_port" {
  value = aws_elasticache_replication_group.redis.port
}

output "raw_bucket_name" {
  value = aws_s3_bucket.media["raw"].bucket
}

output "raw_bucket_arn" {
  value = aws_s3_bucket.media["raw"].arn
}

output "derived_bucket_name" {
  value = aws_s3_bucket.media["derived"].bucket
}

output "derived_bucket_arn" {
  value = aws_s3_bucket.media["derived"].arn
}

output "upload_table_name" {
  value = aws_dynamodb_table.uploads.name
}

output "upload_table_arn" {
  value = aws_dynamodb_table.uploads.arn
}

output "media_queue_url" {
  value = aws_sqs_queue.media.url
}

output "media_queue_arn" {
  value = aws_sqs_queue.media.arn
}

output "media_dlq_url" {
  value = aws_sqs_queue.media_dlq.url
}

output "media_dlq_arn" {
  value = aws_sqs_queue.media_dlq.arn
}

output "runtime_secret_arn" {
  value = aws_secretsmanager_secret.runtime.arn
}

output "runtime_secret_name" {
  value = aws_secretsmanager_secret.runtime.name
}

output "redis_auth_token" {
  value     = random_password.redis.result
  sensitive = true
}