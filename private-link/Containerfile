# Build context: the private-link directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/private-link .
#   docker run -p 8087:8087 -e PRIVATE_LINK_JWT_SECRET=... -e PRIVATE_LINK_ADMIN_PASSWORD=... -v private-link-data:/data uim-platform/private-link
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
COPY --from=build /build/backend/build/uim-private-link-platform-service /build/backend/build/uim-private-link-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8087
# Built-in login: set PRIVATE_LINK_JWT_SECRET (>= 32 characters) and PRIVATE_LINK_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (PRIVATE_LINK_MONGO_URI).
ENV PRIVATE_LINK_HOST=0.0.0.0 \
    PRIVATE_LINK_PORT=8087 \
    PRIVATE_LINK_STORAGE=sqlite \
    PRIVATE_LINK_DATABASE_FILE=/data/private-link.db \
    PRIVATE_LINK_DATA_FILE=/data/private-link.json \
    PRIVATE_LINK_FRONTEND_DIR=/app/frontend \
    PRIVATE_LINK_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8087/health || exit 1

CMD ["./uim-private-link-platform-service"]
