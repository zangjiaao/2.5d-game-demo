# 2.5D HD-2D Abyss RPG — Call of the Abyss (Godot 4.8)

![Call of the Abyss Key Art Title Screen](docs/screenshots/m5_title_screen.png)

An **HD-2D Fantasy Puzzle & Turn-Based RPG (Chapter 1: The Call of the Abyss)** built with **Godot 4.8** (`Forward Plus` + `Jolt Physics`), inspired by *Made in Abyss*, *Octopath Traveler*, and *Sea of Stars*.

## Screenshots

| Orth 3-Tier Cliffside City — Overview | Lower Market — Fountain & 3-Tier Stairways | Upper Tier — Orphanage Clocktower & Abyss | Middle Tier — Wharf Cranes, Guild & Tavern |
|---|---|---|---|
| ![Orth 3-Tier Overview](docs/screenshots/m11_orth_overview.png) | ![Lower Market Fountain & Stairs](docs/screenshots/m11_orth_lower_market.png) | ![Upper Orphanage Clocktower](docs/screenshots/m11_orth_upper_orphanage.png) | ![Wharf Cranes & Guild HQ](docs/screenshots/m11_orth_wharf_guild.png) |

| Morning Star Orphanage (Enterable Interior) | Delver's Tavern (Enterable Interior) | Layer 1 — Animated Water Shader & Bridge | Layer 2 — Inverted Forest & Seeker Camp |
|---|---|---|---|
| ![Morning Star Orphanage Interior](docs/screenshots/m10_orphanage_interior.png) | ![Delver's Tavern Interior](docs/screenshots/m10_tavern_interior.png) | ![Layer 1 Flowing Water Shader](docs/screenshots/m10_layer1_water_shader.png) | ![Layer 2 Inverted Forest](docs/screenshots/m7_layer2_inverted.png) |

## Chapter 1 Story & Dual-Layer Open-World Abyss Features

- **Commercial-Grade HD-2D Environment Art, PBR Relief & Full Audio/Art Overhaul:**
  - **Seamless Octopath-Style Pixel Tilemaps + Baked PBR Normal & Roughness Maps** across sunlit grass, weathered canyon cliffs, sparkling waterfalls, cobblestones, medieval masonry, terracotta roofs, timber planks, and twilight bioluminescent moss & bark (`tools/bake_hd2d_environment.py`).
  - **Multi-Scale Environmental Storytelling Props** (mossy boulders, delver supply crates, stone trail lanterns/cairns, wildflower patches, towering pixel windmill, pine trees, bioluminescent giant mushrooms, and cascading inverted-forest vines).
  - **2K Key Art Title Screen (`TitleOverlay`)**, **3 Fullscreen Painterly Story CGs**, and **Dialogue Character Bust Portraits** (Hero, Mechanical Girl Eira, Black-Whistle Watcher Will).
  - **6 Original Looping Orchestral & Battle BGM Tracks** (`AudioManager`) automatically cross-switching across Town, Night Forest, Sunlit Layer 1, Twilight Layer 2, Normal Battles, and Boss Battles.
  - **100% Upgraded HD-2D Pixel Sprites** across all characters, townsfolk NPCs, Made-in-Abyss fauna, and Layer 1/2 Bosses.

- **6 Connected HD-2D Open-World & Enterable Indoor Zones with Distinct Biomes, Skies & Dynamic Panoramic Camera (`CameraVistaZone`):**
  1. **环渊之城 · 晨星孤儿院（室内）(`OrphanageInterior.tscn`)** — New Game starting room! Honey-oak paneling, sunlit mullioned windows, 7-Layer Abyss classroom chalkboard, Lino's cozy bed, Edwin's study desk, Mila, and the east curtained Secret Recharging Workshop where Sleeping Noa rests.
  2. **环渊之城 · 探窟酒馆（室内）(`DelverTavernInterior.tscn`)** — Roaring stone fireplace with embers, framed hearth rug, low oak bar counter with bar stools, tavern tables, Tavern Keeper, and Black Whistle Uncle Bark carrying Mother Serena's Sealed Letter.
  3. **环渊之城 / 欧尔特兰 (`AbyssEdgeTown` — Anime-Grounded 3-Tier Semicircular Orth Cliffside City)** — Built from scratch around a colossal 84m-wide caldera Abyss surrounded by deep southern ocean (no flat box plaza!): **Upper Tier (`+4.8m`)** Morning Star Orphanage with a soaring 9.5m Gothic clocktower, cliffside catwalk & skybridge lookout; **Middle Tier (`+2.4m`)** cantilevered wooden Wharf gondola crane deck, 4-column Cave Raider Guild HQ, L-shaped corner Delver's Tavern & updraft windmills; **Lower Tier (`0.0m`)** winding market street, sparkling turquoise octagonal fountain, open-air Blacksmith Forge, and 4 smooth Jolt stone stairways linking every elevation. Opposite-rim miniature Orth city silhouettes & 3 monumental aerial cables span the chasm.
  4. **镇外广阔森林 · 深渊大崖口 (`RuinsCampOverworld`, `54m × 48m`)** — Multi-branch night wilderness leading to the **West Luminous Grove**, **East Starlight Forest Shrine** (scripted crisis rescue with Mechanical Boy **Noa** + 3-brazier rune puzzle unlocking the Abyss Lift Key), and the **North Great Abyss Rim** overhanging wooden **Delver Gondola Lift**.
  5. **深界一层 · 阿比斯之渊 (`AbyssLayer1`, `56m × 48m`, 0–1,350m)** — **Open-air sunlit highland canyon** with clear azure daylight, golden sunbeams, cliffside waterfall & animated turquoise flowing river (`water_flow.gdshader`) spanned by a **Wooden Suspension Rope Bridge**, Delver Windmill, open-air mossy East/West highland ruin terraces (**Push-Block + Pressure Plate + Crystal Switch**), Made-in-Abyss fauna (**丝牙蛇 Silkfang** & **锤喙鸟 Hammerbeak**), open-air Burial Altar Boss **「浅渊守望者」**, and a **North Cliff Overlook** gazing directly down into Layer 2's violet forest canopy.
  6. **深界二层 · 诱惑之森 / 逆之森 (`AbyssLayer2`, `56m × 48m`, 1,350–2,600m)** — **Surreal violet-emerald twilight biome** with **Colossal Inverted Trees** dangling glowing vines overhead, animated violet mist ravine (`water_flow.gdshader`), **Giant Glowing Mushrooms**, a **Tree-Hollow Seeker Camp** (**黑笛守望者 · 维尔** + Campfire + Outpost Resupply), suspended **Root Bridge**, 3 **Hanging Relic Beacons** dispelling the Miasma Barrier, Made-in-Abyss predators (**泣尸鸟 Corpse-Weeper**, **暗影茵必幼 Inbyo Stalker**, and Boss **「逆森泣尸巨枭」 Sovereign Corpse-Weeper**), and the North **Layer 3 Great Fault Overlook**.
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
