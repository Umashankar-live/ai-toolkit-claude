variable "name" {
  description = "IAM role name, e.g. <PROJECT>-<env>-<SERVICE>."
  type        = string
}

variable "mode" {
  description = "irsa or pod_identity."
  type        = string
  default     = "irsa"

  validation {
    condition     = contains(["irsa", "pod_identity"], var.mode)
    error_message = "mode must be irsa or pod_identity."
  }
}

variable "oidc_provider_arn" {
  description = "EKS cluster OIDC provider ARN (module.eks.oidc_provider_arn). Used when mode = irsa."
  type        = string
  default     = ""
}

variable "cluster_name" {
  description = "EKS cluster name. Used when mode = pod_identity."
  type        = string
  default     = ""
}

variable "namespace" {
  description = "Kubernetes namespace of the ServiceAccount (<PROJECT>-<env>)."
  type        = string
}

variable "service_account" {
  description = "Kubernetes ServiceAccount name (the Helm release / <SERVICE>)."
  type        = string
}

variable "policy_json" {
  description = "Inline IAM policy JSON (least privilege). null = no inline policy."
  type        = string
  default     = null
}

variable "policy_arns" {
  description = "Managed policy ARNs to attach."
  type        = list(string)
  default     = []
}
