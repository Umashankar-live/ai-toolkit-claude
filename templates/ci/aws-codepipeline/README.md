# AWS CodePipeline (V2) layout

Use when CI must stay inside AWS. Infrastructure is in `terraform/modules/cicd-codepipeline` (copy to
`infra/terraform/modules/cicd-codepipeline/`); buildspecs are in `../aws-codebuild/` (copy to the app repo root).

```text
Source ──► Build ──► Scan ──► GitOps bump (dev) ──► Approve stg ──► Bump stg ──► Approve prd ──► Bump prd
(CodeStar   (CodeBuild    (inside the       (CodeBuild               (Manual)                    (Manual)
 Connection) buildspec-    build project:    buildspec-gitops-bump,
             java|react)   Trivy fails the   TARGET_ENV=dev)
                           stage before push)
```

| Stage | Action | Notes |
|---|---|---|
| Source | `CodeStarSourceConnection` on `main` of the app repo | Connection must be approved once in the console after `terraform apply` |
| Build | CodeBuild `buildspec-java.yml` or `buildspec-react.yml` | Tests (JUnit report group), docker build, Trivy `HIGH,CRITICAL` gate, push `<short-sha>` to ECR, emits `image-tag.txt` |
| Scan | Part of Build | Trivy runs before `docker push`, so a vulnerable image never reaches ECR. ECR `scan_on_push` adds a registry-side scan |
| Deploy-dev | CodeBuild `buildspec-gitops-bump.yml`, `TARGET_ENV=dev` | Commits `image.tag` to the GitOps repo; Argo CD auto-syncs dev |
| Approve / Deploy-qa..prd | Manual approval for stg and prd, then the bump project with `TARGET_ENV` overridden | Argo CD: qa auto-sync, stg/prd manual sync |

Conventions:

- Pipeline type `V2`, execution mode `QUEUED`, trigger on push to `main` with file-path filters if a monorepo.
- Artifact bucket is private, versioned and KMS-encrypted; CodeBuild roles are scoped to the ECR repo, the log group,
  the artifact bucket and the single Secrets Manager secret for the GitOps token.
- No AWS access keys anywhere: CodeBuild uses its service role.
- Prefer the PR-based promotion in `../github-actions/promote.yml` for stg/prd if the GitOps repo is on GitHub; the
  CodePipeline approval stages are the AWS-native alternative.
