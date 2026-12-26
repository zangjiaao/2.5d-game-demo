# 2.5D HD-2D Abyss RPG — Call of the Abyss (Godot 4.8)

![Call of the Abyss Key Art Title Screen](docs/screenshots/m5_title_screen.png)

An **HD-2D Fantasy Puzzle & Turn-Based RPG (Chapter 1: The Call of the Abyss)** built with **Godot 4.8** (`Forward Plus` + `Jolt Physics`), inspired by *Made in Abyss*, *Octopath Traveler*, and *Sea of Stars*.

## Screenshots

| Story CG Cutscene & Character Portraits | Town North Cliff — Colossal Abyss Overlook | Layer 1 — Sunlit Edge of the Abyss | Layer 2 — Inverted Forest & Seeker Camp |
|---|---|---|---|
| ![CG Cutscene](docs/screenshots/m5_dialogue_cg_portrait.png) | ![Town Overlook](docs/screenshots/m3_town_overlook.png) | ![Layer 1 Sunlit Canyon](docs/screenshots/m4_layer1_sunlit_valley.png) | ![Layer 2 Seeker Camp](docs/screenshots/m5_upgraded_sprites_l2.png) |

## Chapter 1 Story & Dual-Layer Open-World Abyss Features

- **Full Title Screen, Story CG Cutscenes, Character Bust Portraits & Original Orchestral BGM:**
  - **2K Key Art Title Screen (`TitleOverlay`)** with New Game & Continue Campfire Save support.
  - **3 Fullscreen Painterly Story CGs** (Eira's moonlit starlight rescue, Town Sunset Abyss Overlook, and Descending into the Inverted Forest) + **Dialogue Character Bust Portraits** (Hero, Mechanical Girl Eira, Black-Whistle Watcher Will).
  - **2 Original Looping Orchestral Abyss BGM Tracks** (`AudioManager`) automatically switching between the sunlit town/canyon adventure theme and the eerie twilight Inverted Forest theme.
  - **Upgraded Commercial-Grade HD-2D Pixel Sprites** for Hero, Eira (4-direction 8-frame walk), Abyssal Warden Boss, Sovereign Corpse-Weeper Boss, and Black-Whistle Watcher Will.

- **4 Connected HD-2D Open-World Zones with Distinct Biomes, Skies & Dynamic Panoramic Camera (`CameraVistaZone`):**
  1. **大渊畔镇 · 探窟者之城 (`AbyssEdgeTown`, `44m × 36m`)** — Warm sunset delver city featuring a central cobblestone plaza, **Blacksmith Equipment Shop**, **Apothecary Supply Shop**, **Delver's Guild Bounty Board**, **West Elevated Elder Research Terrace**, townsfolk NPCs, and a **North Cliff Observation Deck** gazing directly into the colossal mist-filled Abyss Chasm.
  2. **镇外广阔森林 · 深渊大崖口 (`RuinsCampOverworld`, `54m × 48m`)** — Multi-branch night wilderness leading to the **West Luminous Grove**, **East Starlight Forest Shrine** (scripted crisis rescue with Mechanical Girl **Eira** + 3-brazier rune puzzle unlocking the Abyss Lift Key), and the **North Great Abyss Rim** overhanging wooden **Delver Gondola Lift**.
  3. **深界一层 · 阿比斯之渊 (`AbyssLayer1`, `56m × 48m`, 0–1,350m)** — **Open-air sunlit highland canyon** (not a dark dungeon!) with clear azure daylight, golden sunbeams, cliffside waterfall & turquoise river spanned by a **Wooden Suspension Rope Bridge**, Delver Windmill, open-air mossy East/West highland ruin terraces (**Push-Block + Pressure Plate + Crystal Switch**), Made-in-Abyss fauna (**丝牙蛇 Silkfang** & **锤喙鸟 Hammerbeak**), open-air Burial Altar Boss **「浅渊守望者」**, and a **North Cliff Overlook** gazing directly down into Layer 2's violet forest canopy.
  4. **深界二层 · 诱惑之森 / 逆之森 (`AbyssLayer2`, `56m × 48m`, 1,350–2,600m)** — **Surreal violet-emerald twilight biome** with **Colossal Inverted Trees** dangling glowing vines overhead, **Giant Glowing Mushrooms**, a **Tree-Hollow Seeker Camp** (**黑笛守望者 · 维尔** + Campfire + Outpost Resupply), suspended **Root Bridge**, 3 **Hanging Relic Beacons** dispelling the Miasma Barrier, Made-in-Abyss predators (**泣尸鸟 Corpse-Weeper**, **暗影茵必幼 Inbyo Stalker**, and Boss **「逆森泣尸巨枭」 Sovereign Corpse-Weeper**), and the North **Layer 3 Great Fault Overlook**.
- **2-Member Party & Companion Following:** Recharge and awaken Mechanical Girl **Eira (艾拉)** in town to unlock overworld breadcrumb following (`CompanionFollower`) and 2-character tactical turn-based combat (`星辉脉冲` + party-wide heal `星辉共鸣`).
- **Turn-Based Combat, Biome Battle Stages, Gear & Bounties:** Zone-matched 3D battle lighting (night forest, sunlit Layer 1 canyon, twilight violet Layer 2 forest), **Flee (逃跑)** command for normal encounters, Boss charge-up telegraphs & Phase 2 frenzy, permanent Blacksmith gear, and 4-tier Guild Bounties.
- **Quest Tracker, Pause Menu (`Esc`), & JSON Save/Load:** Campfires automatically heal the full party and save progress to `user://save_slot_1.json`.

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
