# 2.5D HD-2D Abyss RPG (Godot 4.8)

An **HD-2D Fantasy Puzzle & Turn-Based RPG (Chapter 1: The Call of the Abyss)** built with **Godot 4.8** (`Forward Plus` + `Jolt Physics`), inspired by *Made in Abyss*, *Octopath Traveler*, and *Sea of Stars*.

## Screenshots

| Abyss Edge Town (Warm Dusk) | Forest Ruins & Dialogue | Abyss Layer 1 — Emerald Cavern | 2P Party vs Abyssal Warden Boss |
|---|---|---|---|
| ![Town](docs/screenshots/ch1_town.png) | ![Forest](docs/screenshots/preview_overworld.png) | ![Abyss Layer 1](docs/screenshots/ch1_abyss_layer1.png) | ![Boss Battle](docs/screenshots/ch1_boss_battle.png) |

## Chapter 1 Story & Features

- **3 Connected HD-2D Zones with Distinct Lighting & Atmosphere:**
  1. **渊畔镇 (`AbyssEdgeTown`)** — Warm sunset hometown with Campfire Elder, Friends Kain & Mila, Apothecary Supply Shop, Campfire Heal/Save, and north forest gate.
  2. **镇外森林与森林神庙 (`RuinsCampOverworld`)** — Cool blue night ruins with patrolling monsters, the **Scripted Forest Rescue Crisis** (Mechanical Girl **Eira** descends with a `999!` arcane beam and faints from energy depletion), and the **3-Brazier Rune Sequence Puzzle** (`左 → 右 → 中`) unsealing the Abyss Shaft.
  3. **深渊第一层 · 翠影浅渊 (`AbyssLayer1`)** — Bioluminescent teal-emerald cavern with Abyss Crystal Slimes, **Push-Block + Pressure Plate + Crystal Switch** dual temple puzzle (with one-button Reset Altar), Secret Temple Chest, Layer 1 Boss **「浅渊守望者」(Abyssal Warden)**, and Layer 2 descending stairs teaser.
- **2-Member Party & Companion Following:** Recharge and awaken Mechanical Girl **Eira (艾拉)** in town to unlock overworld breadcrumb following (`CompanionFollower`) and 2-character tactical turn-based combat (`星辉脉冲` + party-wide heal `星辉共鸣`).
- **Turn-Based Combat Upgrades:** **Flee (逃跑)** command for normal encounters, Boss charge-up telegraph (`翠渊破灭斩` AoE), 50% HP Phase 2 enrage, Gold rewards, and zone-matched 3D battle stage lighting.
- **Quest Tracker, Pause Menu (`Esc`), Shop & JSON Save/Load:** Campfires automatically heal the full party and save progress to `user://save_slot_1.json`.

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
