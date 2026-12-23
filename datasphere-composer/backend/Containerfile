# Build context: the datasphere-composer directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/datasphere-composer .
#   docker run -p 8099:8099 -e DATASPHERE_COMPOSER_JWT_SECRET=... -e DATASPHERE_COMPOSER_ADMIN_PASSWORD=... -v datasphere-composer-data:/data uim-platform/datasphere-composer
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
COPY --from=build /build/backend/build/uim-datasphere-composer-platform-service /build/backend/build/uim-datasphere-composer-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8099
# Built-in login: set DATASPHERE_COMPOSER_JWT_SECRET (>= 32 characters) and DATASPHERE_COMPOSER_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# DATASPHERE_COMPOSER_SECRET_KEY (>= 32 characters) seals the credentials of the connections; without it a key
# is generated in /data/datasphere-composer.key: keep the volume, or the stored credentials are lost.
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (DATASPHERE_COMPOSER_MONGO_URI).
ENV DATASPHERE_COMPOSER_HOST=0.0.0.0 \
    DATASPHERE_COMPOSER_PORT=8099 \
    DATASPHERE_COMPOSER_STORAGE=sqlite \
    DATASPHERE_COMPOSER_DATABASE_FILE=/data/datasphere-composer.db \
    DATASPHERE_COMPOSER_DATA_FILE=/data/datasphere-composer.json \
    DATASPHERE_COMPOSER_SECRET_KEY_FILE=/data/datasphere-composer.key \
    DATASPHERE_COMPOSER_FRONTEND_DIR=/app/frontend \
    DATASPHERE_COMPOSER_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8099/health || exit 1

CMD ["./uim-datasphere-composer-platform-service"]
