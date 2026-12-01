# Build context: the print directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/print .
#   docker run -p 8120:8120 -e PRINT_JWT_SECRET=... -e PRINT_ADMIN_PASSWORD=... -v print-data:/data uim-platform/print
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
COPY --from=build /build/backend/build/uim-print-platform-service /build/backend/build/uim-print-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8120
# Built-in login: set PRINT_JWT_SECRET (>= 32 characters) and PRINT_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (PRINT_MONGO_URI).
ENV PRINT_HOST=0.0.0.0 \
    PRINT_PORT=8120 \
    PRINT_STORAGE=sqlite \
    PRINT_DATABASE_FILE=/data/print.db \
    PRINT_DATA_FILE=/data/print.json \
    PRINT_FRONTEND_DIR=/app/frontend \
    PRINT_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8120/health || exit 1

CMD ["./uim-print-platform-service"]
