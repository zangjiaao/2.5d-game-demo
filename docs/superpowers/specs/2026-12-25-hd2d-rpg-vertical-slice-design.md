# HD-2D Fantasy RPG Vertical Slice — Design Specification

**Date:** 2026-12-25  
**Engine:** Godot 4.8 (`Forward Plus` renderer, `Jolt Physics` 3D)  
**Project Root:** `/Volumes/T3/Games/demo/2.5d-game-demo`

---

## 1. Goal & Scope

Build a complete, playable **HD-2D Fantasy Turn-Based RPG Vertical Slice** inspired by *Octopath Traveler* and *Sea of Stars*.

### In Scope (Vertical Slice)
- **Visual Style:** Classic fantasy ruins camp at twilight/night — warm golden campfire/brazier light contrasted against cool blue moonlight, subtle Depth of Field (DoF), soft bloom, and strict nearest-neighbor pixel filtering.
- **Character Art Pipeline:** Humanoid characters (Hero, Campfire Elder NPC, Ruins Skeleton enemy) generated using the `cayden970207/nb3-pixel-character-craft` pipeline (`studio_64` · `topdown4` · 64×64 spritesheets with `S / E / N` generated and `W` auto-mirrored).
- **Environment & Non-Humanoid Art:** Palette-matched procedural pixel textures (`32×32` / `64×64` seamless ground, stone ruins, foliage cards, campfire flame, treasure chest, signposts, and Luminous Slime sprite) generated via a reproducible Python Pillow script so all art shares a consistent pixel density and color palette.
- **Overworld Exploration (`RuinsCampOverworld`):** Compact, multi-elevation 3D ruins camp (`28m × 22m`) with 4-direction player movement, campfire rest/heal interaction, Elder NPC dialogue, treasure chest pickup, and 2 patrolling visible enemies (Luminous Slime & Ruins Skeleton) with alert/chase encounter triggers.
- **Dedicated 3D Turn-Based Battle Stage (`BattleArena`):** Clean scene-level mode transition into a matching twilight-ruins 3D battle stage with turn-order queue, 4 core player commands (`Attack`, `Skill`, `Defend`, `Item`), enemy AI, attack/hit/camera-shake/damage-popup juice, victory progression/level-up, and campfire respawn on defeat.
- **Audio & UI:** Classic dark-indigo & gold-bordered JRPG UI (`OverworldHud`, `DialogueBox`, `BattleHud`) supporting both keyboard and mouse, paired with lightweight procedurally synthesized retro WAV SFX.
- **Automated Verification:** Headless Godot unit tests for pure combat/state logic + headless scene/resource validation + live interactive verification.

### Out of Scope (Deferred to Later Milestones)
- Multi-character party following on overworld or multi-hero combat rosters
- Break/Boost shield mechanics (*Octopath* advanced combat layer)
- Multi-zone world map transitions and save-to-disk persistence
- Background music tracks (BGM) and voice acting

---

## 2. Visual Standards & Art Pipeline

### 2.1 Pixel Density & HD-2D Rendering Rules
- **Character Sprite Scale:** `studio_64` cells (`64×64`, character height ~`56px`) rendered on `Sprite3D` with `pixel_size = 0.025` (~`1.4m` tall in 3D world units).
- **Environment Texel Density:** 3D geometry uses `32×32` or `64×64` pixel textures mapped at ~`32 px/m` (so 1m world tile ≈ 32px, closely matching character pixel crispness and avoiding mixels).
- **Sampling & Filtering:** All pixel textures and sprite materials use `BaseMaterial3D.TEXTURE_FILTER_NEAREST` (no linear blur, no mipmap blur).
- **Sprite3D Configuration:**
  - `texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST`
  - `shaded = true` (receives directional moonlight and point campfire lighting)
  - `alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD` (crisp pixel edges, reliable depth sorting, clean shadow casting)
  - `cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON`
  - `billboard = BaseMaterial3D.BILLBOARD_DISABLED` (fixed upright plane facing camera axis, matching classic HD-2D diorama aesthetics)
- **Camera & Lighting (`WorldEnvironment`):**
  - **Overworld Camera:** `Camera3D` with `FOV = 35°`, pitched `-36°` downward, positioned at offset `(0, 8.5, 11.5)` following the player with exponential damping.
  - **Moonlight:** Cool blue `DirectionalLight3D` (`#7ea4e8`, low energy ~`0.45`, soft shadows enabled).
  - **Campfire / Braziers:** Warm orange-gold `OmniLight3D` (`#ff9c42`, range `9m`, subtle sine + noise flicker script) paired with upward pixel-ember `GPUParticles3D`.
  - **Post-Processing:** `ACES` tonemap, subtle `Glow` (`bloom = 0.12`, threshold `0.95`) for fire & spells, light twilight distance fog (`#1b243b`), and `CameraAttributesPractical` subtle far/near DoF blur (`dof_blur_far_distance = 22.0`, `dof_blur_amount = 0.08`).

### 2.2 Character Asset Pipeline (`nb3-pixel-character-craft`)
- Clone `cayden970207/nb3-pixel-character-craft` into `tools/nb3-pixel-character-craft/` (added to `.gitignore` so third-party tooling stays outside runtime game assets).
- Use `studio_64` + `topdown4` CC0 2-Bone IK mannequins (`S`, `E`, `N` canonical directions; `W` auto-mirrored via `assemble_sheet.py`):
  1. **Hero (`hero_swordsman`)**: Wandering fantasy swordsman (blue-slate cloak, leather pauldrons, silver blade) — `idle` (4-frame) + `walk` (8-frame) across 4 directions (`S, E, N, W`).
  2. **Campfire Elder (`npc_elder`)**: Lantern-bearing hooded ruins scholar — `idle` (4-frame) facing `S` (front-facing camp NPC).
  3. **Ruins Skeleton (`enemy_skeleton`)**: Ancient armored skeleton warrior with rusted sword — `idle` (4-frame) + `walk` (8-frame) across 4 directions (`S, E, N, W`).
- Generated final spritesheets are exported into `res://assets/sprites/characters/` and imported into Godot with nearest filtering and consistent `hframes`/`vframes` metadata.

### 2.3 Environment & Non-Humanoid Pixel Assets
- A deterministic Python script (`tools/generate_world_assets.py`, using Pillow + standard `wave`/`math`) produces:
  - **Seamless 3D textures (`res://assets/textures/`):** Night grass, dirt trail, mossy stone slab, ancient brick wall, weathered stone pillar, wooden plank.
  - **2.5D Props & Non-Humanoid Sprites (`res://assets/sprites/`):** Animated campfire flame sheet (4 frames), pine tree & bush billboard cards, stone brazier flame, closed/opened treasure chest, wooden signpost, alert `!` & interact `[E]` icons, battle slash/ember/heal VFX sheets, and animated **Luminous Slime** (`enemy_slime`, 4-frame idle/hop).
  - **Retro SFX (`res://assets/audio/`):** Short synthesized WAV clips (`step.wav`, `ui_move.wav`, `ui_confirm.wav`, `ui_cancel.wav`, `alert.wav`, `slash.wav`, `hit.wav`, `heal.wav`, `defend.wav`, `victory.wav`, `defeat.wav`).

---

## 3. Project Architecture & Data Flow

### 3.1 Directory Layout
```text
res://
├── assets/
│   ├── audio/
│   ├── sprites/
│   │   ├── characters/   # nb3 studio_64 spritesheets (hero, elder, skeleton)
│   │   ├── monsters/     # luminous slime spritesheet
│   │   ├── props/        # campfire, trees, chest, icons
│   │   └── vfx/          # slash, ember, heal pixel VFX
│   └── textures/         # 32x32 / 64x64 seamless 3D surface textures
├── data/
│   ├── combatants/       # hero.tres, slime.tres, skeleton.tres
│   ├── skills/           # slash_wave.tres, ember_mend.tres, slime_lunge.tres, bone_cleave.tres
│   ├── items/            # herb_potion.tres, azure_dew.tres
│   ├── encounters/       # encounter_slime.tres, encounter_skeleton.tres
│   └── dialogues/        # elder_intro.tres, campfire_rest.tres, signpost_ruins.tres
├── scenes/
│   ├── main/             # GameRoot.tscn, TransitionOverlay.tscn
│   ├── overworld/        # RuinsCampOverworld.tscn, Player.tscn, Npc.tscn, OverworldEnemy.tscn, Campfire.tscn, Chest.tscn
│   ├── battle/           # BattleArena.tscn, BattleUnit.tscn, DamagePopup.tscn
│   └── ui/               # OverworldHud.tscn, DialogueBox.tscn, BattleHud.tscn
├── scripts/
│   ├── core/             # GameRoot.gd, PartyState.gd, AudioManager.gd, Resource scripts
│   ├── overworld/        # PlayerController.gd, FollowCamera.gd, Interactable.gd, OverworldEnemy.gd, FlickerLight.gd
│   ├── battle/           # BattleEngine.gd (pure logic), BattleController.gd (3D staging), BattleUnit.gd, DamagePopup.gd
│   └── ui/               # OverworldHud.gd, DialogueBox.gd, BattleHud.gd, TransitionOverlay.gd
└── tests/                # Headless unit & smoke test scripts
```

### 3.2 Core Ownership & Decoupling
- **`GameRoot` (`scenes/main/GameRoot.tscn`):** Main scene configured in `project.godot`. Owns global state (`EXPLORING`, `DIALOGUE`, `TRANSITION`, `BATTLE`, `GAME_OVER`), `PartyState`, `TransitionOverlay`, `RuinsCampOverworld`, dynamically mounted `BattleArena`, and UI overlays.
- **Strict Isolation:**
  - `RuinsCampOverworld` never imports or instantiates `BattleArena`. It emits `encounter_triggered(encounter: EncounterData, enemy_id: String)`, `dialogue_requested(dialogue: DialogueData)`, and `rest_requested()`.
  - `BattleArena` never references `RuinsCampOverworld`. It initializes from `(PartyState, EncounterData)` and emits `battle_finished(result: Dictionary)`.
  - `BattleEngine` is a pure `RefCounted` logic class with zero `Node3D`/`SceneTree` dependencies, enabling fast deterministic headless unit tests.

### 3.3 State Flow
1. **Start (`EXPLORING`):** Player spawns near the campfire in `RuinsCampOverworld`. Overworld HUD displays Hero LV/HP/MP and control hints.
2. **Dialogue / Interact (`EXPLORING` → `DIALOGUE` → `EXPLORING`):** Pressing `E`/`Enter`/`Space` near NPC, signpost, campfire, or chest pauses movement and enemy AI, shows `DialogueBox` (typewriter reveal), applies side effects (full HP/MP heal at campfire; add item & flip chest open state), and resumes exploration.
3. **Encounter (`EXPLORING` → `TRANSITION` → `BATTLE`):** Touching a patrolling enemy emits `encounter_triggered`. `GameRoot` locks input, fades `TransitionOverlay` to black (`0.25s`), disables & hides `RuinsCampOverworld`, instantiates `BattleArena`, activates `BattleCamera`, and fades in (`0.25s`).
4. **Victory (`BATTLE` → `TRANSITION` → `EXPLORING`):** `BattleArena` applies EXP/level-up/loot to `PartyState`. After player confirms the victory banner, `GameRoot` fades out, removes `BattleArena`, marks `enemy_id` defeated in `PartyState`, hides/frees that overworld enemy, grants `1.5s` encounter immunity, and resumes `RuinsCampOverworld`.
5. **Defeat (`BATTLE` → `GAME_OVER` → `TRANSITION` → `EXPLORING`):** Shows Game Over overlay with a single button: **「在篝火处苏醒」(Respawn at Campfire)** — restores Hero to full HP/MP, returns Hero to campfire spawn point, resets undefeated overworld enemies to their home patrol points, and keeps already-defeated enemies/opened chests intact.

### 3.4 Map Layout (`RuinsCampOverworld`, `28m × 22m`)
- **South — Campfire Safe Zone (`z: +4 .. +10`):** Central crackling campfire (interactive heal), Elder NPC (`npc_elder`) standing beside it, wooden signpost pointing north, surrounding boulders and pine trees framing the foreground.
- **Middle — Forest Stone Path (`z: -3 .. +4`):** Winding mossy flagstone path flanked by 2.5D pines and bushes; 1 patrolling **Luminous Slime** (`enemy_slime_01`) walking a simple loop.
- **North — Elevated Ancient Ruins (`z: -11 .. -3`, elevation `y = +1.2m`):** Wide stone staircase ascending to a ruined temple terrace with broken columns, two lit stone braziers, 1 patrolling **Ruins Skeleton** (`enemy_skeleton_01`), and a **Treasure Chest** behind the ruins granting `2× 草药药水` + `1× 蓝晶露`.
- **Encounter Compositions:**
  - `encounter_slime` (triggered by `enemy_slime_01`): `1× Luminous Slime` (gentle single-target intro battle).
  - `encounter_skeleton` (triggered by `enemy_skeleton_01`): `1× Ruins Skeleton + 1× Luminous Slime` (multi-target tactical climax battle).

### 3.5 Data-Driven Resources (`scripts/core/resources/`)
- `CombatantData`: `id`, `display_name`, `max_hp`, `max_mp`, `attack`, `defense`, `speed`, `exp_reward`, `sprite_texture`, `hframes`, `vframes`, `idle_row`, `is_player`, `skills: Array[SkillData]`
- `SkillData`: `id`, `display_name`, `description`, `mp_cost`, `power_multiplier`, `heal_ratio`, `target_type` (`ENEMY_SINGLE` / `SELF`), `vfx_type` (`SLASH` / `EMBER` / `HEAL`)
- `ItemData`: `id`, `display_name`, `description`, `hp_restore`, `mp_restore`
- `EncounterData`: `encounter_id`, `enemy_units: Array[CombatantData]`, `exp_bonus`, `drop_item: ItemData`, `drop_count`
- `DialogueData`: `speaker_name`, `lines: PackedStringArray`

---

## 4. Turn-Based Battle System, UI & Verification

### 4.1 `BattleEngine` Rules (Pure Logic)
- **Combatant Runtime State (`BattleActor`):** Tracks `id`, `data`, `is_player`, `hp`, `max_hp`, `mp`, `max_mp`, `attack`, `defense`, `speed`, `is_defending`, `alive`.
- **Turn Order:** At round start, sort all alive actors by `speed + randi_range(-2, 2)` descending. Dead actors are skipped cleanly.
- **Player Commands:**
  - **攻击 (Attack):** `0 MP`. Damage = `max(1, round((atk * 1.0 - def * 0.5) * randf_range(0.9, 1.1)))`. `15%` crit chance (`×1.5`). Halved if target `is_defending`.
  - **技能 (Skill):**
    - `裂空斩` (`6 MP`, `ENEMY_SINGLE`, `1.65×` physical multiplier, `15%` crit).
    - `篝火祈愿` (`5 MP`, `SELF`, heals `round(max_hp * 0.45)` HP).
  - **防御 (Defend):** Sets `is_defending = true` until this actor's next turn and restores `+3 MP` (clamped to `max_mp`).
  - **道具 (Item):** Consumes 1 item from `PartyState.inventory` (`草药药水`: `+40 HP`; `蓝晶露`: `+15 MP`). Disabled when quantity is `0`.
- **Enemy AI:**
  - **Luminous Slime:** 75% normal tackle (`1.0×`), 25% `微光扑击` (`1.3×`, higher priority below 50% HP).
  - **Ruins Skeleton:** 60% sword slash (`1.0×`), 25% `骨刃强袭` (`1.45×`), 15% `举盾防御` (`is_defending = true`).
- **Progression (Level Up):**
  - Hero starts at Level 1 (`max_hp = 80`, `max_mp = 24`, `attack = 18`, `defense = 8`, `speed = 12`), inventory: `2× 草药药水`, `1× 蓝晶露`.
  - Threshold: `exp_to_next = level * 30`. Leveling up grants `+15 max_hp`, `+4 max_mp`, `+3 attack`, `+2 defense`, `+1 speed` and heals the gained HP/MP delta.

### 4.2 3D Battle Staging (`BattleArena`) & Game Feel
- **Layout:** Elevated stone ruins platform with twilight sky, two flickering braziers, subtle DoF, left slots for 1–2 enemies (`x = -2.6, z = ±1.1`), right slot for Hero (`x = +2.6, z = 0.0`), low-angle `BattleCamera` (`FOV = 32°`, position `(0.4, 2.8, 8.6)` looking at `(0, 0.9, 0)`).
- **Action Choreography:**
  - Attacker dashes toward target (`0.16s` Tween) → plays slash/ember pixel VFX + `0.05s` hit-stop → target flashes white (`modulate` pulse), nudges backward, triggers `BattleCamera` micro-shake, spawns floating `DamagePopup` (gold & scaled up on crit; green on heal; cyan on MP restore) → attacker hops back (`0.18s`).
  - Defeated enemies fade/dissolve cleanly and leave their slot empty.

### 4.3 UI & Input Mapping
- **Controls (`project.godot` InputMap):**
  - `move_up` (`W`, `Up`), `move_down` (`S`, `Down`), `move_left` (`A`, `Left`), `move_right` (`D`, `Right`)
  - `interact` (`E`, `Enter`, `Space`)
  - `ui_cancel` (`Escape`, `Backspace`)
  - Full mouse click support across all battle menus, submenus, and enemy target buttons.
- **Visual Style:** Deep indigo translucent panels (`#13192be6`), crisp 2px warm-gold borders (`#d8b46a`), clean readable typography with subtle shadow.
  - `OverworldHud`: Compact top-left Hero status card (LV / HP bar / MP bar) + bottom-right keybind hint strip.
  - `DialogueBox`: Bottom panel with speaker badge, typewriter text reveal (press `interact` to finish current line immediately or advance to next line).
  - `BattleHud`: Top turn-order bar, top-center concise action banner, bottom-left Hero status card, bottom-right 2×2 command grid (`攻击 / 技能 / 防御 / 道具`) with expandable skill/item/target subpanel, and modal Victory / Game Over overlays.

### 4.4 Error Handling & Edge Cases
- **Transition Guard:** Ignore all interact/encounter signals while `state != EXPLORING`.
- **Post-Battle Immunity:** `1.5s` grace timer on returning from battle prevents instant re-trigger if another enemy is nearby.
- **Resource & Inventory Guards:** Insufficient MP or `0`-count items cannot be executed and show clear disabled styling + feedback sound; attacking a dead target auto-retargts the first alive enemy if stale.
- **Headless Safety:** Audio playback and visual tweens gracefully no-op or stay decoupled from `BattleEngine` so headless automated tests run deterministically without display dependencies.

### 4.5 Verification Plan
1. **Unit Tests (`tests/run_tests.gd`):** Executed via `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/run_tests.gd` covering:
   - Basic attack damage bounds & crit multiplier
   - Defend halving incoming damage & restoring `+3 MP`
   - Skill MP deduction, insufficient-MP rejection, and Ember Mend healing clamp
   - Item consumption & empty-stock rejection
   - Victory, defeat, EXP grant, and level-up stat increases
   - Scene instantiation smoke test for `GameRoot.tscn`, `RuinsCampOverworld.tscn`, and `BattleArena.tscn`
2. **Asset Integrity Check:** Verify all generated `nb3` character sheets (`hero`, `elder`, `skeleton`) have valid dimensions, clean alpha transparency, and zero Godot import errors.
3. **Live Playthrough Verification:** Launch Godot 4.8 and verify overworld movement, lighting/DoF atmosphere, campfire heal, NPC dialogue, chest pickup, enemy alert/chase, battle flow, victory return, and defeat respawn.
