# FPS — Testing & Verification Report

## Environment

- **Host OS**: macOS 27.3 (`arm64`, Apple Silicon)
- **Godot Engine**: `4.7.2.stable.official.ed1daf0bf` (`/Applications/Godot.app/Contents/MacOS/Godot`)
- **Renderer**: GL Compatibility (`gl_compatibility`)
- **Physics Engine**: Jolt Physics (60 ticks/sec)

## Verified Automated Tests

### 1. Project Import & Static Analysis
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/daniel/code/fps --import --quit
```
- **Result**: PASS — All 50 GDScript files registered cleanly with zero parser or type errors.

### 2. Weapon Resource Generation
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/daniel/code/fps -s res://scripts/generate_weapon_resources.gd
```
- **Result**: PASS — All 14 `.tres` weapon files generated in `resources/weapons/`.

### 3. Automated Gameplay Unit Suite (`res://tests/run_tests.tscn`)
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/daniel/code/fps res://tests/run_tests.tscn
```
- **Result**: **54 PASSED, 0 FAILED**
- Verified:
  - All 14 weapons load, Valkyrie 76 1-taps armored head, Monarch .50 scopes & 1-shots body, distance damage falloff, melee speed boost.
  - Weapon accuracy order (`crouch < still < walk < run < air`), recoil vs spread separation, magazine consumption, reload from reserve.
  - Health & armor math (Light armor partial absorption, exact 150 EHP on Heavy armor, death at 0 HP, damage report ledger).
  - Economy (800 start, +200 kill, +300 plant, +3000 win, consecutive loss streak +1900/+2400/+2900, $9,000 cap, overspend rejection).
  - Objective (carry, drop, attacker-only pickup, deploy in site, disable halfway checkpoint preserved on cancel & resumed to completion).
  - Round manager (prep → active → planted; eliminating all attackers post-plant does NOT end round; eliminating defenders post-plant wins for attackers).
  - Inventory (starter pistol, primary equip/drop, utility add/consume).
  - Settings persistence (`save_settings` / `load_settings`).
  - Maps (`Warehouse` 5v5 spawns, 2 sites, barriers toggle; `Arena` DM spawns, practice targets, safe DM spawn selection).
  - Networking utilities (`SnapshotInterpolator`, `LagCompensation` empty history, `PlayerInput` clamping & NaN/Inf sanitization).

### 4. Two-Instance Loopback ENet Integration Test
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/daniel/code/fps res://tests/net_server_smoke.tscn &
sleep 1.2
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/daniel/code/fps res://tests/net_client_smoke.tscn
```
- **Result**: PASS (`SERVER=0`, `CLIENT=0`)
- Verified output:
  - Client connected to dedicated server on `127.0.0.1:27025`.
  - Server registered client, broadcast lobby chat (`Welcome to loopback test!` & join notification), and sent match start RPC.
  - Both server and client transitioned into `GameWorld` cleanly.
  - Server spawned 4 players (1 remote human + 3 bots) and sent 63 packets; client received 53 packets with ~9 ms loopback ping.

### 5. Modes & Scene Transitions Smoke Test (`res://tests/modes_smoke.tscn`)
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/daniel/code/fps res://tests/modes_smoke.tscn
```
- **Result**: PASS
- Verified transitions across `MainMenu` → `Practice Range` (2 players, 7 targets, forward movement verified) → `Deathmatch` (4 players spawned with bots) → `Lobby` with zero runtime errors.

## Known Limitations & Untested Cross-Platform Behavior

1. **Export Templates Not Installed**: `~/Library/Application Support/Godot/export_templates` is currently empty on this machine, so `builds/FPS-Windows.zip` and `builds/FPS-macOS.zip` could **not** be compiled in this session. `export_presets.cfg` and `builds/build.sh` are pre-configured and ready to run as soon as Godot 4.7.2 export templates are installed.
2. **macOS Code Signing / Notarization**: No Apple Developer ID certificate is available; `builds/build.sh` performs ad-hoc signing (`codesign --sign -`).
3. **Cross-Platform / Physical LAN Testing**: Windows x86-64 executable execution and physical macOS↔Windows LAN play were not directly tested on this macOS arm64 host.
4. **Interactive Visual / Audio Playtest**: Automated verification ran in Godot `--headless` mode; subjective aiming feel, crosshair visibility, audio mix balance, and UI scaling across ultrawide/HiDPI displays should be playtested interactively in a windowed session.
