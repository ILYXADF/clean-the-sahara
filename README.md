# Clean the Sahara

Grab a tiny broom, sweep away the Sahara Desert tile-by-tile, uncover absurd buried secrets, upgrade to ridiculous tools, and trigger a **Sandstorm Prestige** to climb the global leaderboard—solo or with friends.

## Core Loop
1. **Sweep:** Spawn at Basecamp with a **Tiny Broom** and sweep sand tiles on a chunked `40×40` Sahara grid for **Sand Coins**.
2. **Upgrade:** Buy stronger, wider, and funnier tools as you earn coins.
3. **Discover:** Uncover **Buried Relics** hidden beneath the sand for coin bursts and to fill your **Relic Index**.
4. **Prestige:** Trigger a **Sandstorm Prestige** to reset cash & standard tools in exchange for a permanent **+50% Cash Multiplier per Prestige** and **Prestige-tier tools**.
5. **Co-op & Compete:** Share one live **Server Progress Bar** with friends (`+15% Cash` per friend in server, up to `+60%`) and climb 3D global leaderboards.

## Tool Progression
| Tier | Tool | Unlock | Feel |
| :--- | :--- | :--- | :--- |
| 1 | **Tiny Broom** | Starter | Comically small, clears 1 tile |
| 2 | **Push Broom** | $150 | Wide head, clears 2–3 tiles |
| 3 | **Leaf Blower** | $600 | Cone blast forward |
| 4 | **Shop Vac** | $2,000 | Pulls sand inward in a circle |
| 5 | **Sand Plow** | $7,500 | Push-plow mounted in front |
| P1 | **Turbo Vacuum** | Prestige 1 + $500 | Fast 360° suction ring |
| P2 | **Sand Flamethrower** | Prestige 2 + $2,500 | Melts sand into glass for bonus cash |
| P3 | **Orbital Mini-Laser** | Prestige 3 + $10,000 | Sky beam clears huge patches |

## Local Setup (Rokit + Rojo)
1. **Install Rokit** (Windows PowerShell):
   ```powershell
   Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
   ```
   *(Restart PowerShell after installing so `%USERPROFILE%\.rokit\bin` is loaded in `PATH`.)*
2. **Install tools & start Rojo** inside the repo:
   ```powershell
   rokit install
   rojo serve
   ```
3. **Connect Roblox Studio:** **Plugins → Rojo → Connect** (`localhost:34872`).
4. **VS Code:** With the **Rojo - Roblox Studio Sync** (`evaera.vscode-rojo`) extension installed, open this folder in VS Code to manage Rojo from the status bar (avoid running two `rojo serve` instances on port `34872` at the same time).

## Build Schedule (Dec 22 – Dec 28, 2026)
- **Day 1 (Dec 22):** Graybox Core Loop — Rojo setup, `40×40` tiled desert, Tiny Broom sweeping, coins, first upgrade.
- **Day 2 (Dec 23):** Progression & Prestige — Full Tool Shop, Sandstorm Prestige loop, DataStore saving.
- **Day 3 (Dec 24):** Relics, Friends & Leaderboards — Buried Relics + Relic Index UI, Server `% Cleaned` + Sandstorm refill, Friend Bonus, 3D Leaderboards.
- **Day 4 (Dec 25):** Juice & Mobile — Sand particles, SFX, stylized basecamp/desert, mobile touch controls & FPS check.
- **Day 5–6 (Dec 26–27):** Playtest & Polish — Bug fixes, balance tuning, icon/thumbnails, 16+ / Trusted Friends Playtest, short vertical clips.
