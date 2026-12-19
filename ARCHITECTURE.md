# FPS — Architecture Overview

## High-Level Principles

1. **Server-Authoritative Simulation**: All authoritative gameplay state (movement validation, health, armor, ammo, firing, hit detection, economy, teams, objective state, round timers, and match outcomes) executes on the server (listen server peer `1` or dedicated headless server). Clients never declare hits or damage.
2. **Shared Simulation Core**: Offline Practice Range, listen-server host, remote-client prediction, and bots all share the exact same `PlayerController.simulate_movement()` and `WeaponController.step()` functions at a fixed **60 ticks/sec**.
3. **Composition & Data-Driven Design**: Weapons are defined as `WeaponResource` (`.tres`) files in `resources/weapons/`. Modes implement `GameMode`. Maps inherit `MapBase`.

## Directory Layout

| Directory | Responsibility |
| --- | --- |
| `scenes/` | Minimal scene roots (`main.tscn`, `lobby.tscn`, `game_world.tscn`). |
| `scripts/` | Autoloads (`SettingsManager`, `AudioManager`, `GameState`), `GameEnums`, `ProceduralAudio`, `GameWorld`, `RoundManager`, `GameMode`, `CompetitiveMode`, `DeathmatchMode`. |
| `networking/` | `NetworkManager` (ENet + UDP LAN discovery + ping), `LobbyManager`, `SnapshotInterpolator`, `LagCompensation`, `NetworkDiagnostics`. |
| `players/` | `PlayerController`, `PlayerInput`, `PlayerPrediction`, `PlayerInventory`, `HealthComponent`, `PlayerVisual`, `FirstPersonViewmodel`. |
| `weapons/` | `WeaponResource`, `WeaponRegistry`, `WeaponController`, `TracerLine`, `ImpactFX`. |
| `equipment/` | `DroppedWeapon`, `UtilityProjectile`, `SmokeCloud`, `DisruptionField`. |
| `objectives/` | `ObjectiveDevice`, `ObjectiveManager`. |
| `economy/` | `EconomyManager`. |
| `maps/` | `MapBase`, `MapBuilderHelper`, `WarehouseMap`, `ArenaMap`, `PracticeTarget`. |
| `bots/` | `BotController` (LOS-checked AI with difficulty profiles). |
| `ui/` | `UITheme`, `MainMenuUI`, `LobbyUI`, `GameHUD`, `CrosshairUI`, `MinimapUI`, `PurchaseMenu`, `SettingsMenu`, `NetStatsOverlay`. |
| `resources/weapons/` | 14 `.tres` weapon definition files. |
| `tests/` | Automated unit test suite and 2-instance loopback ENet smoke tests. |
| `builds/` | Export automation (`build.sh`) and dedicated server launcher (`run_dedicated_server.sh`). |

## Networking Model

```
Client (60 Hz)                                     Server (60 Hz)
--------------                                     --------------
1. Capture input (seq)                             1. Receive & sanitize input queue
2. Predict locally via simulate_movement()         2. Step authoritative movement & weapons
3. Send last 3 redundant inputs (unreliable RPC)   3. Record LagCompensation frame history
4. Reconcile on snapshot ack_seq                   4. Resolve hitscan w/ bounded rewind (<=250ms)
5. Interpolate remote players (~75ms buffer)       5. Broadcast 30 Hz world snapshots (unreliable)
                                                   6. Send reliable RPCs for events/state/economy
```

- **LAN Discovery**: UDP broadcast on port `27016` using `FPS_LAN_V1|PING` and `FPS_LAN_V1|INFO|{json}`.
- **Input Sanitization**: Clamps movement axes to `[-1, 1]`, strips `NaN`/`Inf` aim angles, bounds pitch to `[-89°, 89°]`, masks button bitfield, enforces sequence monotonicity.
- **Channel Discipline**:
  - *Unreliable*: input packets, world snapshots (30 Hz), cosmetic shot tracers, impacts, ping/pong.
  - *Reliable*: player registration, lobby config, chat, match start/end, round state, economy, inventory, kills, drops, objective events, purchases, refunds.

## Collision Layers

1. `World` (geometry, walls, crates, ramps)
2. `PlayerBody` (character capsules)
3. `Hitbox` (`Head`, `Body`, `Limbs` `Area3D` hitboxes + practice targets)
4. `Interactable` (dropped weapons)
5. `UtilityProjectile`
6. `SmokeZone` (ray-checked by bots & minimap reveal to block vision)
7. `SpawnBarrier` (active during preparation phase only)

## Gunplay Model

- **Recoil** (`recoil_offset: Vector2`) deterministically shifts effective aim direction (degrees) and induces camera punch.
- **Spread** (`current_spread_deg: float`) defines an angular inaccuracy cone around the effective aim ray, derived from `base/first_shot + fire_spread + movement_spread` scaled by `crouch` and `ADS`.
- **Armor**: Light (`25`), Heavy (`50`). Default absorption `0.66` means incoming damage depletes both armor and HP until armor breaks, yielding exact effective health values (`125` Light / `150` Heavy).
