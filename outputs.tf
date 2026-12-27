output "homepage_ci_role" {
  description = "Role assumable by the homepage github runner"
  value       = aws_iam_role.homepage.arn
  sensitive   = false
}
