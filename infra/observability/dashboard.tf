data "aws_lb" "framefeed" {
  name = "framefeed-production"
}

data "aws_elasticache_replication_group" "redis" {
  replication_group_id = "framefeed-redis"
}

locals {
  dashboard_metrics = [
    {
      title  = "ALB Request Count"
      ns     = "AWS/ApplicationELB"
      metric = "RequestCount"
      dim    = "LoadBalancer"
      value  = data.aws_lb.framefeed.arn_suffix
      stat   = "Sum"
    },
    {
      title  = "ALB Target Response Time P95"
      ns     = "AWS/ApplicationELB"
      metric = "TargetResponseTime"
      dim    = "LoadBalancer"
      value  = data.aws_lb.framefeed.arn_suffix
      stat   = "p95"
    },
    {
      title  = "ALB Target HTTP 5XX"
      ns     = "AWS/ApplicationELB"
      metric = "HTTPCode_Target_5XX_Count"
      dim    = "LoadBalancer"
      value  = data.aws_lb.framefeed.arn_suffix
      stat   = "Sum"
    },
    {
      title  = "ALB Generated HTTP 5XX"
      ns     = "AWS/ApplicationELB"
      metric = "HTTPCode_ELB_5XX_Count"
      dim    = "LoadBalancer"
      value  = data.aws_lb.framefeed.arn_suffix
      stat   = "Sum"
    },
    {
      title  = "RDS CPU Utilization"
      ns     = "AWS/RDS"
      metric = "CPUUtilization"
      dim    = "DBInstanceIdentifier"
      value  = "framefeed-postgres"
      stat   = "Average"
    },
    {
      title  = "RDS Database Connections"
      ns     = "AWS/RDS"
      metric = "DatabaseConnections"
      dim    = "DBInstanceIdentifier"
      value  = "framefeed-postgres"
      stat   = "Maximum"
    },
    {
      title  = "RDS Freeable Memory"
      ns     = "AWS/RDS"
      metric = "FreeableMemory"
      dim    = "DBInstanceIdentifier"
      value  = "framefeed-postgres"
      stat   = "Minimum"
    },
    {
      title  = "RDS Free Storage Space"
      ns     = "AWS/RDS"
      metric = "FreeStorageSpace"
      dim    = "DBInstanceIdentifier"
      value  = "framefeed-postgres"
      stat   = "Minimum"
    },
    {
      title  = "Redis Cache Hits"
      ns     = "AWS/ElastiCache"
      metric = "CacheHits"
      dim    = "CacheClusterId"
      value  = "framefeed-redis-001"
      stat   = "Sum"
    },
    {
      title  = "Redis Cache Misses"
      ns     = "AWS/ElastiCache"
      metric = "CacheMisses"
      dim    = "CacheClusterId"
      value  = "framefeed-redis-001"
      stat   = "Sum"
    },
    {
      title  = "Redis Current Connections"
      ns     = "AWS/ElastiCache"
      metric = "CurrConnections"
      dim    = "CacheClusterId"
      value  = "framefeed-redis-001"
      stat   = "Average"
    },
    {
      title  = "Redis Engine CPU"
      ns     = "AWS/ElastiCache"
      metric = "EngineCPUUtilization"
      dim    = "CacheClusterId"
      value  = "framefeed-redis-001"
      stat   = "Average"
    },
    {
      title  = "SQS Queue Depth"
      ns     = "AWS/SQS"
      metric = "ApproximateNumberOfMessagesVisible"
      dim    = "QueueName"
      value  = "framefeed-media-processing"
      stat   = "Maximum"
    },
    {
      title  = "SQS Oldest Message Age"
      ns     = "AWS/SQS"
      metric = "ApproximateAgeOfOldestMessage"
      dim    = "QueueName"
      value  = "framefeed-media-processing"
      stat   = "Maximum"
    },
    {
      title  = "SQS In Flight Messages"
      ns     = "AWS/SQS"
      metric = "ApproximateNumberOfMessagesNotVisible"
      dim    = "QueueName"
      value  = "framefeed-media-processing"
      stat   = "Maximum"
    },
    {
      title  = "DLQ Messages"
      ns     = "AWS/SQS"
      metric = "ApproximateNumberOfMessagesVisible"
      dim    = "QueueName"
      value  = "framefeed-media-dlq"
      stat   = "Maximum"
    },
    {
      title  = "DynamoDB Reads"
      ns     = "AWS/DynamoDB"
      metric = "ConsumedReadCapacityUnits"
      dim    = "TableName"
      value  = "framefeed-uploads"
      stat   = "Sum"
    },
    {
      title  = "DynamoDB Writes"
      ns     = "AWS/DynamoDB"
      metric = "ConsumedWriteCapacityUnits"
      dim    = "TableName"
      value  = "framefeed-uploads"
      stat   = "Sum"
    },
    {
      title  = "DynamoDB Read Throttling"
      ns     = "AWS/DynamoDB"
      metric = "ReadThrottleEvents"
      dim    = "TableName"
      value  = "framefeed-uploads"
      stat   = "Sum"
    },
    {
      title  = "DynamoDB Write Throttling"
      ns     = "AWS/DynamoDB"
      metric = "WriteThrottleEvents"
      dim    = "TableName"
      value  = "framefeed-uploads"
      stat   = "Sum"
    }
  ]
}

resource "aws_cloudwatch_dashboard" "framefeed" {
  dashboard_name = "FrameFeed-Production"

  dashboard_body = jsonencode({
    widgets = [
      for index, item in local.dashboard_metrics :
      {
        type   = "metric"
        x      = (index % 2) * 12
        y      = floor(index / 2) * 6
        width  = 12
        height = 6

        properties = {
          title   = item.title
          region  = "ap-south-1"
          view    = "timeSeries"
          stacked = false
          period  = 60
          stat    = item.stat

          metrics = [
            concat(
              [
                item.ns,
                item.metric,
                item.dim,
                item.value
              ],
              item.ns == "AWS/ElastiCache"
              ? ["CacheNodeId", "0001"]
              : []
            )
          ]
        }
      }
    ]
  })
}