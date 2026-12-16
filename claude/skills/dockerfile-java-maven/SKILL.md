---
name: dockerfile-java-maven
description: Create or fix the Dockerfile for a Java 21 Spring Boot service built with Maven - multi-stage, cached dependencies, non-root JRE runtime, container-aware JVM settings. USE WHEN a Java service needs a Dockerfile, the image is too big or slow to build, the container is OOMKilled, or the user says 'dockerize the backend', 'fix Java Dockerfile'.
---

# dockerfile-java-maven

## Steps

1. Read `pom.xml`: Java version (`maven.compiler.release` / `java.version`), packaging (jar), artifact name, Spring Boot
   version, modules (multi-module → build the right module with `-pl <module> -am`).
2. Copy `templates/docker/java-maven/Dockerfile` and `.dockerignore` to the service root. Adjust:
   - JDK/JRE tag to the project's Java version;
   - jar path (`target/*.jar` or the module path);
   - exposed port (default 8080) and `SERVER_PORT` if different.
3. Pipelines pull base images from the ECR mirror (`ecr-image-mirror`); keep the tag identical.
4. Build and check locally:
   `docker build -t <svc>:local .` → `docker run --rm -p 8080:8080 <svc>:local` →
   `curl localhost:8080/actuator/health`. Optionally `trivy image <svc>:local`.
5. Optional: Spring Boot layered jars (`java -Djarmode=tools -jar app.jar extract --layers`) for faster pushes, or
   Jib (`jib-maven-plugin`) if the team prefers no Dockerfile - document the choice.

## Rules

Non-root UID 10001; no secrets in ARG/ENV; `JAVA_TOOL_OPTIONS=-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError`;
health via k8s probes on `/actuator/health/{liveness,readiness}` (enable `management.endpoint.health.probes.enabled`).
