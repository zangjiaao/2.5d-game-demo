# 2.5D HD-2D Fantasy RPG Demo (Godot 4.8)

An **HD-2D Fantasy Turn-Based RPG Vertical Slice** built with **Godot 4.8** (`Forward Plus` + `Jolt Physics`), inspired by *Octopath Traveler* and *Sea of Stars*.

## Screenshots

| Overworld — Campfire & Ancient Ruins | NPC Dialogue | 3D Turn-Based Battle Stage |
|---|---|---|
| ![Overworld](docs/screenshots/preview_overworld.png) | ![Dialogue](docs/screenshots/preview_dialogue.png) | ![Battle](docs/screenshots/preview_battle.png) |

## Features

- **HD-2D Rendering & Atmosphere:** Godot 4.8 Forward Plus lighting, cool blue moonlight shadows, flickering warm campfire & brazier `OmniLight3D`s, rising ember particles, ACES tonemap, soft bloom, distance fog, subtle Depth of Field (DoF), and strict `Nearest` pixel filtering.
- **Character Art Pipeline:** Humanoid `studio_64` (`topdown4`, 64×64) sprite sheets (`hero_walk.png`, `skeleton_walk.png`, `elder_idle.png`) built with the [`nb3-pixel-character-craft`](https://github.com/cayden970207/nb3-pixel-character-craft) pipeline.
- **Overworld Exploration (`RuinsCampOverworld`):** Multi-elevation 3D ruins camp with 4-direction movement, campfire rest/heal, Elder NPC dialogue, signpost, treasure chest loot, and patrolling visible enemies (Luminous Slime & Ruins Skeleton) with alert/chase encounter triggers.
- **Turn-Based Battle System (`BattleArena` + `BattleEngine`):**
  - Pure-logic `BattleEngine` decoupled from 3D staging.
  - Turn-order queue, Attack (with crits), Skills (`裂空斩` / `篝火祈愿`), Defend (`50%` damage reduction + `+3 MP`), Items (`草药药水` / `蓝晶露`), enemy AI, EXP/level-up progression, and campfire respawn on defeat.
  - Dash attacks, pixel slash/ember/heal VFX, hit-flash, camera shake, floating 3D damage popups, and procedurally synthesized retro WAV SFX.

## Controls

- **Overworld:** `WASD` / Arrow Keys to move · `E` / `Enter` / `Space` to interact & advance dialogue
- **Battle:** Arrow Keys + `Enter` / `Space` to confirm · `Esc` / `Backspace` to go back · Full mouse click support

## Running Locally

### Prerequisites
- [Godot Engine 4.8+](https://godotengine.org/) (Forward Plus)

### Launch the Game
Open `project.godot` in Godot 4.8 and press `F5`, or launch directly from the terminal on macOS:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

### Run Headless Unit & Scene Smoke Tests

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/run_tests.gd
```

### Regenerate World Pixel Assets / Native Scenes

```bash
uv run --with pillow python3 tools/generate_world_assets.py
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/build_scenes.gd
```

## Project Structure

```text
├── assets/          # Character sheets, monsters, props, VFX, seamless textures, retro WAV SFX
├── data/            # Data-driven .tres resources (combatants, skills, items, encounters, dialogues)
├── docs/            # Design specification and gameplay screenshots
├── scenes/          # Native Godot 4.8 .tscn scenes (main, overworld, battle, ui)
├── scripts/         # Decoupled GDScript modules (core, overworld, battle, ui)
├── tests/           # Headless automated unit & scene smoke test suite
└── tools/           # Reproducible world asset generator & Godot scene builder
```

## Credits

- Character sprite workflow powered by [`cayden970207/nb3-pixel-character-craft`](https://github.com/cayden970207/nb3-pixel-character-craft).
