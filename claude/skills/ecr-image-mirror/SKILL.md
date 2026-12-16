---
name: ecr-image-mirror
description: Mirror a public container image (Docker Hub, public.ecr.aws, quay, ghcr, registry.k8s.io) into the project's ECR under base-images/ and pin Dockerfiles or Helm values to it; or configure ECR pull-through cache. USE WHEN a Dockerfile or chart pulls from a public registry, helm-validate reports 'image not from ECR', Docker Hub rate limits hit, or a base image needs a CVE upgrade.
---

# ecr-image-mirror

Two options - prefer **pull-through cache** (no copy job to maintain):

## A. ECR pull-through cache (Terraform)

`aws_ecr_pull_through_cache_rule` with prefix `docker-hub` (needs a Secrets Manager credential `ecr-pullthroughcache/...`
for Docker Hub), `quay`, `ghcr`, `public-ecr` (`upstream_registry_url = "public.ecr.aws"`), `k8s` (`registry.k8s.io`).
Image reference becomes `<acct>.dkr.ecr.<region>.amazonaws.com/<prefix>/<path>:<tag>`, for example
`.../docker-hub/library/eclipse-temurin:21-jre`. Nodes/CI roles need `ecr:BatchImportUpstreamImage` and
`ecr:CreateRepository` for the first pull.

## B. Explicit copy (no cache rule)

The user runs (show, do not run): 
```
aws ecr create-repository --repository-name base-images/<name> --image-scanning-configuration scanOnPush=true
aws ecr get-login-password | docker login --username AWS --password-stdin <acct>.dkr.ecr.<region>.amazonaws.com
docker pull <public-image>:<tag>
docker tag <public-image>:<tag> <acct>.dkr.ecr.<region>.amazonaws.com/base-images/<name>:<tag>
docker push <acct>.dkr.ecr.<region>.amazonaws.com/base-images/<name>:<tag>
```
(`crane copy` / `skopeo copy` work without a local Docker daemon.)

## Then

Update `FROM` lines / chart values to the ECR reference with the same tag (or digest), run `helm-validate`, and check
the new image with Trivy (`trivy-triage`).
