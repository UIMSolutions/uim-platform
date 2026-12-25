# Build context: the solution-lifecycle directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/solution-lifecycle .
#   docker run -p 8097:8097 -e SOLUTION_LIFECYCLE_JWT_SECRET=... -e SOLUTION_LIFECYCLE_ADMIN_PASSWORD=... -v solution-lifecycle-data:/data uim-platform/solution-lifecycle
# dmd: uim-framework ~main does not build with ldc2 at the moment.
FROM dlang2/dmd-ubuntu:latest AS build
RUN apt-get update && apt-get install -y --no-install-recommends libsqlite3-dev libssl-dev zlib1g-dev git \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /build
COPY backend ./backend
WORKDIR /build/backend
RUN dub build --build=release --config=defaultRun --compiler=dmd \
 && dub build --build=release --config=cli --compiler=dmd

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl libgcc-s1 libsqlite3-0 libssl3 tzdata \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -r -u 999 -s /bin/false appuser && mkdir -p /data && chown appuser:appuser /data
WORKDIR /app
COPY --from=build /build/backend/build/uim-solution-lifecycle-platform-service /build/backend/build/uim-solution-lifecycle-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8097
# Built-in login: set SOLUTION_LIFECYCLE_JWT_SECRET (>= 32 characters) and SOLUTION_LIFECYCLE_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (SOLUTION_LIFECYCLE_MONGO_URI).
ENV SOLUTION_LIFECYCLE_HOST=0.0.0.0 \
    SOLUTION_LIFECYCLE_PORT=8097 \
    SOLUTION_LIFECYCLE_STORAGE=sqlite \
    SOLUTION_LIFECYCLE_DATABASE_FILE=/data/solution-lifecycle.db \
    SOLUTION_LIFECYCLE_DATA_FILE=/data/solution-lifecycle.json \
    SOLUTION_LIFECYCLE_FILE_STORAGE_DIR=/data/files \
    SOLUTION_LIFECYCLE_FRONTEND_DIR=/app/frontend \
    SOLUTION_LIFECYCLE_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8097/health || exit 1

CMD ["./uim-solution-lifecycle-platform-service"]
