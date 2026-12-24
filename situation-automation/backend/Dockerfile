# Build context: the situation-automation directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/situation-automation .
#   docker run -p 8100:8100 -e SITUATION_AUTOMATION_JWT_SECRET=... -e SITUATION_AUTOMATION_ADMIN_PASSWORD=... -v situation-automation-data:/data uim-platform/situation-automation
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
COPY --from=build /build/backend/build/uim-situation-automation-platform-service /build/backend/build/uim-situation-automation-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8100
# Built-in login: set SITUATION_AUTOMATION_JWT_SECRET (>= 32 characters) and SITUATION_AUTOMATION_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (SITUATION_AUTOMATION_MONGO_URI).
ENV SITUATION_AUTOMATION_HOST=0.0.0.0 \
    SITUATION_AUTOMATION_PORT=8100 \
    SITUATION_AUTOMATION_STORAGE=sqlite \
    SITUATION_AUTOMATION_DATABASE_FILE=/data/situation-automation.db \
    SITUATION_AUTOMATION_DATA_FILE=/data/situation-automation.json \
    SITUATION_AUTOMATION_FRONTEND_DIR=/app/frontend \
    SITUATION_AUTOMATION_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8100/health || exit 1

CMD ["./uim-situation-automation-platform-service"]
