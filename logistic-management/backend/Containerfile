# Build context: the logistic-management directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/logistic-management .
#   docker run -p 8119:8119 -e LOGISTICS_JWT_SECRET=... -e LOGISTICS_ADMIN_PASSWORD=... -v logistics-data:/data uim-platform/logistic-management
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
COPY --from=build /build/backend/build/uim-logistics-platform-service /build/backend/build/uim-logistics-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8119
# Built-in login: set LOGISTICS_JWT_SECRET (>= 32 characters) and LOGISTICS_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (LOGISTICS_MONGO_URI).
ENV LOGISTICS_HOST=0.0.0.0 \
    LOGISTICS_PORT=8119 \
    LOGISTICS_STORAGE=sqlite \
    LOGISTICS_DATABASE_FILE=/data/logistics.db \
    LOGISTICS_DATA_FILE=/data/logistics.json \
    LOGISTICS_FRONTEND_DIR=/app/frontend \
    LOGISTICS_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8119/health || exit 1

CMD ["./uim-logistics-platform-service"]
