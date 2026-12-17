resource "aws_secretsmanager_secret" "runtime" {
  name = "${var.project_name}/v1/runtime"

  description = "FrameFeed V1 runtime configuration"

  recovery_window_in_days = 7

  tags = {
    Name = "${var.project_name}-runtime"
  }
}