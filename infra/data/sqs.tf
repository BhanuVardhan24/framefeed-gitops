resource "aws_sqs_queue" "media_dlq" {
  name = "${var.project_name}-media-dlq"

  message_retention_seconds = 1209600

  sqs_managed_sse_enabled = true

  tags = {
    Name = "${var.project_name}-media-dlq"
  }
}

resource "aws_sqs_queue" "media" {
  name = "${var.project_name}-media-processing"

  visibility_timeout_seconds = var.media_queue_visibility_timeout

  message_retention_seconds = 345600

  receive_wait_time_seconds = 20

  sqs_managed_sse_enabled = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.media_dlq.arn

    maxReceiveCount = var.media_max_receive_count
  })

  tags = {
    Name = "${var.project_name}-media-processing"
  }
}

resource "aws_sqs_queue_redrive_allow_policy" "media_dlq" {
  queue_url = aws_sqs_queue.media_dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"

    sourceQueueArns = [
      aws_sqs_queue.media.arn
    ]
  })
}