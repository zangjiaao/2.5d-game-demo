# HD-2D Abyss RPG — Milestone 2 (Chapter 1: The Call of the Abyss) Design Specification

**Date:** 2026-12-26  
**Engine:** Godot 4.8 (`Forward Plus` renderer, `Jolt Physics` 3D)  
**Project Root:** `/Volumes/T3/Games/demo/2.5d-game-demo`

---

## 1. Goal & Scope

Expand the Milestone 1 vertical slice into a complete, story-driven **Chapter 1** inspired by *Made in Abyss*: combining **town life, rescue drama, recharging a mysterious mechanical girl, dual-character exploration & combat, temple puzzles, and descending into Abyss Layer 1**.

### In Scope (Milestone 2 / Chapter 1)
1. **3 Connected HD-2D Zones (Distinct `WorldEnvironment` Atmospheres):**
   - **Zone 0 — `AbyssEdgeTown`（渊畔镇，暖琥珀黄昏）**：Hero's hometown, Campfire Elder's workshop, Apothecary shop, Friends A (`凯恩`) & B (`米拉`), resting spot for the unconscious Mechanical Girl (`艾拉`), town campfire (full heal + JSON save), north gate to the Outer Forest.
   - **Zone 1 — `RuinsCampOverworld`（镇外森林与森林神庙，冷蓝月夜）**：Upgraded existing zone with south portal back to town, patrolling Luminous Slime & Ruins Skeleton, scripted rescue crisis encounter on the terrace, **3-Brazier Rune Sequence Puzzle** (`左 → 右 → 中`) unsealing the north Abyss Gate, and glowing Abyss Shaft portal to Layer 1.
   - **Zone 2 — `AbyssLayer1`（深渊第一层·翠影浅渊，幽翠生物发光地下洞窟）**：Bioluminescent teal-emerald cavern with glowing moss/crystals, Abyssal Crystal Slime patrols, **Push-Block + Pressure Plate + Crystal Switch** dual temple puzzle (with one-button Reset Altar), secret temple chest, Layer 1 Boss **「浅渊守望者」(Abyssal Warden)**, and unlocked stairs previewing Layer 2.
2. **Chapter 1 Story & Quest Chain (7 Stages, `quest_stage` 0–6):**
   - `Stage 0` (**日常打工**): Talk to Elder in Abyss Edge Town to take a forest material gathering job; Friend A (`凯恩`) rushes in / calls for urgent help at the town square — he and Friend B (`米拉`) ran into a terrifying beast in the forest ruins and Friend B is trapped!
   - `Stage 1` (**紧急营救 & 机械少女天降救场**): Rush to the Outer Forest ruins terrace with Friend A (`凯恩` temporarily joins as guest ally!). Engage the **Scripted Crisis Battle** against the **「深渊暴走兽」**; at the climax (Round 2 or low HP), the mysterious **Mechanical Girl「艾拉」(Eira)** descends into battle, unleashes a massive arcane beam (`【星骸破灭炮】` dealing `999` damage) to drive the monster away, and faints from energy depletion!
   - `Stage 2` (**带回小镇 · 寻找充电方案**): Automatic transition back to Abyss Edge Town with Eira resting near the Elder's hearth and Friend B safely back. Elder examines Eira and identifies her as an ancient Abyssal automaton needing a **「高纯微光晶核」** (dropped by the forest Luminous Slime) + **「导能药液」** (provided by the Town Apothecary) to recharge.
   - `Stage 3` (**为机械少女充电 & 苏醒入队**): Collect the Luminous Core (auto-granted if Slime already defeated or upon defeating it) + grab Conductive Solution from Apothecary → interact with resting Eira in town to recharge her! Eira awakens with lost memories, feeling an undeniable pull back to the deep Abyss and an unfinished mission. Hero vows to help her return. **Eira permanently joins the party** (overworld follower + 2-character combat), and Elder hands over the predecessor's Starlight Rubbing (`星象拓片`).
   - `Stage 4` (**森林神庙解谜 · 开启深渊之门**): Return to the Outer Forest ruins terrace with Eira, defeat the Ruins Skeleton if still patrolling, read the stargazing stele, and light the 3 Rune Braziers in order (`左 → 右 → 中`) → the north **Abyss Sealed Gate** descends, revealing the glowing Abyss Shaft!
   - `Stage 5` (**下潜深渊第一层 · 双机关神庙 & 守层 Boss 战**): Descend into `AbyssLayer1` (翠影浅渊). Solve the dual temple puzzle (push the rune block onto the west pressure plate + activate the east resonance crystal) → unseal the secret treasure chest AND the Boss Barrier. Confront & defeat Layer 1 Boss **「浅渊守望者」** (pre-battle dialogue + charge-up telegraph + 50% HP Phase 2).
   - `Stage 6` (**记忆碎片 · 第一章完结**): Recover a resonance memory fragment pointing deeper into the Abyss and unlock the Layer 2 descending stairs (interactable epilogue / teaser), plus celebratory dialogue back in town with Elder and friends. Free exploration & saving remain enabled.
3. **Core Reusable Systems:**
   - `OverworldZone` base class + `ZonePortal` + `SpawnPoint` dynamic zone switching in `GameRoot`.
   - `PartyState` multi-member roster (`Hero`, optional temporary `Friend A`, permanent `Eira`), `gold`, `quest_stage`, `world_flags`, and `SaveManager` (`user://save_slot_1.json` campfire save + `Esc` pause menu load/items/status).
   - `CompanionFollower` breadcrumb trail follower in overworld.
   - Reusable 3D Puzzle Components: `RuneBrazier`, `RuneSequencePuzzle`, `PushBlock` (1.0m grid-snapped Tween + raycast collision guard), `PressurePlate`, `CrystalSwitch`, `ResetAltar`, `SealedGate`.
   - `BattleEngine` & `BattleArena` upgrades: 1–2 player party units, ally-wide healing skills, scripted crisis rescue event, Boss charge telegraph + Phase 2 enrage, and zone-matched battle stage themes (`FOREST_NIGHT` vs `ABYSS_LAYER1`).

### Out of Scope (Deferred to Milestone 3+)
- Abyss Layer 2+ full maps
- Full equipment slots / crafting system
- Background music (BGM) composition and voice acting

---

## 2. Art & Asset Plan

### 2.1 New `nb3-pixel-character-craft` Characters (`studio_64`)
All generated via Nano Banana + `nb3` extractor/assembler into `res://assets/sprites/characters/`:
1. **Mechanical Girl「艾拉」(`eira_walk.png`)**: `topdown4` 4-dir (`S/E/N` + mirrored `W`, `512×256`) — silver-white bob hair, subtle teal-gold mechanical ear-fins/gauntlets, ancient relic cloak & glowing core emblem on chest.
2. **Friend A「凯恩」(`friend_a_idle.png`)**: `S`-facing idle (`512×64`, 8-frame) — upbeat apprentice delver in warm tan vest, red scarf, explorer boots (also stands in battle during the scripted rescue!).
3. **Friend B「米拉」(`friend_b_idle.png`)**: `S`-facing idle (`512×64`, 8-frame) — energetic scout girl in forest-green hood/tunic and leather satchel.
4. **Town Apothecary (`npc_apothecary.png`)**: `S`-facing idle (`512×64`, 8-frame) — friendly herbalist with apron and potion pouch.
5. **Layer 1 Boss「浅渊守望者」(`boss_warden.png`)**: `E`-facing battle/idle sheet (`512×64`, 8-frame, scaled up `1.35×` in 3D for imposing boss stature) — ancient teal-glowing runic armored Abyssal Knight with towering greatsword.

### 2.2 New Procedural World Textures, Props & Monsters (`tools/generate_world_assets.py`)
- **Town Textures:** `cobble_town.png`, `house_wall.png`, `roof_tile.png`.
- **Abyss Layer 1 Textures:** `abyss_floor.png` (dark slate with glowing emerald moss veins), `abyss_wall.png` (carved cavern rock with teal crystal seams), `abyss_pillar.png`.
- **Monsters:** `crystal_slime_sheet.png` (emerald-cyan crystalline Abyss Slime, 4-frame `256×64`), `abyss_beast_sheet.png` (menacing shadowy red-eyed `96×96`×4 crisis beast for the scripted forest rescue).
- **Puzzle & World Props:** `rune_brazier_sheet.png` (off/on frames), `push_block.png` (carved glowing rune cube texture), `pressure_plate_sheet.png` (idle/pressed), `crystal_switch_sheet.png` (dim/lit), `portal_vortex.png`, `eira_sleeping.png` (sleeping/resting mechanical girl sprite for the town recharge scene), `lantern_post.png`, `vfx_beam.png` (Eira's starlight cannon VFX).

---

## 3. System Architecture & Module Boundaries

### 3.1 Multi-Zone Lifecycle (`GameRoot` + `OverworldZone`)
- `GameRoot` owns `ZoneHolder` (holds only the active `OverworldZone`), `BattleHolder`, `PartyState`, `SaveManager`, `UiLayer` (`OverworldHud`, `DialogueBox`, `PauseMenu`, `ShopOverlay`, `GameOverPanel`), and `TransitionOverlay`.
- `OverworldZone` base class provides:
  - `zone_id: String` (`"town"`, `"forest"`, `"abyss_1"`)
  - `battle_theme: String` (`"forest"` or `"abyss"`)
  - `player: PlayerController`, `follower: CompanionFollower`, `overworld_camera: FollowCamera`
  - Signals: `portal_entered(target_zone: String, target_spawn: String)`, `encounter_triggered(encounter: EncounterData, enemy_id: String)`, `interactable_activated(target: OverworldInteractable)`, `puzzle_flag_set(flag_id: String, message: String)`
  - `place_party_at_spawn(spawn_id: String, party: PartyState)` and `sync_world_from_party(party: PartyState)`.
- **Zone Connections:**
  - `town` (`north_gate` portal) ↔ `forest` (`south_exit` spawn/portal)
  - `forest` (`abyss_gate` portal, unlocked by `flag: forest_shrine_solved`) ↔ `abyss_1` (`surface_lift` spawn/portal)

### 3.2 `PartyState` & `SaveManager`
- `PartyMember` inner class: `id`, `data: CombatantData`, `level`, `exp`, `hp`, `mp`, `max_hp`, `max_mp`, `attack`, `defense`, `speed`, `skills: Array[SkillData]`.
- `PartyState` holds:
  - `members: Array[PartyMember]` (index `0` = Hero; index `1` = Eira once recruited)
  - `gold: int` (starts at `20`)
  - `quest_stage: int` (`0..6`)
  - `world_flags: Dictionary` (booleans for puzzles, gates, story beats, key items)
  - `current_zone_id: String` (default `"town"`), `current_spawn_id: String` (default `"home_start"`)
  - `inventory`, `defeated_enemy_ids`, `opened_chest_ids`
  - Backward-compatible accessors for Hero (`hp`, `mp`, `max_hp`, `max_mp`, `level`, etc.) so existing unit tests & HUD code stay clean.
- `SaveManager`:
  - `save_game(party: PartyState, path: String = "user://save_slot_1.json") -> bool`
  - `load_game(party: PartyState, catalog: Dictionary, path: String = "user://save_slot_1.json") -> bool`
  - `has_save(path: String = "user://save_slot_1.json") -> bool`

### 3.3 Puzzle Components (`scripts/overworld/puzzles/`)
- **`RuneSequencePuzzle` + `RuneBrazier`**: Tracks lit sequence against `expected_order = ["left", "right", "center"]`. On exact match, sets `world_flags["forest_shrine_solved"] = true`, plays victory chime, opens north `SealedGate`. On mismatch, flashes warning SFX and resets braziers.
- **`PushBlock`**: Implements `OverworldInteractable` interface (`can_interact()` returns `not locked and not moving`). On `interact`, determines cardinal push direction from `player.global_position -> block.global_position`, checks a 3D physics raycast (`1.0m` ahead) for walls/obstacles, then smoothly Tweens `position += dir * 1.0` (`0.22s`).
- **`PressurePlate`**: `Area3D` detecting `PushBlock` overlap; snaps block cleanly onto plate center, locks block glow, sets `world_flags["abyss1_plate_lit"] = true`, and notifies `AbyssDualPuzzle`.
- **`CrystalSwitch`**: Interactive crystal pillar toggling `world_flags["abyss1_crystal_lit"] = true`.
- **`ResetAltar`**: Interactive stone pedestal returning unlocked `PushBlock` to its starting tile.
- **`SealedGate`**: Watches a `flag_id` (or dual flags); when satisfied, lowers smoothly into floor and disables its `CollisionShape3D`.

### 3.4 Multi-Member Combat, Scripted Rescue & Boss AI (`BattleEngine`)
- `BattleEngine.allies: Array[BattleActor]` replaces single `hero` (keeping `hero` getter = `allies[0]`).
- **New `SkillData.TargetType.ALLY_ALL`**: Heals all alive allies (used by Eira's `群星庇护`).
- **New `SkillData.TargetType.ENEMY_ALL`**: Hits all alive enemies (used by Boss's `翠渊破灭斩` against all allies).
- **Scripted Rescue Battle (`EncounterData.is_scripted_rescue = true`)**:
  - Starts with `Hero` + temporary guest `Friend A (凯恩)` vs `深渊暴走兽` (`HP 999`, high defense).
  - After 2 player turns (or if any ally HP drops below 50%), `BattleController` triggers the **Eira Rescue Sequence**: Eira materializes on the right flank, plays dialogue banner, fires `vfx_beam.png` (`999` damage!) driving the beast away, faints, and emits `battle_finished({"victory": true, "scripted_rescue": true})` → `GameRoot` transitions straight to `AbyssEdgeTown` (`quest_stage = 2`, Eira resting by Elder's hearth).
- **Boss Mechanics (`CombatantData.is_boss = true`, `boss_warden`)**:
  - `HP 175`, `ATK 22`, `DEF 9`, `SPD 11`, `EXP 90`, `Gold 80`.
  - **Charge Telegraph:** Every 3rd boss action sets `is_charging = true` and outputs warning banner (`「浅渊守望者正在汇聚星渊之力！下回合将释放全体强攻【翠渊破灭斩】，建议防御！」`). Next turn fires `翠渊破灭斩` (`1.55×` AoE against all allies; defending halves damage + grants `+3 MP`).
  - **Phase 2 (≤ 50% HP):** Triggers once on crossing 50% HP (`phase2_triggered = true`), boosting `attack += 4` and displaying phase-2 battle dialogue.

### 3.5 UI Upgrades
- `OverworldHud`: Shows 1–2 party member compact status rows, `Gold`, and top-right **Quest Tracker** card (`当前目标`).
- `PauseMenu` (`Esc` key in `EXPLORING` state): Shows party stats, usable inventory items (heal outside battle), current quest details, and **「读取上次篝火存档」** / **「继续冒险」** buttons.
- `ShopOverlay`: Opened from Town Apothecary — buy `草药药水 (20 G)` or `蓝晶露 (25 G)` with instant gold/stock feedback.
- `BattleHud`: Displays 1–2 ally status cards (highlighting the active ally whose turn it is), shows active ally's skills, and allows targeting an ally when using healing items.

---

## 4. Verification Plan
1. **Unit Tests (`tests/run_tests.gd`):**
   - 2-member party turn order, `ALLY_ALL` heal (`群星庇护`), `ENEMY_ALL` AoE boss skill (`翠渊破灭斩`)
   - Boss charge-telegraph turn & 50% HP Phase 2 stat boost
   - Gold awards, shop purchase & insufficient-gold guard
   - `RuneSequencePuzzle` valid sequence & mismatch reset
   - `SaveManager` round-trip JSON save & load (verifying members, gold, quest_stage, flags, inventory, zone)
2. **Jolt Physics & Multi-Zone Regression Tests (`tests/test_physics.gd`):**
   - Existing stairs & defeated enemy collider + leash return tests remain green
   - `town` ↔ `forest` ↔ `abyss_1` scene instantiation & spawn point placement
   - `PushBlock` grid push, wall raycast blocking, `PressurePlate` trigger + `SealedGate` collider disabling, and `ResetAltar` reset
3. **Live Forward+ Visual Verification:**
   - Capture & inspect screenshots of: (1) `AbyssEdgeTown` warm dusk square, (2) `RuinsCampOverworld` rune puzzle + Eira companion following, (3) `AbyssLayer1` bioluminescent cavern & puzzle room, (4) 2-person party vs `浅渊守望者` Boss in the Abyss battle arena.
