# Build context: the automation-pilot directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/automation-pilot .
#   docker run -p 8137:8137 -e AUTOMATION_PILOT_JWT_SECRET=... -e AUTOMATION_PILOT_ADMIN_PASSWORD=... -v automation-pilot-data:/data uim-platform/automation-pilot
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
COPY --from=build /build/backend/build/uim-automation-pilot-platform-service /build/backend/build/uim-automation-pilot-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8137
# Built-in login: set AUTOMATION_PILOT_JWT_SECRET (>= 32 characters) and AUTOMATION_PILOT_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (AUTOMATION_PILOT_MONGO_URI).
ENV AUTOMATION_PILOT_HOST=0.0.0.0 \
    AUTOMATION_PILOT_PORT=8137 \
    AUTOMATION_PILOT_STORAGE=sqlite \
    AUTOMATION_PILOT_DATABASE_FILE=/data/automation-pilot.db \
    AUTOMATION_PILOT_DATA_FILE=/data/automation-pilot.json \
    AUTOMATION_PILOT_FRONTEND_DIR=/app/frontend \
    AUTOMATION_PILOT_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8137/health || exit 1

CMD ["./uim-automation-pilot-platform-service"]
