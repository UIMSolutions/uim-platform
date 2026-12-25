# Build context: the postgres directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/postgres .
#   docker run -p 8131:8131 -e POSTGRES_JWT_SECRET=... -e POSTGRES_ADMIN_PASSWORD=... -v postgres-data:/data uim-platform/postgres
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
COPY --from=build /build/backend/build/uim-postgres-platform-service /build/backend/build/uim-postgres-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8131
# Built-in login: set POSTGRES_JWT_SECRET (>= 32 characters) and POSTGRES_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (POSTGRES_MONGO_URI).
ENV POSTGRES_HOST=0.0.0.0 \
    POSTGRES_PORT=8131 \
    POSTGRES_STORAGE=sqlite \
    POSTGRES_DATABASE_FILE=/data/postgres.db \
    POSTGRES_DATA_FILE=/data/postgres.json \
    POSTGRES_FRONTEND_DIR=/app/frontend \
    POSTGRES_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8131/health || exit 1

CMD ["./uim-postgres-platform-service"]
