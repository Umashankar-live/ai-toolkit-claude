variable "project" {
  description = "Project name (lowercase, kebab-case). Prefix for ECR repos, namespaces and IAM roles."
  type        = string
}

variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "qa", "stg", "prd"], var.environment)
    error_message = "environment must be one of dev, qa, stg, prd."
  }
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "VPC CIDR. Use a distinct range per environment."
  type        = string
  default     = "10.10.0.0/16"
}

variable "single_nat_gateway" {
  description = "One NAT gateway (cheaper, not AZ-resilient). Set false for stg/prd."
  type        = bool
  default     = true
}

variable "cluster_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.33"
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "CIDRs allowed to reach the public EKS API endpoint."
  type        = list(string)
}

variable "cluster_admin_role_arns" {
  description = "Map of name => IAM role ARN granted cluster admin through EKS access entries."
  type        = map(string)
  default     = {}
}

variable "node_instance_types" {
  description = "Managed node group instance types."
  type        = list(string)
  default     = ["m6i.large"]
}

variable "node_min_size" {
  description = "Managed node group minimum size."
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "Managed node group maximum size."
  type        = number
  default     = 4
}

variable "node_desired_size" {
  description = "Managed node group desired size."
  type        = number
  default     = 2
}

variable "services" {
  description = "Deployable services. Each gets an ECR repo <project>/<service> and a workload IAM role."
  type        = list(string)
}

variable "create_ecr_repositories" {
  description = "Create ECR repositories in this stack. ECR is shared by all environments: true in exactly one stack."
  type        = bool
  default     = true
}

variable "ecr_keep_images" {
  description = "Number of images kept per ECR repository."
  type        = number
  default     = 100
}

variable "workload_identity_mode" {
  description = "How pods get AWS credentials: irsa (ServiceAccount annotation) or pod_identity (EKS Pod Identity association)."
  type        = string
  default     = "irsa"
}

variable "service_policy_json" {
  description = "Map of service => IAM policy JSON for its workload role. Services without an entry get a role with no permissions."
  type        = map(string)
  default     = {}
}

variable "create_github_oidc" {
  description = "Create the GitHub Actions OIDC provider and CI role. The provider is account-wide: true in one stack per account."
  type        = bool
  default     = true
}

variable "github_org" {
  description = "GitHub organisation that owns the application repositories."
  type        = string
  default     = ""
}

variable "github_repos" {
  description = "Application repositories allowed to assume the CI role."
  type        = list(string)
  default     = []
}

variable "create_cluster_secret_store" {
  description = "Create the External Secrets ClusterSecretStore. Needs the ESO CRDs, so enable on the second apply."
  type        = bool
  default     = false
}
