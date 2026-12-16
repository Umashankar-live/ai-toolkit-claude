output "role_arn" {
  description = "ARN to use as role-to-assume in GitHub Actions."
  value       = aws_iam_role.ci.arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider."
  value       = local.provider_arn
}
