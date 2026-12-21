# FPS Free-Tier Dedicated Server & Web Hosting Guide

This folder runs the game as a **headless authoritative server** on free-tier cloud VMs — giving you **real UDP ENet latency**, **public IPv4**, and **zero relay quota usage**.

## Option 1: Oracle Cloud "Always Free" VM (Best for Desktop UDP/ENet)

Oracle Cloud's Always Free tier offers up to **4 Ampere A1 ARM OCPUs, 24 GB RAM, and 10 TB/month outbound bandwidth** with a public IPv4 address.

1. Create an **Ubuntu 22.04 / 24.04 ARM64** (`VM.Standard.A1.Flex`) instance.
2. In **VCN → Security Lists → Ingress Rules**, add:
   - **UDP** port `27015` from `0.0.0.0/0` (ENet game traffic)
   - (Optional for Web clients) **TCP** port `27015` from `0.0.0.0/0` (WebSocket traffic when `FPS_TRANSPORT=ws`)
3. Open the host firewall on the VM:
   ```bash
   sudo iptables -I INPUT -p udp --dport 27015 -j ACCEPT
   sudo iptables -I INPUT -p tcp --dport 27015 -j ACCEPT
   ```
4. Install Docker & launch the server (auto-detects ARM64/x86_64 Godot binary):
   ```bash
   git clone <your-repo-url> fps && cd fps/cloud/dedicated
   FPS_REGISTRY_URL="https://fps-online-lobby.<your-subdomain>.workers.dev" \
   FPS_PUBLIC_HOST="<your-vm-public-ip>" \
   FPS_SERVER_NAME="EU/US Always Free #1" \
   docker compose up -d --build
   ```
5. The server automatically registers itself with your Cloudflare Worker directory, receives a 6-character join code, and sends heartbeats every 15 seconds.

## Option 2: Web (HTML5/WASM) Clients via Cloudflare Pages (Free)

1. Export the **Web** preset to `builds/web/`.
2. The included `builds/web/_headers` file sets the required `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` headers for Godot Web threads.
3. Deploy `builds/web/` to **Cloudflare Pages** (Free tier, unlimited static bandwidth):
   ```bash
   npx wrangler pages deploy builds/web --project-name fps-web
   ```
4. Web players can join:
   - Any **Cloud Relay** lobby (no dedicated server required), or
   - A dedicated server running `FPS_TRANSPORT=ws` behind HTTPS/TLS (e.g. Caddy free auto-TLS on your Oracle VM with `FPS_WS_URL="wss://play.yourdomain.com"`).
   - Note: `docker-compose.yml` publishes `FPS_PORT` on both UDP and TCP so switching `FPS_TRANSPORT=ws` works out of the box.

## Environment Variables

| Variable | Default | Purpose |
| --- | --- | --- |
| `FPS_MODE` | `competitive` | `competitive`, `quick`, `skirmish`, or `deathmatch` |
| `FPS_MAP` | `ascent` | Map ID (`ascent`, `warehouse`, `arena`, etc.) |
| `FPS_PORT` | `27015` | UDP port (ENet) or TCP port (WebSocket) |
| `FPS_MAX_PLAYERS` | `10` | Max players (`2`–`10`) |
| `FPS_TRANSPORT` | `enet` | `enet` (lowest latency) or `ws` (browser-compatible) |
| `FPS_ONLINE` | `1` | `1` registers with the online directory |
| `FPS_PUBLIC` | `1` | `1` lists in server browser, `0` code-only private |
| `FPS_SERVER_NAME` | `FPS Always Free Server` | Display name in browser |
| `FPS_PUBLIC_HOST` | *(auto)* | Explicit public IP/hostname for ENet |
| `FPS_WS_URL` | *(empty)* | Public `wss://...` URL when `FPS_TRANSPORT=ws` |
| `FPS_REGISTRY_URL` | *(empty)* | Your Cloudflare Worker URL |
