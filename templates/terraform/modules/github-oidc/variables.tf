variable "role_name" {
  description = "Name of the IAM role assumed by GitHub Actions."
  type        = string
}

variable "github_org" {
  description = "GitHub organisation (<ORG>)."
  type        = string
}

variable "github_repos" {
  description = "Repositories (<REPO>) allowed to assume the role from main or a GitHub environment."
  type        = list(string)

  validation {
    condition     = length(var.github_repos) > 0
    error_message = "At least one repository is required."
  }
}

variable "ecr_repository_arns" {
  description = "ECR repository ARNs (wildcards allowed) the role may push to."
  type        = list(string)
}

variable "create_oidc_provider" {
  description = "Create the account-wide token.actions.githubusercontent.com provider (false = look up the existing one)."
  type        = bool
  default     = true
}
