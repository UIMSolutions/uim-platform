# Build context: the databricks directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/databricks .
#   docker run -p 8104:8104 -e DATABRICKS_JWT_SECRET=... -e DATABRICKS_ADMIN_PASSWORD=... -v databricks-data:/data uim-platform/databricks
FROM dlang2/ldc-ubuntu:1.40.1 AS build
RUN apt-get update && apt-get install -y --no-install-recommends libsqlite3-dev libssl-dev zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /build
COPY backend ./backend
WORKDIR /build/backend
RUN dub build --build=release --config=defaultRun --compiler=ldc2 \
 && dub build --build=release --config=cli --compiler=ldc2

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl libgcc-s1 libsqlite3-0 libssl3 tzdata \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -r -s /bin/false appuser && mkdir -p /data && chown appuser:appuser /data
WORKDIR /app
COPY --from=build /build/backend/build/uim-databricks-platform-service /build/backend/build/uim-databricks-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8104
# Built-in login: set DATABRICKS_JWT_SECRET (>= 32 characters) and DATABRICKS_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (DATABRICKS_MONGO_URI).
ENV DATABRICKS_HOST=0.0.0.0 \
    DATABRICKS_PORT=8104 \
    DATABRICKS_STORAGE=sqlite \
    DATABRICKS_DATABASE_FILE=/data/databricks.db \
    DATABRICKS_DATA_FILE=/data/databricks.json \
    DATABRICKS_FRONTEND_DIR=/app/frontend \
    DATABRICKS_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8104/health || exit 1

CMD ["./uim-databricks-platform-service"]
