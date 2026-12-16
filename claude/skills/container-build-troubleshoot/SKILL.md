---
name: container-build-troubleshoot
description: Diagnose and fix Docker image problems for the Java (Maven / Spring Boot) and React services - build failures, slow or uncached builds, oversized images, and containers that exit, crash-loop, OOM or fail probes. USE WHEN a docker build or CI image step fails, an image is too big or slow to build, a container exits on start (code 1, 137, 139), 'exec format error', 'permission denied' as non-root, ImagePullBackOff/CrashLoopBackOff caused by the image, or the user says 'why won't my container start', 'image is too large', 'build is slow'.
---

# Container build troubleshooting

Read-only first: collect evidence, name the cause, then propose the fix through the approval gate
(`.claude/rules/guardrails.md`).

## 1. Collect evidence

| Where it failed | Collect |
|---|---|
| Local `docker build` | full output with `--progress=plain --no-cache` for the failing stage |
| CI image step | run log (`scripts/ci-run-diagnose.sh --url <run>` / `pwsh scripts/Get-CiRunFailure.ps1 -Url <run>`) |
| Container start (local) | `docker run --rm <img>` output, `docker inspect <img> --format '{{.Config.User}} {{.Config.Entrypoint}} {{.Config.Cmd}} {{.Architecture}}'` |
| Pod in EKS | `scripts/eks-pod-diagnostics.sh -n <ns> --app <svc>` (events, previous logs, last state, exit code) |

## 2. Build failures

| Symptom | Likely cause | Fix |
|---|---|---|
| `Could not transfer artifact`, `PKIX path building failed`, `npm ERR! code UNABLE_TO_GET_ISSUER_CERT_LOCALLY`, `ETIMEDOUT` | Corporate proxy / TLS interception, private registry unreachable | Build args `HTTP(S)_PROXY`/`NO_PROXY` (not baked into final stage); corporate CA via secret mount into the build stage only; use CodeArtifact / internal mirror |
| `401`/`403` from Maven or npm registry | Missing credentials | `RUN --mount=type=secret,id=maven_settings,target=/root/.m2/settings.xml` or `id=npmrc,target=/root/.npmrc`; never `COPY` them |
| `npm ci` "lockfile out of sync" | `package.json` changed without lockfile | App team regenerates `package-lock.json`; do not switch to `npm install` |
| Tests run inside `docker build` and fail | Image build duplicates CI tests | Use `-DskipTests` in the Dockerfile; tests run in the CI test stage |
| `Killed` / exit 137 during `mvn`/`vite build` | Builder out of memory | Bigger CodeBuild compute type / runner; `MAVEN_OPTS=-Xmx1g`, `NODE_OPTIONS=--max-old-space-size=4096` |
| Every build re-downloads dependencies | Source copied before manifests, or no cache mount | Copy `pom.xml` / `package*.json` first, `RUN --mount=type=cache,target=/root/.m2` / `/root/.npm`; in CI use `--cache-from`/`--cache-to type=registry` |
| `failed to compute cache key: ... not found` | Path excluded by `.dockerignore` or wrong build context | Fix context path or `.dockerignore` |
| Base image pull denied / not found | Not mirrored to ECR or wrong tag | Skill `ecr-image-mirror` |

## 3. Start-up and runtime failures

| Symptom | Likely cause | Fix |
|---|---|---|
| Exit **137** / `OOMKilled` | JVM heap + metaspace + threads above the pod limit | Keep `-XX:MaxRAMPercentage=75`; raise memory limit; never set `-Xmx` above the limit |
| Exit **1** quickly, Spring `APPLICATION FAILED TO START` | Missing config/env/secret, DB unreachable | Check ConfigMap/ExternalSecret names, profile, network policy; not an image bug |
| `exec format error` | Image arch differs from node arch (arm64 Graviton vs amd64) | Build multi-arch with `docker buildx --platform linux/amd64,linux/arm64`, or pin node group arch |
| `permission denied` on write | Non-root user writing outside `/tmp`, or `readOnlyRootFilesystem` | Write to `/tmp` (emptyDir); `chown 10001` paths at build; nginx: use `nginx-unprivileged`, pid/temp in `/tmp` |
| nginx `bind() to 0.0.0.0:80 failed (13)` | Non-root cannot bind below 1024 | Listen on 8080 (template `nginx.conf`) |
| React app 404 on refresh / deep link | No SPA fallback | `try_files $uri $uri/ /index.html;` |
| React shows wrong API URL per env | Value baked at build (`VITE_*`) | Runtime `config.js` from ConfigMap (see `dockerfile-react`) |
| Liveness/readiness probe fails, restarts | Wrong path/port, Actuator probes not enabled, slow JVM start | `management.endpoint.health.probes.enabled=true`; add `startupProbe` with `failureThreshold` x `periodSeconds` above start time |
| `ImagePullBackOff` | Tag not pushed, wrong repo, node role lacks ECR pull | Check ECR tag exists (`aws ecr describe-images`), node role `AmazonEC2ContainerRegistryReadOnly` |

## 4. Size problems

```bash
docker image ls <img>
docker history --no-trunc --format '{{.Size}}\t{{.CreatedBy}}' <img>
```

- Runtime stage contains JDK/Maven/Node: wrong base for the final stage.
- Huge layer from `COPY . .`: missing `.dockerignore` (`target/`, `node_modules/`, `.git/`, `dist/`).
- Package-manager caches left in the layer: use cache mounts, or clean in the same `RUN`.
- Targets: Java about 250-350 MB, React about 40-60 MB.

## 5. Report

Cause (one line), evidence (log lines / exit code / layer sizes), fix (file + change), owner (DevOps vs app team),
and the validation you will run. Then follow the approval gate.
