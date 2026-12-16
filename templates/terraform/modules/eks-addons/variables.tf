variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "oidc_provider_arn" {
  description = "EKS cluster OIDC provider ARN (IRSA)."
  type        = string
}

variable "region" {
  description = "AWS region."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID (AWS Load Balancer Controller)."
  type        = string
}

variable "secrets_name_prefix" {
  description = "Secrets Manager / SSM name prefix External Secrets may read, e.g. <PROJECT>/<env>/."
  type        = string
}

variable "create_secret_store" {
  description = "Create the aws-secrets-manager ClusterSecretStore (requires ESO CRDs: second apply)."
  type        = bool
  default     = false
}

# Pinned chart versions: bump deliberately and test in dev first.
variable "lbc_chart_version" {
  description = "aws-load-balancer-controller chart version."
  type        = string
  default     = "1.13.0"
}

variable "argocd_chart_version" {
  description = "argo-cd chart version."
  type        = string
  default     = "8.0.0"
}

variable "external_secrets_chart_version" {
  description = "external-secrets chart version (0.17+ serves external-secrets.io/v1)."
  type        = string
  default     = "0.17.0"
}
