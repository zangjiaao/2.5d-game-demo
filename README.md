# 2.5D HD-2D Abyss RPG (Godot 4.8)

An **HD-2D Fantasy Puzzle & Turn-Based RPG (Chapter 1: The Call of the Abyss)** built with **Godot 4.8** (`Forward Plus` + `Jolt Physics`), inspired by *Made in Abyss*, *Octopath Traveler*, and *Sea of Stars*.

## Screenshots

| Town North Cliff — Colossal Abyss Overlook | Forest Great Abyss Rim & Gondola Lift | Monumental Abyss Layer 1 Interior | 2P Party vs Abyssal Warden Boss |
|---|---|---|---|
| ![Town Overlook](docs/screenshots/m3_town_overlook.png) | ![Forest Abyss Rim](docs/screenshots/m3_forest_abyss_rim.png) | ![Abyss Layer 1](docs/screenshots/m3_abyss_layer1_grand.png) | ![Boss Battle](docs/screenshots/ch1_boss_battle.png) |

## Chapter 1 Story & Monumental World Features

- **3 Expansive Connected HD-2D Zones with Visible Colossal 3D Abyss & Dynamic Panoramic Camera (`CameraVistaZone`):**
  1. **大渊畔镇 · 探窟者之城 (`AbyssEdgeTown`, `44m × 36m`)** — Warm sunset delver city featuring a central cobblestone plaza, **Blacksmith Equipment Shop** (weapons, star amplifier & full-party armor), **Apothecary Supply Shop**, **Delver's Guild Bounty Board** (monster kill tracking & gold payouts), **West Elevated Elder Research Terrace**, lively townsfolk NPCs, and a **North Cliff Observation Deck** gazing directly into the colossal mist-filled Abyss Chasm with automatic wide-FOV panoramic camera tilt.
  2. **镇外广阔森林 · 深渊大崖口 (`RuinsCampOverworld`, `54m × 48m`)** — Multi-branch wilderness with a South Camp crossroads leading to:
     - **West Luminous Grove** (patrolling slimes & hidden treasure chest),
     - **East Elevated Starlight Forest Shrine** (the **Scripted Forest Rescue Crisis** where Mechanical Girl **Eira** descends with a `999!` arcane beam and faints, plus the **3-Brazier Rune Sequence Puzzle** `左 → 右 → 中` that activates the **Abyss Lift Key**),
     - **North Great Abyss Rim** — an overhanging wooden **Delver Gondola Lift** gantry suspended directly over the colossal circular Abyss Chasm, descending straight into Layer 1.
  3. **深渊第一层 · 翠影浅渊 (`AbyssLayer1`, `40m × 34m`)** — Towering `18m` circular chasm interior with volumetric surface light shafts, South Gondola Landing Dock (ride back to the forest rim anytime), **Push-Block + Pressure Plate + Crystal Switch** dual temple puzzle (with one-button Reset Altar), automatic **Camera Occlusion Fade** through sanctum walls, Secret Temple Chest, Layer 1 Boss **「浅渊守望者」(Abyssal Warden)**, and the North **Layer 2 Chasm Drop-off**.
- **2-Member Party & Companion Following:** Recharge and awaken Mechanical Girl **Eira (艾拉)** in town to unlock overworld breadcrumb following (`CompanionFollower`) and 2-character tactical turn-based combat (`星辉脉冲` + party-wide heal `星辉共鸣`).
- **Turn-Based Combat, Gear & Bounties:** **Flee (逃跑)** command for normal encounters, Boss charge-up telegraph (`翠渊破灭斩` AoE), 50% HP Phase 2 enrage, permanent Blacksmith equipment upgrades, and Guild Bounty progression.
- **Quest Tracker, Pause Menu (`Esc`), & JSON Save/Load:** Campfires automatically heal the full party and save progress (including owned gear, bounties, flags, and party stats) to `user://save_slot_1.json`.

## Controls

- **Overworld:** `WASD` / Arrow Keys to move · `E` / `Enter` / `Space` to interact, push blocks, light braziers & advance dialogue · `Esc` for Party Menu / Bag / Load Save
- **Battle:** Arrow Keys + `Enter` / `Space` to confirm · `Esc` / `Backspace` to go back · Full mouse click support

## Running Locally

### Prerequisites
- [Godot Engine 4.8+](https://godotengine.org/) (Forward Plus)

### Launch the Game
Open `project.godot` in Godot 4.8 and press `F5`, or launch directly on macOS:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

### Run Automated Unit & Jolt Physics Regression Tests

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/run_tests.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_physics.tscn
```

## Credits

- Character sprite workflow powered by [`cayden970207/nb3-pixel-character-craft`](https://github.com/cayden970207/nb3-pixel-character-craft).
