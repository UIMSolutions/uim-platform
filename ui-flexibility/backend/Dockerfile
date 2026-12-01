# Build context: the ui-flexibility directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/ui-flexibility .
#   docker run -p 8098:8098 -e UIFLEX_JWT_SECRET=... -e UIFLEX_ADMIN_PASSWORD=... -v flex-data:/data uim-platform/ui-flexibility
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
COPY --from=build /build/backend/build/uim-ui-flexibility-platform-service /build/backend/build/uim-ui-flexibility-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8098
# Built-in login: set UIFLEX_JWT_SECRET (>= 32 characters) and UIFLEX_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (UIFLEX_MONGO_URI).
ENV UIFLEX_HOST=0.0.0.0 \
    UIFLEX_PORT=8098 \
    UIFLEX_STORAGE=sqlite \
    UIFLEX_DATABASE_FILE=/data/ui-flexibility.db \
    UIFLEX_DATA_FILE=/data/ui-flexibility.json \
    UIFLEX_FRONTEND_DIR=/app/frontend \
    UIFLEX_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8098/health || exit 1

CMD ["./uim-ui-flexibility-platform-service"]
