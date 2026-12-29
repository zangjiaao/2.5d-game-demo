# AGENTS.md — 2.5D HD-2D Game Demo

Project workspace for a Godot 4.8 (Forward+ / Jolt Physics) + Blender 5.3 HD-2D RPG prototype targeting an *Octopath Traveler II* warm miniature-diorama aesthetic.

## Authoritative References

- Art direction, 40 px/m texel lock, palette, and shader rules: read [docs/design/05_art_direction.md](docs/design/05_art_direction.md) before authoring any textures, materials, or lighting.
- Blender QA & multi-angle contact-sheet validator: run [tools/qa_blender_assets.py](tools/qa_blender_assets.py) on every new or edited `.blend` / `.glb` before importing into Godot.

## Mandatory 3D Asset Production & QA Workflow

Apply all three rules whenever creating or modifying Blender geometry, UVs, or architectural layouts:

1. **Bright Multi-Angle Visual QA Before Engine Import**
   - Render a uniform-lit 4-view contact sheet (`South / East / West / Top`) in headless Blender via `tools/qa_blender_assets.py` and visually inspect every facade, overhang, and interior corner before running Godot gameplay captures.
   - Never rely solely on a single dark/angled gameplay camera to judge geometry or wall seams.

2. **Automated Geometry, BVH Overlap & UV-Stretch Gate**
   - Run `qa_blender_assets.py` (or call `qa_check_collection()` prior to mesh joining) on every exported asset to catch:
     - Unintended volume intersections (e.g., furniture vs. walls/partitions, planters vs. railings, pilasters vs. windows).
     - Floating or disconnected structural members (braces/beams whose ends do not meet posts/beams/walls).
     - Non-square UV stretching (`aspect_ratio > 1.45`) or adjacent same-material wall panels with mismatched vertical UV scale (`scale_ratio > 1.35`).
     - Flipped normals, duplicate overlapping faces, and degenerate triangles.
   - Completion criterion: every reported critical overlap, floating brace, and UV stretch anomaly is resolved or explicitly justified before proceeding to Godot.

3. **World-Space UVs & Structural Architectural Helpers**
   - Map all tiling walls, floors, and cut-out lintels in **world coordinates** (40 px/m = `3.2m` per 128-art-pixel tile; vertical wall bands anchored to the floor's unified `[Z_floor, Z_ceiling]` range) rather than normalizing each sub-box locally to `0..1`.
   - Build half-timber walls, door/window bays, and railings through parametric structural helpers (e.g., `add_timber_bay`) that compute posts, rails, and corner-to-corner braces from shared bay coordinates—never scatter isolated magic-number boxes.
   - Author non-square props (hallway runners, banners, shelves) with native-aspect pixel textures matching their physical proportions.

## Commands & Verification Gate

- **System Python**: macOS `python3` lacks `numpy`/`PIL`; run Python image/mesh tools via `/Applications/Blender.app/Contents/MacOS/Blender --background --python <script.py>`.
- **Blender QA + 4-View Sheet**:
  ```bash
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/qa_blender_assets.py -- --blend assets/blender/beauty_corner/SM_BC_TavernBalcony.blend --out docs/screenshots/qa_balcony.png
  ```
- **Godot Import & Regression Gate** (must pass 100% after scene/script changes):
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/run_tests.gd
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_physics.tscn
  ```
- **GPU Safety**: Keep active shadow-casting `OmniLight3D` count to 1–2 per visible floor (`FloorVisibilityController.gd` disables inactive-floor meshes, particles, and shadows).
- **Repo Hygiene**: Never commit `*.blend1` backups or unused legacy GLBs; keep `.import` files synced via headless `--import`.
