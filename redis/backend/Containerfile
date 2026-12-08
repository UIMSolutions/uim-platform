# Build context: the redis directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/redis .
#   docker run -p 8130:8130 -e REDIS_JWT_SECRET=... -e REDIS_ADMIN_PASSWORD=... -v redis-data:/data uim-platform/redis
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
COPY --from=build /build/backend/build/uim-redis-platform-service /build/backend/build/uim-redis-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8130
# Built-in login: set REDIS_JWT_SECRET (>= 32 characters) and REDIS_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (REDIS_MONGO_URI).
ENV REDIS_HOST=0.0.0.0 \
    REDIS_PORT=8130 \
    REDIS_STORAGE=sqlite \
    REDIS_DATABASE_FILE=/data/redis.db \
    REDIS_DATA_FILE=/data/redis.json \
    REDIS_FRONTEND_DIR=/app/frontend \
    REDIS_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8130/health || exit 1

CMD ["./uim-redis-platform-service"]
