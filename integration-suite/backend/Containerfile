# Build context: the integration-suite directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/integration-suite .
#   docker run -p 8140:8140 -e INTEGRATION_SUITE_JWT_SECRET=... -e INTEGRATION_SUITE_ADMIN_PASSWORD=... -v integration-suite-data:/data uim-platform/integration-suite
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
COPY --from=build /build/backend/build/uim-integration-suite-platform-service /build/backend/build/uim-integration-suite-cli ./
COPY backend/public/vendor/LICENSE.* /usr/share/licenses/uim-integration-suite-web/
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8140
# Built-in login: set INTEGRATION_SUITE_JWT_SECRET (>= 32 characters) and INTEGRATION_SUITE_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (INTEGRATION_SUITE_MONGO_URI).
ENV INTEGRATION_SUITE_HOST=0.0.0.0 \
    INTEGRATION_SUITE_PORT=8140 \
    INTEGRATION_SUITE_STORAGE=sqlite \
    INTEGRATION_SUITE_DATABASE_FILE=/data/integration-suite.db \
    INTEGRATION_SUITE_DATA_FILE=/data/integration-suite.json \
    INTEGRATION_SUITE_FRONTEND_DIR=/app/frontend \
    INTEGRATION_SUITE_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8140/health || exit 1

CMD ["./uim-integration-suite-platform-service"]
