# Build context: the abap-compiler directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/abap-compiler .
#   docker run -p 8093:8093 -e ABAPCOMPILER_JWT_SECRET=... -e ABAPCOMPILER_ADMIN_PASSWORD=... -v abap-data:/data uim-platform/abap-compiler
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

RUN useradd -r -s /bin/false appuser && mkdir -p /data && chown appuser:appuser /data
WORKDIR /app
COPY --from=build /build/backend/build/uim-abap-compiler-platform-service /build/backend/build/uim-abap-compiler-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8093
# Built-in login: set ABAPCOMPILER_JWT_SECRET (>= 32 characters) and ABAPCOMPILER_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (ABAPCOMPILER_MONGO_URI).
ENV ABAPCOMPILER_HOST=0.0.0.0 \
    ABAPCOMPILER_PORT=8093 \
    ABAPCOMPILER_STORAGE=sqlite \
    ABAPCOMPILER_DATABASE_FILE=/data/abap-compiler.db \
    ABAPCOMPILER_DATA_FILE=/data/abap-compiler.json \
    ABAPCOMPILER_FILE_STORAGE_DIR=/data/files \
    ABAPCOMPILER_FRONTEND_DIR=/app/frontend \
    ABAPCOMPILER_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8093/health || exit 1

CMD ["./uim-abap-compiler-platform-service"]
