data "aws_iam_policy_document" "s3_to_sqs" {
  statement {
    sid = "AllowFrameFeedRawBucketNotifications"

    effect = "Allow"

    principals {
      type = "Service"

      identifiers = [
        "s3.amazonaws.com"
      ]
    }

    actions = [
      "sqs:SendMessage"
    ]

    resources = [
      aws_sqs_queue.media.arn
    ]

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"

      values = [
        aws_s3_bucket.media["raw"].arn
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"

      values = [
        var.aws_account_id
      ]
    }
  }
}

resource "aws_sqs_queue_policy" "media" {
  queue_url = aws_sqs_queue.media.id

  policy = data.aws_iam_policy_document.s3_to_sqs.json
}

resource "aws_s3_bucket_notification" "raw_uploads" {
  bucket = aws_s3_bucket.media["raw"].id

  queue {
    id = "framefeed-raw-media-created"

    queue_arn = aws_sqs_queue.media.arn

    events = [
      "s3:ObjectCreated:*"
    ]

    filter_prefix = "raw/"
  }

  depends_on = [
    aws_sqs_queue_policy.media,
    aws_s3_bucket_versioning.media
  ]
}