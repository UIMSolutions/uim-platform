# Build context: the health-fhir directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/health-fhir .
#   docker run -p 8097:8097 -e HEALTHFHIR_JWT_SECRET=... -e HEALTHFHIR_ADMIN_PASSWORD=... -v health-fhir-data:/data uim-platform/health-fhir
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
COPY --from=build /build/backend/build/uim-health-fhir-platform-service /build/backend/build/uim-health-fhir-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8097
# Built-in login: set HEALTHFHIR_JWT_SECRET (>= 32 characters) and HEALTHFHIR_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# The FHIR R4 API is served under /fhir/R4, OData under /odata/v4/health-fhir.
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (HEALTHFHIR_MONGO_URI).
ENV HEALTHFHIR_HOST=0.0.0.0 \
    HEALTHFHIR_PORT=8097 \
    HEALTHFHIR_STORAGE=sqlite \
    HEALTHFHIR_DATABASE_FILE=/data/health-fhir.db \
    HEALTHFHIR_DATA_FILE=/data/health-fhir.json \
    HEALTHFHIR_FILE_STORAGE_DIR=/data/files \
    HEALTHFHIR_FRONTEND_DIR=/app/frontend \
    HEALTHFHIR_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8097/health || exit 1

CMD ["./uim-health-fhir-platform-service"]
