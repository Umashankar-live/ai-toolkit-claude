output "pipeline_name" {
  description = "CodePipeline name."
  value       = aws_codepipeline.this.name
}

output "connection_arn" {
  description = "CodeStar connection ARN. Approve it once in the console after apply."
  value       = aws_codestarconnections_connection.this.arn
}

output "artifact_bucket" {
  description = "Artifact bucket name."
  value       = aws_s3_bucket.artifacts.bucket
}

output "codebuild_role_arn" {
  description = "CodeBuild service role ARN."
  value       = aws_iam_role.codebuild.arn
}
