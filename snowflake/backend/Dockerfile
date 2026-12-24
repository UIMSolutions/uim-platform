# Build context: the snowflake directory (backend + frontend):
#   docker build -f backend/Dockerfile -t uim-platform/snowflake .
#   docker run -p 8100:8100 -e SNOWFLAKE_JWT_SECRET=... -e SNOWFLAKE_ADMIN_PASSWORD=... -v snowflake-data:/data uim-platform/snowflake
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
COPY --from=build /build/backend/build/uim-snowflake-platform-service /build/backend/build/uim-snowflake-cli ./
COPY backend/config ./config
COPY frontend ./frontend
USER appuser

EXPOSE 8100
# Built-in login: set SNOWFLAKE_JWT_SECRET (>= 32 characters) and SNOWFLAKE_ADMIN_PASSWORD,
# e.g. from a Kubernetes secret (see k8s/secret.example.yaml).
# Storage: sqlite (default here, volume /data) | file | memory | mongodb (SNOWFLAKE_MONGO_URI).
ENV SNOWFLAKE_HOST=0.0.0.0 \
    SNOWFLAKE_PORT=8100 \
    SNOWFLAKE_STORAGE=sqlite \
    SNOWFLAKE_DATABASE_FILE=/data/snowflake.db \
    SNOWFLAKE_DATA_FILE=/data/snowflake.json \
    SNOWFLAKE_FRONTEND_DIR=/app/frontend \
    SNOWFLAKE_AUTH_MODE=jwt
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8100/health || exit 1

CMD ["./uim-snowflake-platform-service"]
