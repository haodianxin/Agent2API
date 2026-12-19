
# Agent2API - Pxxl compatible Dockerfile
# Build context: repository root

FROM docker.io/library/rust:1-bookworm

WORKDIR /build

# Use Git CLI to fetch Cargo git dependencies
ENV CARGO_NET_GIT_FETCH_WITH_CLI=true

# Install system dependencies
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
       ca-certificates \
       curl \
       tzdata \
       git \
       gcc \
       g++ \
       make \
       pkg-config \
    && rm -rf /var/lib/apt/lists/*

# Copy Cargo manifests
COPY desktop-tauri/src-tauri/Cargo.toml \
     desktop-tauri/src-tauri/Cargo.lock \
     src-tauri/

COPY desktop-tauri/src-tauri/.cargo/config.toml \
     src-tauri/.cargo/config.toml

COPY desktop-tauri/src-tauri/server/Cargo.toml \
     src-tauri/server/

# Create temporary source files for dependency caching
RUN mkdir -p src-tauri/server/src/bin src-tauri/src \
    && echo "" > src-tauri/server/src/lib.rs \
    && echo "fn main() {}" > src-tauri/server/src/bin/agent2api-server.rs \
    && echo "" > src-tauri/src/lib.rs \
    && echo "fn main() {}" > src-tauri/src/main.rs

# Compile dependencies
WORKDIR /build/src-tauri

RUN cargo build --locked --release -p agent2api-server

# Copy actual server source
WORKDIR /build

COPY desktop-tauri/src-tauri/server/src \
     src-tauri/server/src

COPY desktop-tauri/src-tauri/server/build.rs \
     src-tauri/server/

COPY desktop-tauri/src-tauri/server/assets \
     src-tauri/server/assets

# Copy UI assets required by include_str! and include_bytes!
COPY desktop-tauri/ui ui

# Build actual application
WORKDIR /build/src-tauri

RUN find server/src -type f -exec touch {} + \
    && touch server/build.rs \
    && cargo build --locked --release -p agent2api-server \
    && cp target/release/agent2api-server /usr/local/bin/agent2api-server

# Runtime directory
WORKDIR /app

# Agent2API configuration
ENV AGENT2API_HOST=0.0.0.0 \
    AGENT2API_PROXY_HOME=/data \
    AGENT2API_UI_DIR=/app/ui \
    AGENT2API_CAPTCHA_ENABLED=1 \
    AGENT2API_SELF_UPDATE=0 \
    TZ=Asia/Shanghai

# Copy UI resources
COPY desktop-tauri/ui /app/ui

# Copy license files
COPY LICENSE /app/LICENSE
COPY licenses/ /app/licenses/

# Persistent data directory
VOLUME ["/data"]

# Default application port
EXPOSE 3065

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD curl --noproxy '*' -fsS \
    "http://127.0.0.1:${AGENT2API_PROXY_PORT:-3065}/health" || exit 1

# Start Agent2API
ENTRYPOINT ["/usr/local/bin/agent2api-server"]
