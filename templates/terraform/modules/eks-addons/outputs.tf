output "lbc_role_arn" {
  description = "AWS Load Balancer Controller IRSA role ARN."
  value       = module.lbc_irsa.iam_role_arn
}

output "external_secrets_role_arn" {
  description = "External Secrets Operator IRSA role ARN."
  value       = module.eso_irsa.iam_role_arn
}

output "argocd_namespace" {
  description = "Namespace where Argo CD runs (apply templates/argocd/*.yaml here)."
  value       = helm_release.argocd.namespace
}
