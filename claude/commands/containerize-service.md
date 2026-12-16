---
description: "Containerize a Java (Maven) or React service - inspect it, plan, and after approval write the Dockerfile, .dockerignore and runtime config, then build and test the image locally."
argument-hint: "<servicePath>"
context: fork
agent: container-engineer
background: false
---

Arguments given by the user: `$ARGUMENTS`

Read them in this order (if one is missing, stop and say which one - do not guess):

1. `<servicePath>` - path to the service folder

Containerize the service at `<servicePath>`.

1. Inspect it read-only and tell me: language/framework, versions, build output, port, health endpoint, build-time
   variables or secrets, and any blockers.
2. Post a `PLAN (awaiting approval)` using the matching template under `templates/docker/` and stop.
3. After I approve: write the files, run `docker build --check`, build, run as non-root with a read-only root
   filesystem, hit the health endpoint, and run Trivy if installed.
4. Report image size, scan result and the Helm values / CI changes still needed. Do not push the image.
