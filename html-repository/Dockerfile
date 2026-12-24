# Build context: the html-repository directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/html-repository .
#   docker run -p 8097:8097 -e HTML_REPOSITORY_JWT_SECRET=... -e HTML_REPOSITORY_ADMIN_PASSWORD=... -v html-repository-data:/data uim-platform/html-repository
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
COPY --from=build /build/backend/build/uim-html-repository-platform-service /build/backend/build/uim-html-repository-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8097
# Built-in login: set HTML_REPOSITORY_JWT_SECRET (>= 32 characters) and HTML_REPOSITORY_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (HTML_REPOSITORY_MONGO_URI).
ENV HTML_REPOSITORY_HOST=0.0.0.0 \
    HTML_REPOSITORY_PORT=8097 \
    HTML_REPOSITORY_STORAGE=sqlite \
    HTML_REPOSITORY_DATABASE_FILE=/data/html-repository.db \
    HTML_REPOSITORY_DATA_FILE=/data/html-repository.json \
    HTML_REPOSITORY_FRONTEND_DIR=/app/frontend \
    HTML_REPOSITORY_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8097/health || exit 1

CMD ["./uim-html-repository-platform-service"]
