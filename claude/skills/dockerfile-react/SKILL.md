---
name: dockerfile-react
description: Create or fix the Dockerfile and nginx config for the React (Vite) frontend - node build stage, unprivileged nginx runtime on 8080, SPA routing, caching, health endpoint and runtime configuration per environment. USE WHEN the frontend needs a Dockerfile, routes 404 on refresh, the same image must run in every env, or the user says 'dockerize the frontend'.
---

# dockerfile-react

## Steps

1. Read `package.json`: build tool (Vite → `dist/`, CRA → `build/`), node version (`engines`), build script name.
2. Copy `templates/docker/react/Dockerfile`, `nginx.conf` and `.dockerignore` to the app root; fix the output folder
   and node tag.
3. Environment config - one image for all envs:
   - preferred: `public/config.js` sets `window.__APP_CONFIG__`; the Helm chart mounts a ConfigMap over
     `/usr/share/nginx/html/config.js` per env; `index.html` loads it before the bundle;
   - only if the app team insists: build-time `VITE_*` args (then one image per env - avoid).
4. Build and check: `docker build -t web:local .` → `docker run --rm -p 8080:8080 web:local` → open a deep link
   (`/some/route`) and `curl localhost:8080/healthz`.
5. API calls: same-origin through the ALB (path rule `/api` → backend service) avoids CORS; otherwise configure CORS
   in the backend, not in nginx.

## Rules

Runtime image `nginxinc/nginx-unprivileged` (port 8080, non-root); `index.html` no-cache, hashed assets 1 year
immutable; security headers in `nginx.conf`; no secrets in the bundle (everything in a browser bundle is public).
