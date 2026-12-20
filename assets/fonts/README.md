# Bundled Typography (`assets/fonts`)

Because **Tungsten**, **DIN Next**, **FF Mark**, **Proxima Nova**, and **Arial** are proprietary commercial fonts that cannot be freely redistributed across desktop and web exports, this project bundles their closest **SIL Open Font License (OFL 1.1)** equivalents. All role mappings are centralized in `ui/ui_theme.gd`.

| Valorant Role | Bundled OFL Equivalent | Files | Where It Is Used |
|---|---|---|---|
| **Tungsten** (`DISPLAY` / `DISPLAY_SEMI`) | **Oswald** (variable `wght` 600 / 700) | `Oswald.ttf` | Hero title (`FPS`), loading map name, announcement banners, `PAUSED` / `SCOREBOARD` / `MATCH COMPLETE` / `MATCH LOBBY` / `SETTINGS` titles, giant HUD counters (HP, ammo, timer, scores, shields, credits header), kill banner & objective timer |
| **DIN Next** (`UI` / `UI_SEMI` / `UI_BOLD`) | **Barlow** (static 400 / 500 / 600 / 700, `tnum`) | `Barlow-Regular.ttf`, `Barlow-Medium.ttf`, `Barlow-SemiBold.ttf`, `Barlow-Bold.ttf` | Buttons, tabs, section headers, weapon cards & prices, badges, keycaps, scoreboard columns & numbers, radar site labels, phase/callout labels, inspector stats & damage table, zoom indicator |
| **FF Mark** (`HEADING` / `HEADING_BOLD`) | **Outfit** (variable `wght` 600 / 700, `tnum`) | `Outfit.ttf` | Modal titles (`JOIN LAN SERVER`), primary `PLAY` CTA, weapon inspector title, agent callsign badge, player names in roster / kill feed / scoreboard / team sidebar |
| **Proxima Nova** (`BODY` / `BODY_MEDIUM`) | **DM Sans** (variable `opsz` 14, `wght` 400 / 500) | `DMSans.ttf` | Default app font: settings copy & labels, hints, tooltips, descriptions, lobby chat, damage report, `LineEdit` input, loading & footer status text |
| **Arial** (`UTILITY` / `UTILITY_BOLD`) | **Arimo** (variable `wght` 400 / 700) | `Arimo.ttf` | Metric-compatible Arial alternative for `NetStatsOverlay` dense telemetry and universal Unicode glyph fallback chain (followed by `SystemFont`) |

License texts are stored in `assets/fonts/licenses/`.
