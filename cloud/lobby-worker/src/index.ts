import { DurableObject } from "cloudflare:workers";

export interface Env {
  LOBBY_DIRECTORY: DurableObjectNamespace<LobbyDirectoryDO>;
  RELAY_ROOM: DurableObjectNamespace<RelayRoomDO>;
  ROOM_TTL_MS?: string;
  MAX_PUBLIC_ROOMS?: string;
  MAX_TOTAL_ROOMS?: string;
  MAX_RELAY_PEERS?: string;
  MAX_PACKET_BYTES?: string;
}

type TransportKind = "enet" | "ws" | "relay";

type RoomRow = {
  code: string;
  name: string;
  host: string;
  port: number;
  ws_url: string;
  transport: TransportKind;
  mode: number;
  map: string;
  players: number;
  max_players: number;
  is_public: number;
  is_dedicated: number;
  version: string;
  host_token: string;
  created_at: number;
  updated_at: number;
};

interface WsAttachment {
  role: "host" | "client";
  peerId: number;
  token?: string;
  handled?: boolean;
}

// Binary relay frame opcodes (must match networking/ws_relay_peer.gd).
const OP_DATA = 0x01;
const OP_ASSIGN_ID = 0x02;
const OP_PEER_JOINED = 0x03;
const OP_PEER_LEFT = 0x04;
const OP_DISCONNECT_PEER = 0x05;
const OP_ROOM_CLOSED = 0x06;
const OP_PING = 0x07;
const OP_PONG = 0x08;
const DATA_HEADER_SIZE = 7; // opcode:u8 + peer_id:s32(LE) + channel:u8 + mode:u8

// Unambiguous Crockford-like alphabet (no 0/O/1/I/L).
const CODE_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";
const CODE_LENGTH = 6;
const CODE_RE = /^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$/;

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, X-Host-Token",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

function clampInt(val: unknown, min: number, max: number, fallback: number): number {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}

function cleanString(val: unknown, maxLen: number, fallback = ""): string {
  if (typeof val !== "string") return fallback;
  return val.trim().slice(0, maxLen);
}

function normalizeTransport(val: unknown): TransportKind {
  const s = typeof val === "string" ? val.trim().toLowerCase() : "";
  if (s === "ws" || s === "websocket") return "ws";
  if (s === "relay") return "relay";
  return "enet";
}

function normalizeCode(raw: string): string {
  return raw.trim().toUpperCase();
}

function generateCode(): string {
  const bytes = new Uint8Array(CODE_LENGTH);
  crypto.getRandomValues(bytes);
  let out = "";
  for (let i = 0; i < CODE_LENGTH; i++) {
    out += CODE_ALPHABET[bytes[i] % CODE_ALPHABET.length];
  }
  return out;
}

function generateToken(): string {
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length || a.length === 0) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function publicRoomView(row: RoomRow, origin: string): Record<string, unknown> {
  const wsOrigin = origin.replace(/^https:\/\//i, "wss://").replace(/^http:\/\//i, "ws://");
  return {
    code: row.code,
    name: row.name,
    host: row.host,
    port: row.port,
    ws_url: row.ws_url,
    relay_url: row.transport === "relay" ? `${wsOrigin}/api/relay/${row.code}` : "",
    transport: row.transport,
    mode: row.mode,
    map: row.map,
    players: row.players,
    max_players: row.max_players,
    is_public: row.is_public === 1,
    is_dedicated: row.is_dedicated === 1,
    version: row.version,
    updated_at: row.updated_at,
  };
}

function buildCtrlFrame(opcode: number, value: number): ArrayBuffer {
  const buf = new ArrayBuffer(5);
  const view = new DataView(buf);
  view.setUint8(0, opcode);
  view.setUint32(1, value >>> 0, true);
  return buf;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    if (path === "/health" && request.method === "GET") {
      return jsonResponse({ ok: true, service: "fps-online-lobby", ts: Date.now() });
    }

    // Room directory endpoints -> singleton SQLite Durable Object.
    if (path === "/api/rooms" || path.startsWith("/api/rooms/")) {
      const dirId = env.LOBBY_DIRECTORY.idFromName("global");
      const dirStub = env.LOBBY_DIRECTORY.get(dirId);
      const clientIp = request.headers.get("CF-Connecting-IP") || "";
      const forwardHeaders = new Headers(request.headers);
      forwardHeaders.set("X-Client-IP", clientIp);
      forwardHeaders.set("X-Public-Origin", url.origin);
      return dirStub.fetch(
        new Request(request.url, {
          method: request.method,
          headers: forwardHeaders,
          body: request.method === "GET" || request.method === "DELETE" ? undefined : request.body,
        }),
      );
    }

    // WebSocket room relay endpoint -> per-room SQLite Durable Object (Hibernation API).
    const relayMatch = path.match(/^\/api\/relay\/([A-Za-z0-9]+)$/);
    if (relayMatch && request.method === "GET") {
      const code = normalizeCode(relayMatch[1]);
      if (!CODE_RE.test(code)) {
        return jsonResponse({ error: "Invalid room code" }, 400);
      }

      const upgrade = request.headers.get("Upgrade");
      if (!upgrade || upgrade.toLowerCase() !== "websocket") {
        return jsonResponse({ error: "Expected WebSocket upgrade" }, 426);
      }

      // Verify room exists (and host token if joining as host).
      const role = (url.searchParams.get("role") || "client").toLowerCase();
      const token = url.searchParams.get("token") || "";
      const dirStub = env.LOBBY_DIRECTORY.get(env.LOBBY_DIRECTORY.idFromName("global"));
      const verifyUrl = new URL(`${url.origin}/internal/verify/${code}`);
      verifyUrl.searchParams.set("role", role);
      if (token) verifyUrl.searchParams.set("token", token);
      const verifyRes = await dirStub.fetch(verifyUrl.toString());
      const verifyData = (await verifyRes.json().catch(() => null)) as Record<string, unknown> | null;
      if (!verifyRes.ok) {
        return jsonResponse(verifyData ?? { error: "Room unavailable" }, verifyRes.status);
      }

      const maxPlayers = clampInt(verifyData?.max_players, 2, 10, 10);
      const isDedicated = verifyData?.is_dedicated === true ? "1" : "0";
      const relayStub = env.RELAY_ROOM.get(env.RELAY_ROOM.idFromName(code));
      const relayReqHeaders = new Headers(request.headers);
      relayReqHeaders.set("X-Relay-Role", role === "host" ? "host" : "client");
      relayReqHeaders.set("X-Relay-Token", token);
      relayReqHeaders.set("X-Room-Code", code);
      relayReqHeaders.set("X-Max-Players", String(maxPlayers));
      relayReqHeaders.set("X-Is-Dedicated", isDedicated);
      return relayStub.fetch(
        new Request(request.url, {
          method: "GET",
          headers: relayReqHeaders,
        }),
      );
    }

    return jsonResponse({ error: "Not found" }, 404);
  },
} satisfies ExportedHandler<Env>;

export class LobbyDirectoryDO extends DurableObject<Env> {
  private readonly roomTtlMs: number;
  private readonly maxPublicRooms: number;
  private readonly maxTotalRooms: number;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    this.roomTtlMs = clampInt(env.ROOM_TTL_MS, 10_000, 300_000, 45_000);
    this.maxPublicRooms = clampInt(env.MAX_PUBLIC_ROOMS, 10, 1000, 200);
    this.maxTotalRooms = clampInt(env.MAX_TOTAL_ROOMS, this.maxPublicRooms, 5000, 1000);

    this.ctx.storage.sql.exec(`
      CREATE TABLE IF NOT EXISTS rooms (
        code TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        host TEXT NOT NULL,
        port INTEGER NOT NULL,
        ws_url TEXT NOT NULL,
        transport TEXT NOT NULL,
        mode INTEGER NOT NULL,
        map TEXT NOT NULL,
        players INTEGER NOT NULL,
        max_players INTEGER NOT NULL,
        is_public INTEGER NOT NULL,
        is_dedicated INTEGER NOT NULL,
        version TEXT NOT NULL,
        host_token TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
      CREATE INDEX IF NOT EXISTS idx_rooms_updated ON rooms(updated_at);
    `);
  }

  private pruneExpired(now: number): void {
    const cutoff = now - this.roomTtlMs;
    this.ctx.storage.sql.exec("DELETE FROM rooms WHERE updated_at < ?", cutoff);
  }

  private getRoom(code: string): RoomRow | null {
    const rows = this.ctx.storage.sql
      .exec<RoomRow>("SELECT * FROM rooms WHERE code = ? LIMIT 1", code)
      .toArray();
    return rows.length > 0 ? rows[0] : null;
  }

  private allocateCode(): string {
    for (let attempt = 0; attempt < 24; attempt++) {
      const code = generateCode();
      if (!this.getRoom(code)) return code;
    }
    throw new Error("Failed to allocate unique room code");
  }

  private async closeRelayRoom(code: string): Promise<void> {
    try {
      const relayStub = this.env.RELAY_ROOM.get(this.env.RELAY_ROOM.idFromName(code));
      await relayStub.fetch("https://internal/internal/close", { method: "POST" });
    } catch {
      // Best-effort relay shutdown; room row is already deleted.
    }
  }

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    const path = url.pathname;
    const now = Date.now();
    const origin = request.headers.get("X-Public-Origin") || url.origin;
    this.pruneExpired(now);

    // Internal relay verification (never routed directly from outside).
    const verifyMatch = path.match(/^\/internal\/verify\/([A-Z0-9]+)$/);
    if (verifyMatch) {
      const code = verifyMatch[1];
      const room = this.getRoom(code);
      if (!room) {
        return jsonResponse({ error: "Room not found or expired" }, 404);
      }
      if (room.transport !== "relay") {
        return jsonResponse({ error: "Room does not use cloud relay" }, 400);
      }
      const role = url.searchParams.get("role") || "client";
      if (role === "host") {
        const token = url.searchParams.get("token") || "";
        if (!safeEqual(token, room.host_token)) {
          return jsonResponse({ error: "Invalid host token" }, 403);
        }
      }
      return jsonResponse({
        ok: true,
        code: room.code,
        max_players: room.max_players,
        is_dedicated: room.is_dedicated === 1,
      });
    }

    // GET /api/rooms — list active public rooms.
    if (path === "/api/rooms" && request.method === "GET") {
      const rows = this.ctx.storage.sql
        .exec<RoomRow>(
          `SELECT * FROM rooms
           WHERE is_public = 1
           ORDER BY is_dedicated DESC, players DESC, updated_at DESC
           LIMIT ?`,
          this.maxPublicRooms,
        )
        .toArray();
      return jsonResponse({
        rooms: rows.map((r) => publicRoomView(r, origin)),
        server_time: now,
        ttl_ms: this.roomTtlMs,
      });
    }

    // POST /api/rooms — create a room and issue a 6-char join code + host_token.
    if (path === "/api/rooms" && request.method === "POST") {
      let rawBody: unknown;
      try {
        rawBody = await request.json();
      } catch {
        return jsonResponse({ error: "Invalid JSON body" }, 400);
      }
      if (!rawBody || typeof rawBody !== "object" || Array.isArray(rawBody)) {
        return jsonResponse({ error: "JSON body must be an object" }, 400);
      }
      const body = rawBody as Record<string, unknown>;

      const transport = normalizeTransport(body.transport);
      const clientIp = cleanString(request.headers.get("X-Client-IP"), 64);
      let host = cleanString(body.host, 128);
      if (!host && transport === "enet") {
        host = clientIp;
      }
      const wsUrl = cleanString(body.ws_url, 256);
      if (transport === "enet" && !host) {
        return jsonResponse({ error: "Could not determine host IP for direct ENet room" }, 400);
      }
      if (transport === "ws" && !wsUrl.startsWith("ws://") && !wsUrl.startsWith("wss://")) {
        return jsonResponse({ error: "ws_url must start with ws:// or wss://" }, 400);
      }

      const countRows = this.ctx.storage.sql
        .exec<{ cnt: number }>("SELECT COUNT(*) AS cnt FROM rooms")
        .toArray();
      const totalRooms = countRows.length > 0 ? Number(countRows[0].cnt) : 0;
      if (totalRooms >= this.maxTotalRooms) {
        return jsonResponse({ error: "Lobby directory is full, please try again later" }, 503);
      }

      const code = this.allocateCode();
      const hostToken = generateToken();
      const name = cleanString(body.name, 48, "FPS Online Match");
      const port = clampInt(body.port, 1, 65535, 27015);
      const mode = clampInt(body.mode, 0, 10, 0);
      const map = cleanString(body.map, 32, "ascent");
      const maxPlayers = clampInt(body.max_players, 2, 10, 4);
      const players = clampInt(body.players, 0, maxPlayers, 1);
      const isPublic = body.is_public === false ? 0 : 1;
      const isDedicated = body.is_dedicated === true ? 1 : 0;
      const version = cleanString(body.version, 24, "1.0.0");

      this.ctx.storage.sql.exec(
        `INSERT INTO rooms (
          code, name, host, port, ws_url, transport, mode, map,
          players, max_players, is_public, is_dedicated, version,
          host_token, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        code,
        name,
        host,
        port,
        wsUrl,
        transport,
        mode,
        map,
        players,
        maxPlayers,
        isPublic,
        isDedicated,
        version,
        hostToken,
        now,
        now,
      );

      const created = this.getRoom(code)!;
      return jsonResponse(
        {
          room: publicRoomView(created, origin),
          host_token: hostToken,
          ttl_ms: this.roomTtlMs,
        },
        201,
      );
    }

    // GET /api/rooms/:code
    const roomMatch = path.match(/^\/api\/rooms\/([A-Za-z0-9]+)$/);
    if (roomMatch && request.method === "GET") {
      const code = normalizeCode(roomMatch[1]);
      if (!CODE_RE.test(code)) {
        return jsonResponse({ error: "Invalid room code format" }, 400);
      }
      const room = this.getRoom(code);
      if (!room) {
        return jsonResponse({ error: "Room not found or expired" }, 404);
      }
      return jsonResponse({ room: publicRoomView(room, origin) });
    }

    // DELETE /api/rooms/:code
    if (roomMatch && request.method === "DELETE") {
      const code = normalizeCode(roomMatch[1]);
      const room = this.getRoom(code);
      if (!room) {
        return jsonResponse({ ok: true, deleted: false });
      }
      const token = request.headers.get("X-Host-Token") || url.searchParams.get("token") || "";
      if (!safeEqual(token, room.host_token)) {
        return jsonResponse({ error: "Invalid host token" }, 403);
      }
      this.ctx.storage.sql.exec("DELETE FROM rooms WHERE code = ?", code);
      if (room.transport === "relay") {
        await this.closeRelayRoom(code);
      }
      return jsonResponse({ ok: true, deleted: true });
    }

    // POST /api/rooms/:code/heartbeat
    const hbMatch = path.match(/^\/api\/rooms\/([A-Za-z0-9]+)\/heartbeat$/);
    if (hbMatch && request.method === "POST") {
      const code = normalizeCode(hbMatch[1]);
      const room = this.getRoom(code);
      if (!room) {
        return jsonResponse({ error: "Room not found or expired" }, 404);
      }

      let body: Record<string, unknown> = {};
      const rawText = await request.text();
      if (rawText.trim().length > 0) {
        let parsed: unknown;
        try {
          parsed = JSON.parse(rawText);
        } catch {
          return jsonResponse({ error: "Invalid JSON body" }, 400);
        }
        if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
          return jsonResponse({ error: "JSON body must be an object" }, 400);
        }
        body = parsed as Record<string, unknown>;
      }

      const token =
        request.headers.get("X-Host-Token") ||
        (typeof body.host_token === "string" ? body.host_token : "");
      if (!safeEqual(token, room.host_token)) {
        return jsonResponse({ error: "Invalid host token" }, 403);
      }

      const name = body.name !== undefined ? cleanString(body.name, 48, room.name) : room.name;
      const mode = body.mode !== undefined ? clampInt(body.mode, 0, 10, room.mode) : room.mode;
      const map = body.map !== undefined ? cleanString(body.map, 32, room.map) : room.map;
      const maxPlayers =
        body.max_players !== undefined
          ? clampInt(body.max_players, 2, 10, room.max_players)
          : room.max_players;
      const players =
        body.players !== undefined ? clampInt(body.players, 0, maxPlayers, room.players) : room.players;
      const isPublic =
        body.is_public !== undefined ? (body.is_public ? 1 : 0) : room.is_public;

      this.ctx.storage.sql.exec(
        `UPDATE rooms
         SET name = ?, mode = ?, map = ?, players = ?, max_players = ?, is_public = ?, updated_at = ?
         WHERE code = ?`,
        name,
        mode,
        map,
        players,
        maxPlayers,
        isPublic,
        now,
        code,
      );

      const updated = this.getRoom(code)!;
      return jsonResponse({ ok: true, room: publicRoomView(updated, origin), ttl_ms: this.roomTtlMs });
    }

    return jsonResponse({ error: "Not found" }, 404);
  }
}

export class RelayRoomDO extends DurableObject<Env> {
  private readonly maxPeers: number;
  private readonly maxPacketBytes: number;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    this.maxPeers = clampInt(env.MAX_RELAY_PEERS, 2, 32, 16);
    this.maxPacketBytes = clampInt(env.MAX_PACKET_BYTES, 1024, 131_072, 65_536);

    this.ctx.storage.sql.exec(`
      CREATE TABLE IF NOT EXISTS meta (
        key TEXT PRIMARY KEY,
        val TEXT NOT NULL
      );
    `);
  }

  private getMeta(key: string): string | null {
    const rows = this.ctx.storage.sql
      .exec<{ val: string }>("SELECT val FROM meta WHERE key = ? LIMIT 1", key)
      .toArray();
    return rows.length > 0 ? rows[0].val : null;
  }

  private setMeta(key: string, val: string): void {
    this.ctx.storage.sql.exec(
      "INSERT INTO meta (key, val) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET val = excluded.val",
      key,
      val,
    );
  }

  private nextPeerId(): number {
    const cur = clampInt(this.getMeta("next_peer_id"), 2, 1_000_000_000, 2);
    this.setMeta("next_peer_id", String(cur + 1));
    return cur;
  }

  private getAttachment(ws: WebSocket): WsAttachment | null {
    try {
      return ws.deserializeAttachment() as WsAttachment | null;
    } catch {
      return null;
    }
  }

  private markHandled(ws: WebSocket, att: WsAttachment): void {
    try {
      ws.serializeAttachment({ ...att, handled: true } satisfies WsAttachment);
    } catch {
      // ignore if socket is already finalized
    }
  }

  private trySend(ws: WebSocket, data: ArrayBuffer | ArrayBufferView | string): boolean {
    if (ws.readyState !== WebSocket.OPEN) {
      return false;
    }
    try {
      ws.send(data);
      return true;
    } catch {
      return false;
    }
  }

  private closeAllClients(reason: string): void {
    const closedFrame = new Uint8Array([OP_ROOM_CLOSED]);
    for (const cws of this.getClientSockets()) {
      const catt = this.getAttachment(cws);
      if (catt) {
        this.markHandled(cws, catt);
      }
      this.trySend(cws, closedFrame);
      try {
        cws.close(1000, reason);
      } catch {
        // ignore
      }
    }
  }

  private closeRoom(reason: string): void {
    const closedFrame = new Uint8Array([OP_ROOM_CLOSED]);
    for (const hws of this.ctx.getWebSockets("host")) {
      const hatt = this.getAttachment(hws);
      if (hatt) {
        this.markHandled(hws, hatt);
      }
      this.trySend(hws, closedFrame);
      try {
        hws.close(1000, reason);
      } catch {
        // ignore
      }
    }
    this.closeAllClients(reason);
  }

  private getHostSocket(): WebSocket | null {
    for (const ws of this.ctx.getWebSockets("host")) {
      if (ws.readyState !== WebSocket.OPEN) continue;
      const att = this.getAttachment(ws);
      if (att?.handled) continue;
      return ws;
    }
    return null;
  }

  private getClientSockets(): WebSocket[] {
    return this.ctx.getWebSockets("client").filter((ws) => {
      if (ws.readyState !== WebSocket.OPEN) return false;
      const att = this.getAttachment(ws);
      return !att?.handled;
    });
  }

  private findClientByPeerId(peerId: number): WebSocket | null {
    for (const ws of this.getClientSockets()) {
      const att = this.getAttachment(ws);
      if (att && att.peerId === peerId) {
        return ws;
      }
    }
    return null;
  }

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname === "/internal/close" && request.method === "POST") {
      this.closeRoom("Room closed");
      return jsonResponse({ ok: true });
    }

    const role = request.headers.get("X-Relay-Role") === "host" ? "host" : "client";
    const pair = new WebSocketPair();
    const clientWs = pair[0];
    const serverWs = pair[1];

    if (role === "host") {
      // Replace any stale/existing host sockets without triggering room teardown.
      for (const existingHost of this.ctx.getWebSockets("host")) {
        const existingAtt = this.getAttachment(existingHost);
        if (existingAtt) {
          this.markHandled(existingHost, existingAtt);
        }
        try {
          existingHost.close(1000, "Host reconnected");
        } catch {
          // ignore
        }
      }
      const hostAtt: WsAttachment = { role: "host", peerId: 1 };
      this.ctx.acceptWebSocket(serverWs, ["host"]);
      serverWs.serializeAttachment(hostAtt);
      if (!this.trySend(serverWs, buildCtrlFrame(OP_ASSIGN_ID, 1))) {
        this.markHandled(serverWs, hostAtt);
        try {
          serverWs.close(1011, "Failed to initialize host socket");
        } catch {
          // ignore
        }
        return new Response(null, { status: 101, webSocket: clientWs });
      }

      // Notify host about any already-connected clients (if host reconnected).
      for (const cws of this.getClientSockets()) {
        const att = this.getAttachment(cws);
        if (att && att.peerId >= 2) {
          if (!this.trySend(serverWs, buildCtrlFrame(OP_PEER_JOINED, att.peerId))) {
            break;
          }
        }
      }
      return new Response(null, { status: 101, webSocket: clientWs });
    }

    // Client connection.
    const rawMaxPlayers = request.headers.get("X-Max-Players");
    const isDedicated = request.headers.get("X-Is-Dedicated") === "1";
    const effectiveMaxClients =
      rawMaxPlayers !== null
        ? Math.min(
            this.maxPeers,
            isDedicated
              ? clampInt(rawMaxPlayers, 2, 32, this.maxPeers)
              : Math.max(1, clampInt(rawMaxPlayers, 2, 32, this.maxPeers) - 1),
          )
        : this.maxPeers;
    const clients = this.getClientSockets();
    if (clients.length >= effectiveMaxClients) {
      return jsonResponse({ error: "Room is full" }, 403);
    }
    const hostWs = this.getHostSocket();
    if (!hostWs) {
      return jsonResponse({ error: "Host is not connected to relay" }, 404);
    }

    const peerId = this.nextPeerId();
    const clientAtt: WsAttachment = { role: "client", peerId };
    this.ctx.acceptWebSocket(serverWs, ["client"]);
    serverWs.serializeAttachment(clientAtt);

    if (!this.trySend(serverWs, buildCtrlFrame(OP_ASSIGN_ID, peerId))) {
      this.markHandled(serverWs, clientAtt);
      try {
        serverWs.close(1011, "Failed to assign peer ID");
      } catch {
        // ignore
      }
      return new Response(null, { status: 101, webSocket: clientWs });
    }
    if (!this.trySend(hostWs, buildCtrlFrame(OP_PEER_JOINED, peerId))) {
      this.trySend(serverWs, new Uint8Array([OP_ROOM_CLOSED]));
      this.markHandled(serverWs, clientAtt);
      try {
        serverWs.close(1011, "Host unavailable");
      } catch {
        // ignore
      }
    }

    return new Response(null, { status: 101, webSocket: clientWs });
  }

  async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
    if (!(message instanceof ArrayBuffer)) {
      return;
    }
    if (message.byteLength < 1 || message.byteLength > this.maxPacketBytes + DATA_HEADER_SIZE) {
      return;
    }

    const view = new DataView(message);
    const opcode = view.getUint8(0);

    // Lightweight ping/pong keepalive (no allocation overhead).
    if (opcode === OP_PING && message.byteLength >= 5) {
      const pong = new Uint8Array(5);
      pong[0] = OP_PONG;
      pong.set(new Uint8Array(message, 1, 4), 1);
      this.trySend(ws, pong);
      return;
    }

    const att = this.getAttachment(ws);
    if (!att || att.handled) return;

    if (opcode === OP_DISCONNECT_PEER && att.role === "host" && message.byteLength >= 5) {
      const targetId = view.getInt32(1, true);
      const targetWs = this.findClientByPeerId(targetId);
      if (targetWs) {
        try {
          targetWs.close(1000, "Disconnected by host");
        } catch {
          // ignore
        }
      }
      return;
    }

    if (opcode !== OP_DATA || message.byteLength < DATA_HEADER_SIZE) {
      return;
    }

    if (att.role === "client") {
      // Forward client packet to host, stamping authenticated sender peerId.
      const hostWs = this.getHostSocket();
      if (!hostWs) return;
      const out = new Uint8Array(message.byteLength);
      out.set(new Uint8Array(message));
      const outView = new DataView(out.buffer);
      outView.setInt32(1, att.peerId, true);
      this.trySend(hostWs, out);
      return;
    }

    // Host packet routing: target_id == 0 broadcast all, < 0 exclude -target_id, > 1 single peer.
    const targetId = view.getInt32(1, true);
    if (targetId === 1) {
      return;
    }
    const out = new Uint8Array(message.byteLength);
    out.set(new Uint8Array(message));
    const outView = new DataView(out.buffer);
    outView.setInt32(1, 1, true); // sender is always host peer 1

    if (targetId > 1) {
      const targetWs = this.findClientByPeerId(targetId);
      if (targetWs) {
        this.trySend(targetWs, out);
      }
      return;
    }

    const excludeId = targetId < 0 ? -targetId : -1;
    for (const cws of this.getClientSockets()) {
      const catt = this.getAttachment(cws);
      if (!catt) continue;
      if (excludeId > 0 && catt.peerId === excludeId) continue;
      this.trySend(cws, out);
    }
  }

  async webSocketClose(ws: WebSocket): Promise<void> {
    this.handleSocketGone(ws);
  }

  async webSocketError(ws: WebSocket): Promise<void> {
    this.handleSocketGone(ws);
  }

  private handleSocketGone(ws: WebSocket): void {
    const att = this.getAttachment(ws);
    if (!att || att.handled) return;
    this.markHandled(ws, att);

    if (att.role === "host") {
      // Ignore stale host sockets if a newer host socket is active.
      const currentHost = this.getHostSocket();
      if (currentHost !== null && currentHost !== ws) {
        return;
      }
      // Close room for all connected clients when host leaves.
      this.closeAllClients("Host disconnected");
      return;
    }

    const hostWs = this.getHostSocket();
    if (hostWs) {
      this.trySend(hostWs, buildCtrlFrame(OP_PEER_LEFT, att.peerId));
    }
  }
}
