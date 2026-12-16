output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS API endpoint."
  value       = module.eks.cluster_endpoint
}

output "configure_kubectl" {
  description = "Command to update kubeconfig."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "ecr_repository_urls" {
  description = "Map of service => ECR repository URL."
  value       = { for k, r in aws_ecr_repository.service : k => r.repository_url }
}

output "service_role_arns" {
  description = "Map of service => workload IAM role ARN (set serviceAccount.roleArn in values-<env>.yaml for IRSA)."
  value       = { for k, m in module.service_irsa : k => m.role_arn }
}

output "github_ci_role_arn" {
  description = "IAM role assumed by GitHub Actions via OIDC."
  value       = try(module.github_oidc[0].role_arn, null)
}
