# Build context: the service-manager directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/service-manager .
#   docker run -p 8113:8113 -e SERVICE_MANAGER_JWT_SECRET=... -e SERVICE_MANAGER_ADMIN_PASSWORD=... -v sm-data:/data uim-platform/service-manager
FROM dlang2/ldc-ubuntu:1.40.1 AS build
RUN apt-get update && apt-get install -y --no-install-recommends libssl-dev zlib1g-dev git \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /build
COPY backend ./backend
WORKDIR /build/backend
RUN dub build --build=release --config=defaultRun --compiler=ldc2 \
 && dub build --build=release --config=cli --compiler=ldc2

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl libgcc-s1 libssl3 tzdata \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -r -u 999 -s /bin/false appuser && mkdir -p /data && chown appuser:appuser /data
WORKDIR /app
COPY --from=build /build/backend/build/uim-service-manager-platform-service /build/backend/build/uim-service-manager-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8113
# Built-in login: set SERVICE_MANAGER_JWT_SECRET (>= 32 characters) and SERVICE_MANAGER_ADMIN_PASSWORD
ENV SERVICE_MANAGER_HOST=0.0.0.0 \
    SERVICE_MANAGER_PORT=8113 \
    SERVICE_MANAGER_STORAGE=file \
    SERVICE_MANAGER_DATA_FILE=/data/service-manager.json \
    SERVICE_MANAGER_FRONTEND_DIR=/app/frontend \
    SERVICE_MANAGER_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8113/health || exit 1

CMD ["./uim-service-manager-platform-service"]
