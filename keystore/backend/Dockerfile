# Build context: the keystore directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/keystore .
#   docker run -p 8115:8115 -e KEYSTORE_JWT_SECRET=... -e KEYSTORE_ADMIN_PASSWORD=... -v keystore-data:/data uim-platform/keystore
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
COPY --from=build /build/backend/build/uim-keystore-platform-service /build/backend/build/uim-keystore-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8115
# Built-in login: set KEYSTORE_JWT_SECRET (>= 32 characters) and KEYSTORE_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (KEYSTORE_MONGO_URI).
ENV KEYSTORE_HOST=0.0.0.0 \
    KEYSTORE_PORT=8115 \
    KEYSTORE_STORAGE=sqlite \
    KEYSTORE_DATABASE_FILE=/data/keystore.db \
    KEYSTORE_DATA_FILE=/data/keystore.json \
    KEYSTORE_SECRET_KEY_FILE=/data/keystore.key \
    KEYSTORE_FRONTEND_DIR=/app/frontend \
    KEYSTORE_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8115/health || exit 1

CMD ["./uim-keystore-platform-service"]
