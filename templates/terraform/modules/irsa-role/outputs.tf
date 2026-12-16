output "role_arn" {
  description = "Workload role ARN (serviceAccount.roleArn for IRSA)."
  value       = aws_iam_role.this.arn
}

output "role_name" {
  description = "Workload role name."
  value       = aws_iam_role.this.name
}
