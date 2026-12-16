variable "name" {
  description = "Pipeline name, e.g. <PROJECT>-<SERVICE>."
  type        = string
}

variable "service" {
  description = "Service name (<SERVICE>); chart folder deploy/helm/<SERVICE> in the GitOps repo."
  type        = string
}

variable "repository_id" {
  description = "Source repository as <ORG>/<REPO>."
  type        = string
}

variable "branch" {
  description = "Branch that triggers the pipeline."
  type        = string
  default     = "main"
}

variable "connection_provider_type" {
  description = "CodeStar connection provider: GitHub, GitHubEnterpriseServer, Bitbucket or GitLab."
  type        = string
  default     = "GitHub"
}

variable "build_buildspec" {
  description = "Buildspec path in the app repo: buildspec-java.yml or buildspec-react.yml."
  type        = string
  default     = "buildspec-java.yml"
}

variable "codebuild_image" {
  description = "CodeBuild managed image."
  type        = string
  default     = "aws/codebuild/amazonlinux-x86_64-standard:5.0"
}

variable "build_compute_type" {
  description = "CodeBuild compute type for the build project."
  type        = string
  default     = "BUILD_GENERAL1_MEDIUM"
}

variable "ecr_repository_arn" {
  description = "ECR repository the build pushes to."
  type        = string
}

variable "gitops_repo_url" {
  description = "HTTPS URL of the GitOps repo (<GITOPS_REPO_URL>)."
  type        = string
}

variable "gitops_token_secret_arn" {
  description = "Secrets Manager secret ARN holding the GitOps git token (JSON key \"token\")."
  type        = string
}

variable "approval_envs" {
  description = "Environments that require a manual approval before the GitOps bump."
  type        = list(string)
  default     = ["stg", "prd"]
}
