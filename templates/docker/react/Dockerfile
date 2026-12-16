# syntax=docker/dockerfile:1.7
# React (Vite) SPA served by unprivileged nginx on 8080.
#
# VITE_API_BASE_URL is baked in at build time, so one image per environment would be needed.
# Preferred alternative (build once, promote everywhere): leave it empty, call the API on a relative path
# (/api behind the same ALB host) or serve /config.js from a ConfigMap mounted into /usr/share/nginx/html.

FROM node:22-alpine AS build
WORKDIR /app

COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --no-audit --no-fund

COPY . .
ARG VITE_API_BASE_URL=""
ENV VITE_API_BASE_URL=${VITE_API_BASE_URL}
RUN npm run build

FROM nginxinc/nginx-unprivileged:1.27-alpine AS runtime

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build --chown=101:101 /app/dist /usr/share/nginx/html

# Base image already runs as UID 101 (nginx); pinned numerically for runAsNonRoot checks.
USER 101
EXPOSE 8080
