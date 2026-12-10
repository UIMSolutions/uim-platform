# Build context: the destination directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/destination .
#   docker run -p 8094:8094 -e DESTINATION_JWT_SECRET=... -e DESTINATION_ADMIN_PASSWORD=... -v destination-data:/data uim-platform/destination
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
COPY --from=build /build/backend/build/uim-destination-platform-service /build/backend/build/uim-destination-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8094
# Built-in login: set DESTINATION_JWT_SECRET (>= 32 characters) and DESTINATION_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (DESTINATION_MONGO_URI).
ENV DESTINATION_HOST=0.0.0.0 \
    DESTINATION_PORT=8094 \
    DESTINATION_STORAGE=sqlite \
    DESTINATION_DATABASE_FILE=/data/destination.db \
    DESTINATION_DATA_FILE=/data/destination.json \
    DESTINATION_SECRET_KEY_FILE=/data/destination.key \
    DESTINATION_FRONTEND_DIR=/app/frontend \
    DESTINATION_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8094/health || exit 1

CMD ["./uim-destination-platform-service"]
