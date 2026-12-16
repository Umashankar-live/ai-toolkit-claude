# syntax=docker/dockerfile:1.7
# Java 21 Spring Boot (Maven) service. Build: docker buildx build -t <SERVICE>:local .

FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /workspace

# Dependency layer: only re-runs when pom.xml changes.
COPY pom.xml ./
RUN --mount=type=cache,target=/root/.m2 mvn -B -q dependency:go-offline

COPY src/ src/
RUN --mount=type=cache,target=/root/.m2 mvn -B -DskipTests package \
 && cp target/*.jar /workspace/app.jar

FROM eclipse-temurin:21-jre-alpine AS runtime
WORKDIR /app

RUN addgroup -S -g 10001 app && adduser -S -u 10001 -G app -h /app app

COPY --from=build --chown=10001:10001 /workspace/app.jar /app/app.jar

ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError" \
    SERVER_PORT=8080

USER 10001:10001
EXPOSE 8080

# No HEALTHCHECK: Kubernetes readiness/liveness/startup probes hit /actuator/health/*.
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
