# Build context: the responsibility directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/responsibility .
#   docker run -p 8118:8118 -e RESPONSIBILITY_JWT_SECRET=... -e RESPONSIBILITY_ADMIN_PASSWORD=... -v responsibility-data:/data uim-platform/responsibility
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
COPY --from=build /build/backend/build/uim-responsibility-platform-service /build/backend/build/uim-responsibility-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8118
# Built-in login: set RESPONSIBILITY_JWT_SECRET (>= 32 characters) and RESPONSIBILITY_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (RESPONSIBILITY_MONGO_URI).
ENV RESPONSIBILITY_HOST=0.0.0.0 \
    RESPONSIBILITY_PORT=8118 \
    RESPONSIBILITY_STORAGE=sqlite \
    RESPONSIBILITY_DATABASE_FILE=/data/responsibility.db \
    RESPONSIBILITY_DATA_FILE=/data/responsibility.json \
    RESPONSIBILITY_FRONTEND_DIR=/app/frontend \
    RESPONSIBILITY_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8118/health || exit 1

CMD ["./uim-responsibility-platform-service"]
