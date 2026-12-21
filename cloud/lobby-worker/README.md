# FPS Online Lobby & Relay (Cloudflare Workers Free Tier)

A zero-cost, zero-credit-card backend powering:

1. **Online Server Browser** (`GET /api/rooms`)
2. **6-Character Room Join Codes** (`POST /api/rooms`, `GET /api/rooms/:code`)
3. **Host Heartbeats & Cleanup** (`POST /api/rooms/:code/heartbeat`, `DELETE /api/rooms/:code`)
4. **Zero-Port-Forward WebSocket Relay** (`wss://<your-worker>/api/relay/:code`) using SQLite-backed Durable Objects + the WebSocket Hibernation API.

## Free-Tier Limits (Cloudflare Workers Free Plan)

- **100,000 requests/day** (incoming WebSocket messages are billed 20:1, **outgoing WS messages are free**)
- **5 GB SQLite storage**
- **13,000 GB-seconds/day** Durable Object compute
- No credit card required.

For heavy competitive matches, prefer **Direct ENet + UPnP** or a **dedicated server on Oracle Cloud Always Free** (see `../dedicated/README.md`) — those use only tiny directory heartbeats (~4 req/min per server) and **zero** relay quota!

## Deploy in 2 Minutes

```bash
cd cloud/lobby-worker
npm install
npx wrangler login
npm run deploy
```

Wrangler prints your live URL, e.g.:

```text
https://fps-online-lobby.<your-subdomain>.workers.dev
```

## Configure the Game

1. In FPS: **Main Menu → Online → Host Online** (or **Settings**), paste your Worker URL into **Registry URL** (`https://fps-online-lobby.<your-subdomain>.workers.dev`).
2. Or pass it to a dedicated server via `--registry-url` or `FPS_REGISTRY_URL` env var.

## Local Development

```bash
cd cloud/lobby-worker
npm run dev
# Then use http://127.0.0.1:8787 as your Registry URL in FPS
```

## Verify TypeScript Types

```bash
cd cloud/lobby-worker
npm run typecheck
```
