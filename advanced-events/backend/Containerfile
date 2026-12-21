# Build context: the advanced-events directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/event-mesh .
#   docker run -p 8108:8108 -e EVENT_MESH_JWT_SECRET=... -e EVENT_MESH_ADMIN_PASSWORD=... -v event-mesh-data:/data uim-platform/event-mesh
# dmd: uim-framework ~main does not build with ldc2 at the moment.
# The dlang2/dmd-ubuntu image is too old for vibe.d 0.10.7, so the compiler
# comes from its official package.
FROM ubuntu:24.04 AS build
ARG DMD_VERSION=2.114.0
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl gcc git libc6-dev libsqlite3-dev libssl-dev zlib1g-dev \
 && curl -fsSL -o /tmp/dmd.deb "https://downloads.dlang.org/releases/2.x/${DMD_VERSION}/dmd_${DMD_VERSION}-0_amd64.deb" \
 && apt-get install -y --no-install-recommends /tmp/dmd.deb \
 && rm -rf /tmp/dmd.deb /var/lib/apt/lists/*
WORKDIR /build
COPY backend ./backend
WORKDIR /build/backend
RUN dub build --build=release --config=defaultRun --compiler=dmd \
 && dub build --build=release --config=cli --compiler=dmd

FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl libgcc-s1 libsqlite3-0 libssl3 tzdata \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -r -u 10001 -s /bin/false appuser && mkdir -p /data && chown appuser:appuser /data
WORKDIR /app
COPY --from=build /build/backend/build/uim-event-mesh-platform-service /build/backend/build/uim-event-mesh-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER 10001

EXPOSE 8108
# Built-in login: set EVENT_MESH_JWT_SECRET (>= 32 characters) and EVENT_MESH_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (EVENT_MESH_MONGO_URI).
ENV EVENT_MESH_HOST=0.0.0.0 \
    EVENT_MESH_PORT=8108 \
    EVENT_MESH_STORAGE=sqlite \
    EVENT_MESH_DATABASE_FILE=/data/event-mesh.db \
    EVENT_MESH_DATA_FILE=/data/event-mesh.json \
    EVENT_MESH_FILE_STORAGE_DIR=/data/files \
    EVENT_MESH_FRONTEND_DIR=/app/frontend \
    EVENT_MESH_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8108/health || exit 1

CMD ["./uim-event-mesh-platform-service"]
