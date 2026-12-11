# Build context: the customer-identity directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/customer-identity .
#   docker run -p 8138:8138 -e CUSTOMER_IDENTITY_JWT_SECRET=... -e CUSTOMER_IDENTITY_ADMIN_PASSWORD=... -v customer-identity-data:/data uim-platform/customer-identity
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
COPY --from=build /build/backend/build/uim-customer-identity-platform-service /build/backend/build/uim-customer-identity-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8138
# Built-in login: set CUSTOMER_IDENTITY_JWT_SECRET (>= 32 characters) and CUSTOMER_IDENTITY_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (CUSTOMER_IDENTITY_MONGO_URI).
ENV CUSTOMER_IDENTITY_HOST=0.0.0.0 \
    CUSTOMER_IDENTITY_PORT=8138 \
    CUSTOMER_IDENTITY_STORAGE=sqlite \
    CUSTOMER_IDENTITY_DATABASE_FILE=/data/customer-identity.db \
    CUSTOMER_IDENTITY_DATA_FILE=/data/customer-identity.json \
    CUSTOMER_IDENTITY_FRONTEND_DIR=/app/frontend \
    CUSTOMER_IDENTITY_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8138/health || exit 1

CMD ["./uim-customer-identity-platform-service"]
