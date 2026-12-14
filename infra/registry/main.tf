resource "aws_ecr_repository" "app" {
  name = var.repository_name

  image_tag_mutability = "IMMUTABLE"

  force_delete = false

  encryption_configuration {
    encryption_type = "AES256"
  }

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = var.repository_name
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1

        description = "Retain the most recent FrameFeed images"

        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.image_retention_count
        }

        action = {
          type = "expire"
        }
      }
    ]
  })
}