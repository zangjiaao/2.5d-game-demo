# Made-in-Abyss Dual-Layer Open-World Biomes Design (Layer 1 & Layer 2)

**Date:** 2026-12-26  
**Scope:** Re-architect **Abyss Layer 1 (`AbyssLayer1.tscn`)** from an enclosed teal-brick dungeon well into a sunlit open-air highland canyon (*Edge of the Abyss*), and build a brand-new **Abyss Layer 2 (`AbyssLayer2.tscn`)** as a surreal violet-emerald *Inverted Forest* (*Forest of Temptation*) with a Seeker Camp tree-hollow outpost, *Made in Abyss*-inspired monsters, lore, puzzles, and boss encounter.

---

## 1. Core World Philosophy: Distinct Open-Air Biomes, Not Dungeons

In *Made in Abyss*, the Abyss is over 1,000 meters wide — descending does not trap delvers inside a cramped stone dungeon. Instead, each layer feels like a completely distinct open world with its own sky atmosphere, ecology, lighting palette, vertical scale, and ascending Curse lore:

| Layer | Name & Depth | Palette & Sky | Signature Landmarks | Lore & Monsters |
|---|---|---|---|---|
| **Layer 1** | **深界一层 · 阿比斯之渊** (0–1,350m) | Crisp azure daylight sky, golden diagonal sunbeams, distant hazy 1km canyon horizon, emerald grass & sparkling turquoise river | Cliffside Waterfall, Wooden Suspension Rope Bridge, Delver Windmill & Pulley Dock, Open-Air Mossy Highland Ruins, Burial Altar, Layer 2 Violet-Mist Overlook | Silkfang (`丝牙蛇`), Hammerbeak (`锤喙鸟`), Abyssal Warden (`浅渊守望者`); Prayer Stele & Mild Ascending Curse lore |
| **Layer 2** | **深界二层 · 诱惑之森 / 逆之森** (1,350–2,600m) | Surreal deep violet-indigo twilight haze, eerie teal-purple bioluminescent fog, drifting spores | **Inverted Forest** (colossal upside-down trees hanging from upper canopy cliffs), **Tree-Hollow Seeker Camp** (Outpost Watcher NPC + Campfire + Resupply), Giant Glowing Mushrooms, Suspended Root Walkways, **Layer 3 Great Fault Overlook** | Corpse-Weeper (`泣尸鸟`), Inbyo Stalker (`暗影茵必幼`), Boss **「逆森泣尸巨枭」** (`Sovereign Corpse-Weeper`); Heavy Curse, Whistle Ranks & Forbidden Relic Eira lore |

---

## 2. Layer 1 Redesign: `AbyssLayer1.tscn` (`56m × 48m`)

### Eliminating the "Brick Well" & Clipping Bug
- Remove the tight `r = 23.5m` `ToweringChasmWall` cylinder that previously boxed in the player and sliced across the north pit.
- Replace with **distant misty crater cliffs** positioned at `r = 56m..66m` blended softly into bright azure sky fog (`density = 0.0045`), giving an unmistakable sense of a kilometer-wide sunlit canyon.
- Keep all walking surfaces, ramps, bridge transitions, and overlook guardrails **flush & airtight** (verified by Jolt physics tests).

### Spatial Layout (`X: -24..+24`, `Z: -20..+20`)
1. **South Delver Gondola Landing (`z = +15..+20`)**: Flush wooden dock (`abyss_return_lift` back to Forest Great Abyss Rim), Delver Windmill Tower (`windmill_prop.png`), warm Campfire (`abyss_campfire`), and **Prayer Stele** introducing Layer 1's mild Ascending Curse & whistle ranks.
2. **Central Sunlit Valley & Waterfall Ravine (`z = +2..+12`)**:
   - West cliffside cascades a **Sparkling Turquoise Waterfall** into a shallow canyon river (`z = +6..+9`) running West → East.
   - A wide **Wooden Suspension Rope Bridge** (`x = -3.2..+3.2, z = +4..+11`, flush top `y = +0.04` with left/right wooden rope rails) carries the party across the sunlit river.
   - Patrolling **丝牙蛇 (`Silkfang`, `enemy_abyss_silkfang_01`)** in the sunlit south-west grass and **锤喙鸟 (`Hammerbeak`, `enemy_abyss_hammerbeak_01`)** patrolling the north-east sunlit meadow.
3. **West Mossy Cliff Ruin (`x = -20..-10, z = -4..+5, y = +1.2m`)**: Smooth east-facing stone ramp (`z = +0.5`) leading up to the open-air ruin terrace with `RunePushBlock`, `WestPressurePlate`, and `ResetAltar`.
4. **East Sunlit Windmill Terrace (`x = +10..+20, z = -4..+5, y = +1.2m`)**: Smooth west-facing stone ramp (`z = +0.5`) leading up to `EastCrystalSwitch` and `AbyssSecretChest`.
5. **North Open-Air Ancient Burial Altar (`x = -8..+8, z = -15..-6`)**: Weathered sunlit columns & prayer stones (zero opaque indoor dividing walls blocking view!), shimmering `BossBarrierGate` (opens when West Plate + East Crystal are lit), and Layer 1 Boss **「浅渊守望者」** (`boss_abyss_warden_npc`).
6. **North Cliff Overlook & Layer 2 Rope-Lift (`z = -19..-15`)**: Panoramic `CameraVistaZone` overlooking the swirling **violet-emerald mist canopy of Layer 2** far below (positioned cleanly north of `z = -20` with zero overlapping walls!), plus `abyss_layer2_lift` descending directly into `AbyssLayer2.tscn` once the Warden is defeated.

---

## 3. New Zone: `AbyssLayer2.tscn` — 深界二层 · 诱惑之森 (`56m × 48m`)

### Atmosphere & Signature Visuals
- Deep violet-indigo twilight sky (`sky_top: #110b24`, `horizon: #311d52`), violet-emerald mist fog (`Color(0.18, 0.13, 0.32)`, `density = 0.011`), bioluminescent teal/purple point lights, and drifting glowing forest spores.
- **Colossal Inverted Trees (`InvertedTree_*`)**: 12 massive gnarled tree trunks anchored to overhead cliff canopies (`y = +14m`) with sprawling downward branches & hanging glowing emerald-violet foliage canopies (`y = +5m..+10m`) framing the upper screen — immediately readable as the legendary **逆之森** without obstructing ground gameplay!
- **Giant Glowing Mushrooms (`giant_mushroom.png`)** and gnarled surface roots winding over deep violet-moss earth (`inverted_moss.png`).

### Spatial Layout (`X: -24..+24`, `Z: -20..+20`)
1. **South-Central Arrival & Tree-Hollow Seeker Camp (`x = -18..-5, z = +8..+17`)**:
   - Arrival Rope-Lift Dock (`abyss2_return_lift` ascending back to Layer 1 with a brief Ascending Curse lore reminder!).
   - **「门之大树 · 树洞监视基地」 (Seeker Camp)**: Hollowed ancient colossal tree trunk (`inverted_bark.png`) with warm timber decks, hanging amber lanterns, **Layer 2 Campfire** (`abyss2_campfire` — heal + save), and **黑笛守望者 · 维尔 (`npc_watcher_will`)** who shares Layer 2 survival lore, reveals Eira's ancient relic origin, and opens an outpost supply shop.
2. **Branching Inverted Forest Exploration (`z = -8..+8`)**:
   - **West Inverted Canopy Trail**: Winding mossy path beneath hanging giant trees, patrolled by **泣尸鸟 (`Corpse-Weeper`, `enemy_abyss2_weeper_01`)**, leading to **Relic Beacon West (`beacon_west`)** and a hidden Relic Chest (`abyss2_chest_west`).
   - **Central Root Bridge**: Elevated gnarled-wood bridge crossing a bioluminescent violet ravine, holding **Relic Beacon Center (`beacon_center`)**.
   - **East Giant Mushroom Hollow**: Glowing fungal glade patrolled by **暗影茵必幼 (`Inbyo Stalker`, `enemy_abyss2_inbyo_01`)**, leading to **Relic Beacon East (`beacon_east`)** and a Mega Supply Chest (`abyss2_chest_east`).
3. **North Abyssal Miasma Curtain & Boss Clearing (`z = -16..-8`)**:
   - `MiasmaBarrierGate` (`SealedGate` requiring `["abyss2_beacon_west", "abyss2_beacon_center", "abyss2_beacon_east"]`) — lighting all 3 hanging Relic Beacons dispels the toxic purple curtain!
   - Layer 2 Apex Boss: **「逆森泣尸巨枭」 (`boss_corpse_sovereign_npc`)** — fast, eerie predator with charge telegraph (`万骸哀鸣`) and Phase 2 frenzy.
4. **North Layer 3 Great Fault Overlook (`z = -20..-16`)**:
   - Panoramic `CameraVistaZone` gazing down into the colossal sheer vertical cliff drop of **深界三层 · 大断层 (Great Fault)**, plus **先辈探窟纪念碑 (`layer3_fault_monument`)** triggering the Chapter 1 Finale / Chapter 2 preview dialogue with Eira unlocking a core memory fragment!

---

## 4. Data, Combat, Economy & Testing Integration

- **New Skills (`data/skills/`)**:
  - `silk_bind.tres` (Silkfang venomous silk strike)
  - `hammer_smash.tres` (Hammerbeak heavy slam)
  - `mimic_wail.tres` (Corpse-Weeper eerie AoE cry)
  - `shadow_pounce.tres` (Inbyo rapid ambush slash)
  - `sovereign_requiem.tres` (Boss Sovereign Corpse-Weeper charged AoE wail)
- **New Combatants & Encounters**:
  - Layer 1: `silkfang.tres`, `hammerbeak.tres` (+ encounters)
  - Layer 2: `corpse_weeper.tres`, `inbyo.tres`, `boss_corpse_sovereign.tres` (+ encounters)
- **Battle Lighting Themes (`BattleController.gd`)**:
  - `"abyss_sunlit"`: Bright azure sky, golden sunlit canyon lighting for Layer 1 battles.
  - `"abyss_inverted"`: Deep violet-emerald twilight mist for Layer 2 battles.
- **PartyState & Guild Bounties**:
  - Quest stages extended cleanly through Stage 6 (Layer 2 exploration) → Stage 7 (Sovereign Corpse-Weeper defeated & Great Fault Overlook reached).
  - Updated Guild Bounties to cover Forest Slimes, Layer 1 Silkfang/Hammerbeak, and Layer 2 Corpse-Weeper/Inbyo.
- **Automated Verification**:
  - Unit tests (`tests/run_tests.gd`): Validate all new Layer 1/2 resources, scenes, Layer 2 boss fight & bounties.
  - Jolt Physics tests (`tests/test_physics.tscn`): Validate Town Overlook, Forest GondolaDeck (flush + rails + walk-back), Layer 1 Waterfall Bridge + Ramps + Layer 2 Vista, and Layer 2 Root Bridge + 3 Relic Beacons + Miasma Gate + Great Fault Vista.
  - Live Forward+ Screenshots: Inspect Layer 1 sunlit valley, Layer 1 waterfall/ruins, Layer 2 Seeker Camp & Inverted Trees, and Layer 2 battle stage visually before pushing.
