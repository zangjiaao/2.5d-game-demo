# 2.5D HD-2D Abyss RPG — Call of the Abyss (Godot 4.8)

![Call of the Abyss Key Art Title Screen](docs/screenshots/m5_title_screen.png)

An **HD-2D Fantasy Puzzle & Turn-Based RPG (Chapter 1: The Call of the Abyss)** built with **Godot 4.8** (`Forward Plus` + `Jolt Physics`), inspired by *Made in Abyss*, *Octopath Traveler*, and *Sea of Stars*.

## Play the tavern route

Run the project with F5. Leave the orphanage, descend the stairs and cross the stone bridge west to the tavern. Walk into the doorway. Use E to interact, including at the south exit. Take the east stairs to the guest rooms. In town and the tavern, keys 1–3 change weather and T advances time.

| West terrace | Upstairs apothecary |
|---|---|
| ![Tavern](docs/screenshots/town_rpg_tavern.png) | ![Guest rooms](docs/screenshots/town_rpg_inn.png) |

Run `godot --headless --fixed-fps 60 tests/test_tavern_rpg.tscn` for the interaction and save/load checks. The test uses a separate save file.

## Screenshots

| Orth Sunset Market — Rich 3D Optical Bokeh & Wispy Mist | Orth Middle Tier — Sharp Guild Roof & Deep Abyss | Moonlit Forest — Wispy Uneven Mist & 3D Pines | Solid Architecture + Occluded Player X-Ray Silhouette |
|---|---|---|---|
| ![Orth Market Sunset Bokeh](docs/screenshots/m14_sunset_halo_market.png) | ![Orth Guild Deep Abyss](docs/screenshots/m14_sunset_halo_middle.png) | ![Moonlit Forest Wispy Mist](docs/screenshots/m14_forest_wispy_mist.png) | ![Occluded Player Silhouette](docs/screenshots/m14_occluded_silhouette.png) |

| Orth 3-Tier Cliffside City — Overview | Morning Star Orphanage (Enterable Interior) | Delver's Tavern (Enterable Interior) | Layer 2 — Inverted Forest & Seeker Camp |
|---|---|---|---|
| ![Orth 3-Tier Overview](docs/screenshots/m11_orth_overview.png) | ![Morning Star Orphanage Interior](docs/screenshots/m10_orphanage_interior.png) | ![Delver's Tavern Interior](docs/screenshots/m10_tavern_interior.png) | ![Layer 2 Inverted Forest](docs/screenshots/m7_layer2_inverted.png) |

## Chapter 1 Story & Dual-Layer Open-World Abyss Features

- **Octopath-Style HD-2D Miniature Diorama Rendering, True 3D Pixel Props & Full Audio/Art Overhaul:**
  - **True 3D Depth-Buffer Dual-Ring Optical Defocus + Uneven Drifting Mist Wisps (`hd2d_depth_dof.gdshader`) & Occluded X-Ray Silhouette (`player_occluded_silhouette.gdshader`)**: Pulled-back telephoto lens (`offset=(0, 10.6, 22.0)`, `FOV=29°`) dynamically auto-focuses on the player's 3D depth with rich 12-tap optical bokeh, delicate uneven drifting mist wisps (never a flat milky blanket!), and a warm-gold occluded player X-ray silhouette so solid 3D walls & houses never vanish when walking behind them.
  - **True 3D Pixel-Textured World Props & Matte PBR Relief**: 5-tier 3D alpine pixel spruces, 3D wrought-iron glowing street lanterns, handcrafted 3D wooden picket fences, matte low-specular stone & timber (`specular = 0.12`, boosted normal-map relief), dramatic low-ambient / high-key directional shadows, and `fog_aerial_perspective` depth separation — keeping characters, NPCs, signposts & small flora crisp 2D sprites.
  - **2K Key Art Title Screen (`TitleOverlay`)**, **3 Fullscreen Painterly Story CGs**, and **Dialogue Character Bust Portraits** (Hero, Mechanical Girl Eira, Black-Whistle Watcher Will).
  - **6 Original Looping Orchestral & Battle BGM Tracks** (`AudioManager`) automatically cross-switching across Town, Night Forest, Sunlit Layer 1, Twilight Layer 2, Normal Battles, and Boss Battles.
  - **100% Upgraded HD-2D Pixel Sprites** across all characters, townsfolk NPCs, Made-in-Abyss fauna, and Layer 1/2 Bosses.

- **6 Connected HD-2D Open-World & Enterable Indoor Zones with Distinct Biomes, Skies & Dynamic Panoramic Camera (`CameraVistaZone`):**
  1. **环渊之城 · 晨星孤儿院（室内）(`OrphanageInterior.tscn`)** — New Game starting room! Honey-oak paneling, sunlit mullioned windows, 7-Layer Abyss classroom chalkboard, Lino's cozy bed, Edwin's study desk, Mila, and the east curtained Secret Recharging Workshop where Sleeping Noa rests.
  2. **环渊之城 · 探窟酒馆（室内）(`TavernRPG.tscn`)** — Speak to the keeper for quest hints and Uncle Bark for the sealed letter. Upstairs, collect supplies, visit the apothecary for the prologue quest or shop, and confirm a free stay to restore the party and overwrite the save.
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

## Modular street

Open `scenes/overworld/ModularStreet.tscn` and press F6 to explore five buildings. See [模块化建筑与街道生成](docs/modular_street.md) for the JSON configuration, Blender generation and Godot checks.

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
