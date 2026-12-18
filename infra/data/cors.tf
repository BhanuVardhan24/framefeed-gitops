variable "application_origin" {
  description = "FrameFeed browser origin"
  type        = string

  validation {
    condition = can(
      regex(
        "^http://[a-zA-Z0-9.-]+\\.elb\\.amazonaws\\.com$",
        var.application_origin
      )
    )

    error_message = "Provide the HTTP ALB origin without a trailing slash."
  }
}

resource "aws_s3_bucket_cors_configuration" "raw" {
  bucket = aws_s3_bucket.media["raw"].id

  cors_rule {
    id = "framefeed-browser-uploads"

    allowed_headers = [
      "*"
    ]

    allowed_methods = [
      "POST"
    ]

    allowed_origins = [
      var.application_origin
    ]

    expose_headers = [
      "ETag",
      "x-amz-version-id"
    ]

    max_age_seconds = 3600
  }
}

resource "aws_s3_bucket_cors_configuration" "derived" {
  bucket = aws_s3_bucket.media["derived"].id

  cors_rule {
    id = "framefeed-browser-downloads"

    allowed_headers = [
      "*"
    ]

    allowed_methods = [
      "GET",
      "HEAD"
    ]

    allowed_origins = [
      var.application_origin
    ]

    expose_headers = [
      "ETag",
      "Content-Length",
      "Content-Range",
      "Accept-Ranges"
    ]

    max_age_seconds = 3600
  }
}