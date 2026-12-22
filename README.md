# Clean the Sahara

Grab your gear, dig away a smooth voxel Sahara Desert dune-by-dune, melt sand into rare colored glass panels, uncover buried relics & giant desert landmarks, drive vacuum vehicles, and trigger a **Sandstorm Prestige** to climb the global leaderboards—solo or with friends.

## Core Loop
1. **Deploy:** Step onto the **Instant Solo Deploy** pad or squad up on any of the **8 Co-op Expedition Pads** in the Oasis Lobby.
2. **Dig & Scoop (`Left-Click` or `[E]`):** Excavate a `112×112` smooth Terrain voxel Sahara Desert (with live angle-of-repose sand slides and 16 named Sectors) while managing sun heat and Basecamp / Oasis shade.
3. **Smelt & Sell Glass:** Step onto the Basecamp **Auto-Deposit Zone** (or drive into the **Garage Deposit Bay**) to melt sand in the **Sahara Furnace** into rarity-rolled glass panels (Clear → Starlight Mythic), collect them off the 5-slot Conveyor, and sell them at the **Glass Market**.
4. **Discover:** Uncover **Buried Relics** (per-player claimable for co-op squads) and giant **Buried Landmarks** (Sunken Pyramid, Crashed UFO, Guardian Obelisk, and a Buried Oasis) beneath the dunes.
5. **Upgrade & Drive:** Progress through 10 Tools (Bare Hands → Wide Sand Pusher → Industrial Dune Vacuum), 9 Stat Upgrades, and 6 Sand Vacuum Vehicles.
6. **Prestige:** Trigger a **Sandstorm Prestige** to reset cash, upgrades, tools, and vehicles in exchange for permanent **Cash (+50%/P)**, **Smelt Speed (+25%/P)**, and **Scoop Power (+20%/P)** multipliers while keeping all Relics, Relic Slots, and Robux Passes.

## Tool Progression
| Tier | Tool | Archetype | Unlock | Feel |
| :--- | :--- | :--- | :--- | :--- |
| 1 | **Bare Hands** | Hand | Starter | Fast starter scoops |
| 2 | **Teaspoon** | Hand | 18c | Quick tiny scoops |
| 3 | **Tablespoon** | Hand | 55c | Bigger hand scoops |
| 4 | **Sandbox Shovel** | Shovel | 140c | Punchy crater digs |
| 5 | **Metal Scoop** | Shovel | 320c | Deeper sand bites |
| 6 | **Garden Trowel** | Shovel | 720c | Heavy dune carving |
| 7 | **Desert Shovel** | Shovel | 1,600c | High-yield excavation |
| 8 | **Wide Sand Pusher** | Pusher | 3,600c | Built-in wide swath sweep |
| 9 | **Handheld Mini-Vac** | Vacuum | 8,200c | Rapid `0.28s` suction stream + beam VFX |
| 10 | **Industrial Dune Vacuum** | Vacuum | 19,500c | Ultra-fast `0.24s` heavy suction stream |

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
