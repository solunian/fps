# FPS — Original 3D Multiplayer Tactical First-Person Shooter

A complete, original 3D multiplayer tactical FPS built with **Godot 4.7.2 Standard Edition** and strictly typed **GDScript**, using the **GL Compatibility** renderer and **ENet UDP** LAN multiplayer (no external servers, accounts, or internet required).

## Features

- **Game Modes**: Competitive (1v1–5v5, default 2v2, first to 13 or short match to 7, overtime, halftime side swap), Quick Play (first to 5, faster rounds & economy), Deathmatch (FFA, instant weapons, respawn, 40-kill limit), and Practice Range (offline, stationary & moving targets, unlimited ammo option, accuracy stats).
- **14 Original Weapons** (`resources/weapons/*.tres`):
  - Sidearms: Kestrel 9, Anvil .44, Wasp Auto
  - SMGs: Viper SMG, Vectoris
  - Shotguns: Breacher P, Hammer SA
  - Rifles: Triad B (3-round burst), Horizon M4, Valkyrie 76, Sentinel DMR
  - Snipers: Falcon SR, Monarch .50 (scoped)
  - Melee: Tactical Blade (+15% move speed)
- **Movement & Gunplay**: 60 Hz fixed-timestep simulation, counter-strafing acceleration, silent walk (Shift), crouch (Ctrl), stair/ramp traversal, separated recoil pattern vs movement/fire spread cone, distance falloff, head/body/limb hitboxes, light (+25 EHP) & heavy (+50 EHP) armor, ADS & sniper scope overlay, procedural muzzle flash/tracers/impacts/audio.
- **Tactical Utility & Objective**: Smoke (sightline blocking), Flash (distance/facing whiteout), Disruption Field (area slow), portable Objective Device (carry, drop, pick up, deploy in site, disable with halfway checkpoint, escalating beep audio).
- **Two Original Maps**: `Warehouse` (competitive A/B/Mid layout with elevated deck, ramps, cover, barriers, callouts) and `Arena` (compact DM & Practice Range with moving targets).
- **Economy & Loadouts**: Starting credits, kill/plant/win/consecutive loss rewards, $9,000 cap, interactive buy menu with refund & team requests, world weapon drops & pickups.
- **LAN Multiplayer**: Listen server, automatic UDP LAN broadcast discovery (port `27016`), manual IP/port join, lobby chat, team/ready controls, optional bot fill, dedicated headless server mode, client prediction/reconciliation, interpolation, bounded lag compensation, ping & network diagnostics (`F3`).
- **Procedural Assets**: All SFX (per-category gunshots, reload, footsteps, hits, kills, countdown beeps, utility, round banners, UI clicks) and geometry are generated inside the project with zero external dependencies.

## Controls

| Action | Key |
| --- | --- |
| Move | `W` `A` `S` `D` |
| Aim | Mouse |
| Fire / Alt Fire (ADS/Scope) | `Left Click` / `Right Click` |
| Reload | `R` |
| Silent Walk | `Shift` |
| Crouch | `Ctrl` |
| Jump | `Space` |
| Interact / Pick Up / Deploy / Disable | `E` (hold for objective) |
| Drop Weapon | `G` |
| Primary / Secondary / Melee / Objective | `1` / `2` / `3` / `5` |
| Utility: Smoke / Flash / Disruption | `Q` / `F` / `C` |
| Buy Menu / Free Loadout | `B` |
| Scoreboard | `Tab` |
| Network Diagnostics | `F3` |
| Pause Menu | `Esc` |
| Spectate Next/Prev (when dead) | `A` / `D` or `←` / `→` |

## Running from Source

1. Open `/Users/daniel/code/fps` in **Godot 4.7.2 Standard Edition** (or run from CLI):
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --path /Users/daniel/code/fps
   ```

## Online Multiplayer (Free-Tier Cloud)

This project supports internet play using **free tiers** with no credit card required:

1. **Lobby Directory, Join Codes & Cloud Relay (`cloud/lobby-worker/`)** — **Cloudflare Workers Free Tier** (SQLite Durable Objects + WebSocket Hibernation API; 100k req/day, 5 GB SQLite, outgoing WS messages free).
   - Deploy: `cd cloud/lobby-worker && npm install && npx wrangler login && npm run deploy`
   - Paste the deployed `https://...workers.dev` URL into **Main Menu → Online → Registry** (or **Settings → Online Registry URL**).
   - Supports **6-character join codes**, a **public server browser**, and **zero-port-forward Cloud Relay** rooms (works behind CGNAT and in Web/WASM builds).
2. **Direct ENet + UPnP (Zero Relay Quota)** — Choose **Direct ENet + UPnP** in **Host Online** for lowest-latency peer-hosted matches while still appearing in the server browser with a join code.
3. **Dedicated Headless Server (`cloud/dedicated/`)** — Ready-to-run `Dockerfile` & `docker-compose.yml` for **Oracle Cloud Always Free** (ARM64 Ampere A1 / x86_64) with automatic directory registration (`--online`).
4. **Web Export Hosting** — `builds/web/_headers` configures COOP/COEP headers for **Cloudflare Pages** (free static hosting).

## Hosting & Joining a LAN Match

1. **Host**: Launch FPS → **Host LAN Match** → share the displayed `HOST: <IP>:27015` address with friends on the same network. Choose mode, map, lobby size, and bot options, then click **Start Match**.
2. **Join (Auto-Discovery)**: Launch FPS → **Join LAN Match** → wait for the server to appear (or click **Refresh**).
3. **Join (Manual IP)**: Enter the host's local IPv4 address (e.g., `192.168.1.42`) and port `27015`, then click **Connect**.
4. **Finding your local IP**:
   - **macOS**: Shown directly in the FPS lobby, or run `ipconfig getifaddr en0`.
   - **Windows**: Run `ipconfig` and look for `IPv4 Address`.
5. **Firewall Access**: Allow **UDP port 27015** (game traffic) and **UDP port 27016** (LAN discovery) on macOS Firewall / Windows Defender Firewall.
6. **Troubleshooting**:
   - Ensure all machines are on the same LAN / subnet (no guest-WiFi client isolation).
   - If auto-discovery doesn't show the host, use manual IP connection.
   - Verify the host firewall permits incoming UDP `27015`.

## Running a Dedicated Headless Server

```bash
./builds/run_dedicated_server.sh competitive warehouse 27015 4
```

Supported CLI flags:
- `--dedicated` or `--server`: headless server mode
- `--mode competitive|quick|deathmatch`
- `--map warehouse|arena`
- `--port 27015`
- `--max-players 4`

## Building Standalone Distributables

1. Install **Godot 4.7.2.stable** export templates in Godot Editor: `Editor → Manage Export Templates → Download and Install`.
2. Run:
   ```bash
   ./builds/build.sh
   ```
3. Outputs:
   - `builds/FPS-Windows.zip` (contains `FPS.exe` + `.pck`)
   - `builds/FPS-macOS.zip` (contains `FPS.app` universal Apple Silicon + Intel bundle)
   - `builds/FPS-Web.zip` (contains `index.html`, `.wasm`, `.js`, and `.pck` HTML5/WASM build)

> **macOS Signing / Notarization Note**: `builds/build.sh` ad-hoc signs `FPS.app` (`codesign --sign -`). Without an Apple Developer ID certificate and notarization credentials, recipients opening `FPS.app` for the first time may need to right-click → **Open** (or clear quarantine via `xattr -cr FPS.app`).
