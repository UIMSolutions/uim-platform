# Build context: the alert-notification directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/alert-notification .
#   docker run -p 8131:8131 -e ALERT_NOTIFICATION_JWT_SECRET=... -e ALERT_NOTIFICATION_ADMIN_PASSWORD=... -v alert-notification-data:/data uim-platform/alert-notification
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
COPY --from=build /build/backend/build/uim-alert-notification-platform-service /build/backend/build/uim-alert-notification-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8131
# Built-in login: set ALERT_NOTIFICATION_JWT_SECRET (>= 32 characters) and ALERT_NOTIFICATION_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (ALERT_NOTIFICATION_MONGO_URI).
ENV ALERT_NOTIFICATION_HOST=0.0.0.0 \
    ALERT_NOTIFICATION_PORT=8131 \
    ALERT_NOTIFICATION_STORAGE=sqlite \
    ALERT_NOTIFICATION_DATABASE_FILE=/data/alert-notification.db \
    ALERT_NOTIFICATION_DATA_FILE=/data/alert-notification.json \
    ALERT_NOTIFICATION_FRONTEND_DIR=/app/frontend \
    ALERT_NOTIFICATION_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8131/health || exit 1

CMD ["./uim-alert-notification-platform-service"]
