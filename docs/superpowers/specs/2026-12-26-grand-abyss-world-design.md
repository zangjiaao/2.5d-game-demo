# HD-2D Abyss RPG — Milestone 3 (Monumental World, Visible Great Abyss & Town Facilities) Design Spec

**Date:** 2026-12-26  
**Engine:** Godot 4.8 (`Forward Plus` + `Jolt Physics`)

---

## 1. Design Objectives

Transform the compact Chapter 1 zones into a **grand, *Made in Abyss*-inspired world** where:
1. **The Colossal Abyss is Truly Visible:** Players see the massive, gaping circular Abyss chasm from both the **Abyss Edge Town North Overlook** and the **Forest Great Abyss Rim** — complete with deep multi-ring cliff walls, bioluminescent crystal strata, swirling mist planes, volumetric light shafts, and an overhanging wooden Delver Gondola Lift.
2. **Descent Matches the Theme:** The Forest Shrine is an eastern wilderness landmark whose 3-brazier rune puzzle unlocks the **「深渊升降机启钥」(Abyss Lift Key)** — empowering the wooden **Delver Gondola Lift** hanging over the northern Great Abyss Rim rather than descending through a temple back wall.
3. **Grand Town (`AbyssEdgeTown`, `44m × 36m`):** Multi-district hometown with South Residential Quarter, Central Market Plaza (Campfire + Apothecary + **Blacksmith Equipment Shop** + **Delver's Guild Bounty Board** + Townsfolk NPCs), West Elevated Elder Research Terrace, and North Abyss Cliff Overlook.
4. **Branching Wilderness Forest (`RuinsCampOverworld`, `54m × 48m`):** South Camp → 3-way crossroads: West **Luminous Grove** (winding trails, 2 slime packs, hidden treasure chest), East **Starlight Forest Shrine** (elevated terrace, Crisis Rescue event, Skeleton patrol, 3-brazier rune puzzle unlocking the Lift Key), North **Great Abyss Rim** (cliff overlook + overhanging Gondola Lift descending into Layer 1).
5. **Monumental Abyss Layer 1 (`AbyssLayer1`, `40m × 34m`):** Surrounded by towering `16m+` circular chasm walls & dramatic descending shafts of surface light, with a matching wooden Gondola Lift Landing at the south entrance, dual temple puzzle, secret chest, Layer 1 Boss sanctum, and Layer 2 chasm drop-off stairs.

## 2. Systems Added
- **`CameraVistaZone` + `FollowCamera` Panorama Blend:** Smoothly widens FOV (`35° → 45°`), pulls camera back, and adjusts pitch when stepping onto cliff overlooks or the Abyss Rim so the massive 3D chasm fills the frame.
- **Equipment System (`PartyState` + `BlacksmithOverlay` + `SaveManager`):** 4 purchasable/auto-equipped upgrades (`精钢长剑`, `星辉符文剑`, `星能增幅器`, `探窟皮甲`) persisting cleanly in JSON saves and displayed in `PauseMenu`.
- **Delver's Guild Bounty Board (`PartyState` + `GuildBoardOverlay`):** 3 trackable, claimable monster bounties (`slime ×2`, `skeleton ×1`, `crystal_slime ×1`) driving the gold/equipment economy loop.

## 3. Verification
- Headless unit tests (`tests/run_tests.gd`): Equipment purchase, stat stacking, duplicate-buy guard, save/load round-trip, bounty kill tracking & reward claims, all scene loading.
- Jolt Physics & Vista tests (`tests/test_physics.gd`): Panoramic `CameraVistaZone` activation, Forest 3-way paths & Gondola Lift unlock, Abyss Layer 1 puzzles & wall occlusion fade.
- Live Forward+ visual inspection of Town Market & North Abyss Overlook, Forest Great Abyss Rim Gondola, and Towering Abyss Layer 1 interior.
