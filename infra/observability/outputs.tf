output "application_log_group" {
  value = aws_cloudwatch_log_group.application.name
}

output "cloudwatch_dashboard" {
  value = aws_cloudwatch_dashboard.framefeed.dashboard_name
}

output "fluent_bit_role_arn" {
  value = aws_iam_role.fluent_bit.arn
}