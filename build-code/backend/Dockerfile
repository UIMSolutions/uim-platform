# Build context: the build-code directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/build-code .
#   docker run -p 8136:8136 -e BUILD_CODE_JWT_SECRET=... -e BUILD_CODE_ADMIN_PASSWORD=... -v build-code-data:/data uim-platform/build-code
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
COPY --from=build /build/backend/build/uim-build-code-platform-service /build/backend/build/uim-build-code-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8136
# Built-in login: set BUILD_CODE_JWT_SECRET (>= 32 characters) and BUILD_CODE_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (BUILD_CODE_MONGO_URI).
ENV BUILD_CODE_HOST=0.0.0.0 \
    BUILD_CODE_PORT=8136 \
    BUILD_CODE_STORAGE=sqlite \
    BUILD_CODE_DATABASE_FILE=/data/build-code.db \
    BUILD_CODE_DATA_FILE=/data/build-code.json \
    BUILD_CODE_FRONTEND_DIR=/app/frontend \
    BUILD_CODE_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8136/health || exit 1

CMD ["./uim-build-code-platform-service"]
