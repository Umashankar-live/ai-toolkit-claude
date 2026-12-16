---
paths:
  - "**/Dockerfile*"
  - "**/.dockerignore"
  - "**/nginx.conf"
---

# Dockerfile conventions

- Start from `templates/docker/java-maven/` or `templates/docker/react/`.
- Multi-stage: build stage has the toolchain; runtime stage has only the artifact.
- Base images by explicit tag (no `latest`), pulled from the ECR mirror in pipelines
  (`<account>.dkr.ecr.<region>.amazonaws.com/base-images/...`, skill `ecr-image-mirror`).
- Java: build `maven:3.9-eclipse-temurin-21`, run `eclipse-temurin:21-jre`, cache `~/.m2` with a BuildKit cache
  mount, `JAVA_TOOL_OPTIONS=-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError`, port 8080.
- React: build `node:22-alpine` with `npm ci`; run `nginxinc/nginx-unprivileged` on 8080 with SPA fallback,
  `/healthz`, long cache for hashed assets and `no-cache` for `index.html`. Prefer runtime config
  (`/config.js` from a ConfigMap) over build-time `VITE_*` URLs so one image runs in every env.
- Non-root user (UID ≥ 10000), no secrets in `ARG`/`ENV`/layers, `.dockerignore` excludes `.git`, `target/`,
  `node_modules/`, `.env*`.
- Images must pass Trivy (HIGH/CRITICAL, ignore-unfixed) — skill `trivy-triage`.
