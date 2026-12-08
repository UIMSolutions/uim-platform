# Build context: the feature-flags directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/feature-flags .
#   docker run -p 8134:8134 -e FEATURE_FLAGS_JWT_SECRET=... -e FEATURE_FLAGS_ADMIN_PASSWORD=... -v feature-flags-data:/data uim-platform/feature-flags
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
COPY --from=build /build/backend/build/uim-feature-flags-platform-service /build/backend/build/uim-feature-flags-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8134
# Built-in login: set FEATURE_FLAGS_JWT_SECRET (>= 32 characters) and FEATURE_FLAGS_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (FEATURE_FLAGS_MONGO_URI).
ENV FEATURE_FLAGS_HOST=0.0.0.0 \
    FEATURE_FLAGS_PORT=8134 \
    FEATURE_FLAGS_STORAGE=sqlite \
    FEATURE_FLAGS_DATABASE_FILE=/data/feature-flags.db \
    FEATURE_FLAGS_DATA_FILE=/data/feature-flags.json \
    FEATURE_FLAGS_FRONTEND_DIR=/app/frontend \
    FEATURE_FLAGS_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8134/health || exit 1

CMD ["./uim-feature-flags-platform-service"]
