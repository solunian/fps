FROM debian:bookworm-slim

ARG GODOT_VERSION=4.7.2-stable

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    unzip \
    libstdc++6 \
    libfontconfig1 \
    libxcursor1 \
    libxinerama1 \
    libxi6 \
    libxrandr2 \
    libgl1 \
    && rm -rf /var/lib/apt/lists/*

# Auto-select matching Godot Linux build for x86_64 or ARM64 (Oracle Cloud Ampere A1).
RUN ARCH="$(uname -m)" && \
    if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then \
      GODOT_ZIP="Godot_v${GODOT_VERSION}_linux.arm64.zip"; \
      GODOT_BIN_NAME="Godot_v${GODOT_VERSION}_linux.arm64"; \
    else \
      GODOT_ZIP="Godot_v${GODOT_VERSION}_linux.x86_64.zip"; \
      GODOT_BIN_NAME="Godot_v${GODOT_VERSION}_linux.x86_64"; \
    fi && \
    curl -fsSL "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${GODOT_ZIP}" -o /tmp/godot.zip && \
    unzip -q /tmp/godot.zip -d /opt/godot && \
    mv "/opt/godot/${GODOT_BIN_NAME}" /usr/local/bin/godot && \
    chmod +x /usr/local/bin/godot && \
    rm -rf /tmp/godot.zip /opt/godot

WORKDIR /app
COPY . /app
RUN chmod +x /app/cloud/dedicated/start.sh

ENV FPS_MODE=competitive
ENV FPS_MAP=ascent
ENV FPS_PORT=27015
ENV FPS_MAX_PLAYERS=10
ENV FPS_TRANSPORT=enet
ENV FPS_ONLINE=1
ENV FPS_PUBLIC=1
ENV FPS_SERVER_NAME="FPS Free-Tier Server"
ENV FPS_PUBLIC_HOST=""
ENV FPS_WS_URL=""
ENV FPS_REGISTRY_URL=""

EXPOSE 27015/udp
EXPOSE 27015/tcp

ENTRYPOINT ["/app/cloud/dedicated/start.sh"]
