# Build context: the build-apps directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/build-apps .
#   docker run -p 8112:8112 -e BUILD_APPS_JWT_SECRET=... -e BUILD_APPS_ADMIN_PASSWORD=... -v build-apps-data:/data uim-platform/build-apps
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
COPY --from=build /build/backend/build/uim-build-apps-platform-service /build/backend/build/uim-build-apps-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8112
# Built-in login: set BUILD_APPS_JWT_SECRET (>= 32 characters) and BUILD_APPS_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# BUILD_APPS_SECRET_KEY (>= 32 characters) seals the credentials of the connections; without it a key
# is generated in /data/build-apps.key: keep the volume, or the stored credentials are lost.
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (BUILD_APPS_MONGO_URI).
ENV BUILD_APPS_HOST=0.0.0.0 \
    BUILD_APPS_PORT=8112 \
    BUILD_APPS_STORAGE=sqlite \
    BUILD_APPS_DATABASE_FILE=/data/build-apps.db \
    BUILD_APPS_DATA_FILE=/data/build-apps.json \
    BUILD_APPS_SECRET_KEY_FILE=/data/build-apps.key \
    BUILD_APPS_FRONTEND_DIR=/app/frontend \
    BUILD_APPS_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8112/health || exit 1

CMD ["./uim-build-apps-platform-service"]
