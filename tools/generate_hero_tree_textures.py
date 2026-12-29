"""Generate Handcrafted Octopath Traveler II HD-2D Pixel-Art Hero Tree Textures.

Outputs crisp 4x nearest-upscaled RGBA PNGs to `assets/textures/hd2d_foliage/`:
  - hero_oak_cluster_back.png   (logical 64x48  -> 256x192, deep shadowed interior oak mass)
  - hero_oak_cluster_main.png   (logical 48x36  -> 192x144, rich mid-tone sunlit oak cluster)
  - hero_oak_cluster_tip.png    (logical 28x24  -> 112x96,  bright outer hanging leaf-tip tuft)
  - hero_pine_bough_back.png    (logical 64x40  -> 256x160, deep cool alpine spruce interior bough)
  - hero_pine_bough_main.png    (logical 52x34  -> 208x136, layered sweeping drooping pine bough)
  - hero_pine_bough_tip.png     (logical 28x22  -> 112x88,  delicate sunlit outer needle tip cluster)
  - hero_bark_albedo.png        (logical 128x128 -> 512x512, seamless warm-brown grooved bark @ 40 px/m)
  - hero_bark_normal.png        (logical 128x128 -> 512x512, subtle bark normal map)
  - hero_bark_roughness.png     (logical 128x128 -> 512x512, matte bark roughness map)

Art Direction & Technical Guarantees:
  - Large readable grouped pixel clusters (ZERO noisy individual scattered leaves)
  - Muted natural Japanese fantasy forest/moss greens with cool deep shadows & warm yellow-green top highlights
  - Selective dark pixel outlines (darker under shadowed bellies, softer along sunlit top ridges)
  - Hard binary alpha cutout (0 or 255), ZERO anti-aliasing
  - 100% full-image BFS Voronoi RGB color bleed into ALL transparent pixels (ZERO white/gray fringes)

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/generate_hero_tree_textures.py
"""

import os
import math
from collections import deque
import bpy
import numpy as np

ROOT = "/Volumes/T3/Games/demo/2.5d-game-demo"
OUT_DIR = os.path.join(ROOT, "assets/textures/hd2d_foliage")
os.makedirs(OUT_DIR, exist_ok=True)


# =============================================================================
# Core Pixel-Art & Alpha-Bleed Utilities
# =============================================================================

def get_border_mask(opaque: np.ndarray) -> np.ndarray:
    trans = ~opaque
    adj = np.zeros_like(opaque)
    adj[1:, :] |= trans[:-1, :]
    adj[:-1, :] |= trans[1:, :]
    adj[:, 1:] |= trans[:, :-1]
    adj[:, :-1] |= trans[:, 1:]
    return opaque & adj


def full_voronoi_rgb_bleed(rgb_255: np.ndarray, opaque: np.ndarray) -> np.ndarray:
    """100% full-image BFS Voronoi RGB fill into ALL transparent pixels.
    Guarantees zero white/gray/black RGB halos under mipmaps or texture filtering.
    """
    h, w, _ = rgb_255.shape
    out = rgb_255.copy()
    filled = opaque.copy()
    q = deque()

    border = get_border_mask(opaque)
    ys, xs = np.nonzero(border)
    for y, x in zip(ys.tolist(), xs.tolist()):
        q.append((y, x))

    while q:
        cy, cx = q.popleft()
        col = out[cy, cx]
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not filled[ny, nx]:
                filled[ny, nx] = True
                out[ny, nx] = col
                q.append((ny, nx))
    return out


def despeckle_mask(opaque: np.ndarray, min_pixels: int = 8) -> np.ndarray:
    """Keep only connected components with at least `min_pixels` pixels."""
    h, w = opaque.shape
    visited = np.zeros((h, w), dtype=bool)
    out = np.zeros_like(opaque)
    for y in range(h):
        for x in range(w):
            if opaque[y, x] and not visited[y, x]:
                q = deque([(y, x)])
                visited[y, x] = True
                pts = []
                while q:
                    cy, cx = q.popleft()
                    pts.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and opaque[ny, nx] and not visited[ny, nx]:
                            visited[ny, nx] = True
                            q.append((ny, nx))
                if len(pts) >= min_pixels:
                    for py, px in pts:
                        out[py, px] = True
    return out


def save_pixel_art_rgba(rgba_255: np.ndarray, filename: str, scale: int = 4, is_non_color: bool = False):
    """Save a crisp nearest-upscaled top-down RGBA numpy array (0..255) via Blender PNG writer."""
    arr = np.clip(rgba_255, 0.0, 255.0).astype(np.float32) / 255.0
    if scale > 1:
        arr = np.repeat(np.repeat(arr, scale, axis=0), scale, axis=1)
    h, w, _ = arr.shape
    # Flip vertically for Blender bottom-to-top pixel buffer
    bu = np.clip(arr[::-1], 0.0, 1.0)
    path = os.path.join(OUT_DIR, filename)
    img = bpy.data.images.new(filename, width=w, height=h, alpha=True, float_buffer=False)
    if is_non_color:
        img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(bu.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)
    return path


def finalize_foliage_canvas(rgb: np.ndarray, opaque: np.ndarray, outline_dark: np.ndarray,
                            outline_soft: np.ndarray, light_score: np.ndarray) -> np.ndarray:
    """Apply clean selective dark pixel outlines, hard binary alpha, and 100% Voronoi RGB bleed."""
    opaque = despeckle_mask(opaque, min_pixels=10)
    h, w = opaque.shape

    # Identify silhouette pixels (opaque pixels touching transparency)
    border = get_border_mask(opaque)
    # Also check whether transparency is BELOW or RIGHT (shadowed underside) vs ABOVE (sunlit ridge)
    trans = ~opaque
    trans_below = np.zeros_like(opaque)
    trans_below[:-1, :] = trans[1:, :]
    trans_below[-1, :] = True
    trans_right = np.zeros_like(opaque)
    trans_right[:, :-1] = trans[:, 1:]
    trans_right[:, -1] = True
    trans_above = np.zeros_like(opaque)
    trans_above[1:, :] = trans[:-1, :]
    trans_above[0, :] = True

    out_rgb = rgb.copy()
    ys, xs = np.nonzero(border)
    for y, x in zip(ys.tolist(), xs.tolist()):
        # Selective outline: strong dark outline on bottom/right/shadowed edges, softer moss outline on sunlit top!
        if trans_below[y, x] or (trans_right[y, x] and light_score[y, x] < 0.55):
            out_rgb[y, x] = outline_dark
        elif trans_above[y, x] and light_score[y, x] >= 0.55:
            # Sunlit top rim: keep slightly darker olive-moss contour (never harsh black!)
            out_rgb[y, x] = outline_soft
        else:
            out_rgb[y, x] = outline_dark if light_score[y, x] < 0.48 else outline_soft

    # 100% full-image Voronoi RGB bleed into EVERY transparent pixel!
    bled_rgb = full_voronoi_rgb_bleed(out_rgb, opaque)

    # Sanity verification: zero white/unfilled transparent pixels!
    assert np.all(bled_rgb.max(axis=-1) < 245.0), "Unexpected near-white RGB pixel after Voronoi bleed!"

    rgba = np.zeros((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = bled_rgb
    rgba[:, :, 3] = np.where(opaque, 255.0, 0.0)
    return rgba


# =============================================================================
# 1. Oak Modular Foliage Clusters (Scalloped Grouped Pixel Leaf Masses)
# =============================================================================

# Octopath II warm-moss / cool-teal-shadow oak pixel ramp (6 stepped tones)
OAK_PAL = {
    "outline_dark": np.array([26, 38, 34], dtype=np.float32),
    "outline_soft": np.array([58, 86, 48], dtype=np.float32),
    "deep":         np.array([36, 62, 58], dtype=np.float32),  # cool deep interior teal-green
    "shadow":       np.array([50, 84, 58], dtype=np.float32),  # cool mossy shadow
    "mid":          np.array([82, 118, 60], dtype=np.float32), # rich muted oak mid-green
    "light":        np.array([120, 152, 68], dtype=np.float32),# warm sunlit moss green
    "highlight":    np.array([162, 184, 88], dtype=np.float32),# golden-lime sunlit top ridge
    "twig_dark":    np.array([58, 40, 28], dtype=np.float32),
    "twig_mid":     np.array([88, 64, 44], dtype=np.float32),
}


def paint_oak_cluster(w: int, h: int, lobes: list, role: str, twigs: list, seed: int) -> np.ndarray:
    """Paint an authentic Octopath II handcrafted scalloped multi-puff oak foliage cluster.

    Each puff in `lobes` is (cx, cy, rx, ry, z_depth, lobe_freq, phase, light_bias):
      - Painted back-to-front so front leaf-puffs overlap and carve crisp 1-2px dark
        crevice shadows into the puffs behind them (matching `foliage_broadleaf.png`!).
      - High-contrast grouped 2x2 leaf-cluster facets + distinct sunlit upper-left caps.
    """
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    opaque = np.zeros((h, w), dtype=bool)
    light_map = np.zeros((h, w), dtype=np.float32)

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    if role == "back":
        ramp = [OAK_PAL["deep"], OAK_PAL["deep"], OAK_PAL["shadow"], OAK_PAL["mid"], OAK_PAL["mid"]]
        outline_soft = OAK_PAL["shadow"]
    elif role == "tip":
        ramp = [OAK_PAL["shadow"], OAK_PAL["mid"], OAK_PAL["light"], OAK_PAL["light"], OAK_PAL["highlight"]]
        outline_soft = np.array([72, 104, 54], dtype=np.float32)
    else:  # main
        ramp = [OAK_PAL["deep"], OAK_PAL["shadow"], OAK_PAL["mid"], OAK_PAL["light"], OAK_PAL["highlight"]]
        outline_soft = OAK_PAL["outline_soft"]

    def paint_twigs():
        for (x0, y0, x1, y1, rad) in twigs:
            steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
            for s in range(steps + 1):
                t = s / max(1, steps)
                px = int(round(x0 + (x1 - x0) * t))
                py = int(round(y0 + (y1 - y0) * t))
                r_int = max(1, int(round(rad)))
                for dy in range(-r_int, r_int + 1):
                    for dx in range(-r_int, r_int + 1):
                        nx, ny = px + dx, py + dy
                        if 0 <= nx < w and 0 <= ny < h and (dx * dx + dy * dy) <= rad * rad + 0.3:
                            opaque[ny, nx] = True
                            rgb[ny, nx] = OAK_PAL["twig_mid"] if dx <= 0 else OAK_PAL["twig_dark"]
                            light_map[ny, nx] = 0.22

    lobes_sorted = sorted(lobes, key=lambda L: L[4])
    twig_painted = False

    # Macro 2x2 grouped leaf-tuft texture pattern (reads as chunky pixel foliage, NEVER single-px noise)
    bx = (xx.astype(np.int32) // 2)
    by = (yy.astype(np.int32) // 2)
    cluster_hash = (((bx * 37 + by * 73 + seed * 19) ^ (bx * 13 + by * 7)) % 11) / 11.0 - 0.5

    for (cx, cy, rx, ry, z_depth, freq, phase, lbias) in lobes_sorted:
        if (not twig_painted) and z_depth >= 0.42:
            paint_twigs()
            twig_painted = True

        dx = (xx - cx) / max(rx, 1.0)
        dy = (yy - cy) / max(ry, 1.0)
        ang = np.arctan2(dy, dx)
        # Distinct oak-leaf scalloped edge with crisp grouped leaf notches
        scallop = (
            1.0
            + 0.17 * np.cos(ang * freq + phase)
            + 0.08 * np.sin(ang * (freq + 2) - phase * 1.4)
        )
        dist = np.sqrt(dx * dx + dy * dy) / scallop
        mask = dist <= 1.0

        # Crisp dark crevice shadow cast onto underlying puffs right below & slightly right
        shadow_dx = (xx - (cx + 0.8)) / max(rx * 1.05, 1.0)
        shadow_dy = (yy - (cy + 1.8)) / max(ry * 1.08, 1.0)
        s_dist = np.sqrt(shadow_dx * shadow_dx + shadow_dy * shadow_dy) / scallop
        cast_mask = (s_dist <= 1.04) & opaque & (~mask)
        if np.any(cast_mask):
            rgb[cast_mask] = np.where(
                (light_map[cast_mask, None] > 0.58),
                OAK_PAL["shadow"],
                OAK_PAL["deep"]
            )
            light_map[cast_mask] = np.minimum(light_map[cast_mask], 0.22)

        # Strong per-puff spherical form shading so every sub-cluster pops in 3D!
        # Upper-left sunlit cap (-dy, -dx), cool deep crescent along bottom rim (+dy)
        lobe_light = (
            0.46
            - 0.52 * dy
            - 0.22 * dx
            - 0.22 * np.clip(dist, 0.0, 1.0) ** 2.2
            + 0.16 * (1.0 - yy / max(h - 1, 1))
            + lbias
            + 0.16 * cluster_hash
        )
        # Leafy crown highlight scallops near upper-left of each puff
        ridge = np.where((dy < -0.10) & (dist > 0.35) & (dist < 0.88), 0.12 * np.cos(ang * freq + phase), 0.0)
        lobe_light = np.clip(lobe_light + ridge, 0.0, 1.0)

        idx = np.zeros_like(lobe_light, dtype=np.int32)
        idx = np.where(lobe_light >= 0.27, 1, idx)
        idx = np.where(lobe_light >= 0.47, 2, idx)
        idx = np.where(lobe_light >= 0.68, 3, idx)
        idx = np.where(lobe_light >= 0.84, 4, idx)

        ys, xs = np.nonzero(mask)
        for y, x in zip(ys.tolist(), xs.tolist()):
            opaque[y, x] = True
            rgb[y, x] = ramp[idx[y, x]]
            light_map[y, x] = lobe_light[y, x]

    if not twig_painted:
        paint_twigs()

    return finalize_foliage_canvas(rgb, opaque, OAK_PAL["outline_dark"], outline_soft, light_map)


def generate_oak_textures():
    # 1) hero_oak_cluster_back.png (64x48 -> 256x192): broad deep shadowed interior oak mass
    # Asymmetrical multi-puff mass, grounded softly near bottom-center with tucked-in woody shadow
    back_lobes = [
        # (cx, cy, rx, ry, z_depth, freq, phase, light_bias)
        (13, 28, 10.5, 9.2,  0.10, 6, 0.4, -0.14),
        (51, 30, 10.8, 9.0,  0.12, 6, 1.9, -0.20),
        (25, 36, 12.0, 8.5,  0.15, 5, 0.8, -0.18),
        (40, 35, 11.5, 8.2,  0.17, 5, 2.3, -0.22),
        (19, 17, 11.0, 9.5,  0.26, 6, 2.1,  0.00),
        (44, 19, 11.2, 9.2,  0.28, 6, 0.6, -0.08),
        (31, 12, 11.8, 8.8,  0.34, 6, 1.3,  0.05),
        (15, 26,  9.2, 8.2,  0.54, 5, 2.7, -0.06),
        (47, 27,  9.5, 8.0,  0.58, 5, 0.3, -0.12),
        (27, 23, 11.0, 9.0,  0.72, 6, 1.5,  0.02),
        (38, 26, 10.2, 8.5,  0.78, 5, 2.4, -0.08),
        (31, 32, 10.5, 7.8,  0.86, 5, 0.9, -0.12),
    ]
    # Short subtle tucked-in woody fork deep inside foliage belly (no awkward protruding stick!)
    back_twigs = [(32, 42, 31, 34, 1.8), (31, 36, 25, 31, 1.1), (32, 36, 38, 32, 1.1)]
    oak_back = paint_oak_cluster(64, 48, back_lobes, "back", back_twigs, seed=101)
    save_pixel_art_rgba(oak_back, "hero_oak_cluster_back.png", scale=4)

    # 2) hero_oak_cluster_main.png (48x36 -> 192x144): rich sculpted multi-puff oak cluster!
    main_lobes = [
        (10, 21, 7.8, 6.8, 0.10, 6, 0.5, -0.10),
        (38, 22, 7.8, 6.8, 0.12, 6, 2.0, -0.16),
        (20, 27, 8.8, 6.4, 0.16, 5, 1.0, -0.14),
        (30, 26, 8.5, 6.4, 0.18, 5, 2.5, -0.18),
        (15, 12, 8.2, 7.0, 0.30, 6, 2.4,  0.10),
        (32, 14, 8.0, 6.8, 0.34, 6, 0.3,  0.00),
        (23,  9, 8.4, 6.4, 0.48, 6, 1.4,  0.16),
        (13, 19, 7.0, 6.2, 0.60, 5, 1.8,  0.04),
        (34, 20, 7.2, 6.2, 0.64, 5, 2.9, -0.06),
        (22, 16, 8.2, 6.8, 0.78, 6, 0.7,  0.10),
        (27, 22, 7.6, 6.2, 0.86, 5, 1.6, -0.02),
    ]
    main_twigs = [(24, 31, 24, 24, 1.4), (24, 27, 19, 23, 0.9)]
    oak_main = paint_oak_cluster(48, 36, main_lobes, "main", main_twigs, seed=202)
    save_pixel_art_rgba(oak_main, "hero_oak_cluster_main.png", scale=4)

    # 3) hero_oak_cluster_tip.png (28x24 -> 112x96): bright asymmetrical outer hanging leaf-tip tuft!
    tip_lobes = [
        ( 7, 13, 5.4, 4.8, 0.14, 5, 0.8,  0.02),
        (20, 14, 5.4, 4.8, 0.18, 5, 2.2, -0.06),
        (14, 17, 6.2, 4.6, 0.25, 5, 1.4, -0.06),
        (10,  8, 5.6, 4.8, 0.52, 5, 2.6,  0.16),
        (18,  9, 5.4, 4.6, 0.58, 5, 0.4,  0.08),
        (13, 12, 5.8, 4.8, 0.82, 5, 1.7,  0.12),
    ]
    tip_twigs = [(14, 20, 14, 16, 1.0)]
    oak_tip = paint_oak_cluster(28, 24, tip_lobes, "tip", tip_twigs, seed=303)
    save_pixel_art_rgba(oak_tip, "hero_oak_cluster_tip.png", scale=4)


# =============================================================================
# 2. Pine Modular Bough Clusters (Lush Asymmetrical Sweeping Conifer Fronds)
# =============================================================================

PINE_PAL = {
    "outline_dark": np.array([20, 34, 34], dtype=np.float32),
    "outline_soft": np.array([48, 78, 50], dtype=np.float32),
    "deep":         np.array([28, 54, 56], dtype=np.float32),  # deep cool blue-spruce shadow
    "shadow":       np.array([40, 76, 58], dtype=np.float32),  # shaded alpine spruce
    "mid":          np.array([66, 106, 62], dtype=np.float32), # natural alpine pine midtone
    "light":        np.array([104, 142, 72], dtype=np.float32),# warm sunlit pine needles
    "highlight":    np.array([144, 170, 88], dtype=np.float32),# golden sunlit needle crest
    "stem_dark":    np.array([54, 36, 26], dtype=np.float32),
    "stem_mid":     np.array([82, 56, 38], dtype=np.float32),
}


def paint_pine_bough(w: int, h: int, fronds: list, stems: list, role: str, seed: int) -> np.ndarray:
    """Paint a lush asymmetrical Octopath II sweeping conifer bough (zero pinholes, zero symmetry!).

    Each frond in `fronds` is (ox, oy, angle_deg, length, width, droop, z_depth, light_bias):
      - Radiates outward & slightly downward in dense overlapping shingled needle fans,
        like real alpine spruce boughs in `foliage_pine.png`.
      - Solid dark interior core + serrated drooping needle tips + crisp sunlit upper needle crests.
    """
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    opaque = np.zeros((h, w), dtype=bool)
    light_map = np.zeros((h, w), dtype=np.float32)

    if role == "back":
        ramp = [PINE_PAL["deep"], PINE_PAL["deep"], PINE_PAL["shadow"], PINE_PAL["mid"], PINE_PAL["mid"]]
        outline_soft = PINE_PAL["shadow"]
    elif role == "tip":
        ramp = [PINE_PAL["shadow"], PINE_PAL["mid"], PINE_PAL["light"], PINE_PAL["light"], PINE_PAL["highlight"]]
        outline_soft = np.array([68, 104, 58], dtype=np.float32)
    else:  # main
        ramp = [PINE_PAL["deep"], PINE_PAL["shadow"], PINE_PAL["mid"], PINE_PAL["light"], PINE_PAL["highlight"]]
        outline_soft = PINE_PAL["outline_soft"]

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    bx = (xx.astype(np.int32) // 2)
    by = (yy.astype(np.int32) // 2)
    cluster_hash = (((bx * 41 + by * 67 + seed * 23) ^ (by * 17 + bx * 5)) % 9) / 9.0 - 0.5

    def paint_stems():
        for (x0, y0, x1, y1, rad) in stems:
            steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
            for s in range(steps + 1):
                t = s / max(1, steps)
                px = int(round(x0 + (x1 - x0) * t))
                py = int(round(y0 + (y1 - y0) * t))
                r_int = max(1, int(round(rad)))
                for dy in range(-r_int, r_int + 1):
                    for dx in range(-r_int, r_int + 1):
                        nx, ny = px + dx, py + dy
                        if 0 <= nx < w and 0 <= ny < h and (dx * dx + dy * dy) <= rad * rad + 0.3:
                            opaque[ny, nx] = True
                            rgb[ny, nx] = PINE_PAL["stem_mid"] if dy <= 0 else PINE_PAL["stem_dark"]
                            light_map[ny, nx] = 0.25

    fronds_sorted = sorted(fronds, key=lambda F: F[6])
    stem_painted = False

    for fi, (ox, oy, ang_deg, length, width, droop, z_depth, lbias) in enumerate(fronds_sorted):
        if (not stem_painted) and z_depth >= 0.45:
            paint_stems()
            stem_painted = True

        rad_a = math.radians(ang_deg)
        dir_x, dir_y = math.cos(rad_a), math.sin(rad_a)
        # Perpendicular pointing roughly UPWARD on screen (negative Y)
        perp_x, perp_y = -dir_y, dir_x
        if perp_y > 0:
            perp_x, perp_y = -perp_x, -perp_y

        rel_x = xx - ox
        rel_y = yy - oy
        along = rel_x * dir_x + rel_y * dir_y
        t = along / max(length, 1.0)
        droop_shift = droop * (np.clip(t, 0.0, 1.2) ** 1.65)
        across = rel_x * perp_x + (rel_y - droop_shift) * perp_y

        # Lush feathered spruce frond: full rounded base -> broad mid -> crisp tapered tip!
        t_c = np.clip(t, 0.0, 1.0)
        env = np.sin(t_c * math.pi * 0.85 + 0.28) * (1.0 - 0.58 * (t_c ** 2.0))
        # Stepped needle tufts along the underside & outer edge (unique phase per frond!)
        serrate = 1.0 + 0.24 * np.sin(t * 15.0 + fi * 1.9 + seed) * np.where(across < 0, 1.2, 0.75)
        half_w = width * 0.5 * env * serrate

        mask = (t >= -0.10) & (t <= 1.02) & (np.abs(across) <= np.maximum(half_w, 0.75))

        # Cast subtle dark crevice shadow beneath this frond onto lower/back fronds
        cast_across = across + 1.9
        cast_mask = (t >= -0.05) & (t <= 1.0) & (np.abs(cast_across) <= np.maximum(half_w * 0.96, 0.7)) & opaque & (~mask)
        if np.any(cast_mask):
            rgb[cast_mask] = np.where(light_map[cast_mask, None] > 0.50, PINE_PAL["shadow"], PINE_PAL["deep"])
            light_map[cast_mask] = np.minimum(light_map[cast_mask], 0.22)

        norm_across = np.clip(across / np.maximum(half_w, 1.0), -1.0, 1.0)
        frond_light = (
            0.44
            + 0.36 * norm_across
            + 0.14 * t_c
            + 0.18 * (1.0 - yy / max(h - 1, 1))
            + lbias
            + 0.12 * cluster_hash
        )
        # Subtle needle-ridge texture aligned along the frond
        frond_light += 0.06 * np.cos(t * 13.0 + norm_across * 2.2 + fi)
        frond_light = np.clip(frond_light, 0.0, 1.0)

        idx = np.zeros_like(frond_light, dtype=np.int32)
        idx = np.where(frond_light >= 0.26, 1, idx)
        idx = np.where(frond_light >= 0.46, 2, idx)
        idx = np.where(frond_light >= 0.68, 3, idx)
        idx = np.where(frond_light >= 0.85, 4, idx)

        ys, xs = np.nonzero(mask)
        for y, x in zip(ys.tolist(), xs.tolist()):
            opaque[y, x] = True
            rgb[y, x] = ramp[idx[y, x]]
            light_map[y, x] = frond_light[y, x]

    if not stem_painted:
        paint_stems()

    # Fill any tiny interior 1-3px enclosed transparent pinholes with deep spruce shadow so boughs look lush!
    trans = ~opaque
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if trans[y, x] and not visited[y, x]:
                visited[y, x] = True; q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if trans[y, x] and not visited[y, x]:
                visited[y, x] = True; q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and trans[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))
    interior_holes = trans & (~visited)
    if np.any(interior_holes):
        opaque[interior_holes] = True
        rgb[interior_holes] = PINE_PAL["deep"]
        light_map[interior_holes] = 0.15

    return finalize_foliage_canvas(rgb, opaque, PINE_PAL["outline_dark"], outline_soft, light_map)


def generate_pine_textures():
    # 1) hero_pine_bough_back.png (64x40 -> 256x160): wide dense cool alpine spruce interior bough
    # Graceful asymmetrical arched sweep: higher central crown, sweeping outward & slightly drooping!
    back_fronds = [
        # (ox, oy, ang_deg, length, width, droop, z_depth, light_bias)
        # Wide lower drooping wings (back shadow layer)
        (28, 22, 166, 26.5, 13.0, 4.8, 0.08, -0.14),
        (36, 23,  16, 25.5, 12.8, 5.2, 0.10, -0.18),
        (30, 26, 138, 19.0, 12.0, 3.0, 0.14, -0.18),
        (35, 26,  44, 18.5, 11.8, 3.2, 0.16, -0.22),
        # Mid sweeping fronds (full solid overlap across center!)
        (29, 17, 176, 26.0, 13.5, 4.2, 0.28, -0.06),
        (35, 18,   5, 25.0, 13.0, 4.5, 0.30, -0.10),
        (32, 16, 198, 21.0, 12.5, 3.0, 0.36, -0.02),
        (32, 16, -16, 20.5, 12.5, 3.0, 0.38, -0.06),
        # Upper arched spruce shoulder
        (31, 13, 214, 15.5, 11.5, 1.8, 0.52,  0.04),
        (33, 13, -32, 15.0, 11.2, 1.8, 0.55,  0.00),
        (32, 14, -86, 10.5, 15.0, 0.0, 0.60,  0.06),
        # Foreground overlapping central needle fans (rich shingled depth!)
        (27, 21, 154, 21.5, 11.5, 3.6, 0.72, -0.02),
        (36, 21,  24, 20.5, 11.2, 3.8, 0.75, -0.08),
        (31, 20, 116, 15.5, 11.0, 2.2, 0.84,  0.00),
        (34, 20,  62, 15.0, 10.8, 2.4, 0.86, -0.06),
    ]
    back_stems = [(32, 31, 32, 20, 1.8), (32, 24, 18, 26, 1.0), (32, 24, 46, 27, 1.0)]
    pine_back = paint_pine_bough(64, 40, back_fronds, back_stems, "back", seed=404)
    save_pixel_art_rgba(pine_back, "hero_pine_bough_back.png", scale=4)

    # 2) hero_pine_bough_main.png (52x34 -> 208x136): lush sweeping sunlit pine needle bough!
    main_fronds = [
        # Lower drooping outer wings
        (23, 19, 165, 22.0, 10.8, 4.4, 0.10, -0.10),
        (29, 20,  16, 21.5, 10.5, 4.6, 0.12, -0.14),
        (24, 22, 134, 15.5, 10.0, 2.6, 0.16, -0.14),
        (29, 22,  46, 15.0,  9.8, 2.8, 0.18, -0.18),
        # Mid full sweeping conifer fans
        (24, 14, 177, 21.5, 11.2, 3.8, 0.30,  0.04),
        (28, 15,   4, 20.8, 10.8, 4.0, 0.32, -0.02),
        (26, 13, 200, 17.0, 10.5, 2.4, 0.40,  0.08),
        (26, 13, -18, 16.5, 10.2, 2.4, 0.42,  0.02),
        # Upper arched sunlit crest
        (25, 11, 216, 12.5,  9.5, 1.4, 0.56,  0.14),
        (27, 11, -34, 12.0,  9.2, 1.4, 0.58,  0.08),
        (26, 12, -92,  9.5, 12.5, 0.0, 0.62,  0.16),
        # Front shingled drooping needle sprays (gives unmistakable Octopath layered bough feel!)
        (22, 17, 152, 17.5,  9.6, 3.2, 0.74,  0.08),
        (29, 18,  26, 17.0,  9.4, 3.4, 0.76,  0.02),
        (25, 17, 112, 13.0,  9.2, 2.0, 0.86,  0.12),
        (28, 17,  64, 12.5,  9.0, 2.2, 0.88,  0.04),
    ]
    main_stems = [(26, 27, 26, 17, 1.5), (26, 21, 14, 22, 0.9), (26, 21, 38, 23, 0.9)]
    pine_main = paint_pine_bough(52, 34, main_fronds, main_stems, "main", seed=505)
    save_pixel_art_rgba(pine_main, "hero_pine_bough_main.png", scale=4)

    # 3) hero_pine_bough_tip.png (28x22 -> 112x88): delicate sunlit outer needle tip spray!
    tip_fronds = [
        (13, 14, 168, 12.0, 7.2, 2.4, 0.14,  0.00),
        (15, 14,  14, 11.5, 7.0, 2.6, 0.16, -0.04),
        (13, 11, 196, 10.5, 7.0, 1.6, 0.36,  0.10),
        (15, 11, -18, 10.0, 6.8, 1.6, 0.38,  0.06),
        (14, 12, -88, 10.2, 8.2, 0.0, 0.62,  0.18),
        (12, 13, 142,  9.2, 6.4, 1.6, 0.78,  0.08),
        (16, 13,  36,  8.8, 6.2, 1.8, 0.82,  0.02),
        (14, 14,  96,  6.5, 6.6, 0.8, 0.88,  0.04),
    ]
    tip_stems = [(14, 19, 14, 13, 1.0)]
    pine_tip = paint_pine_bough(28, 22, tip_fronds, tip_stems, "tip", seed=606)
    save_pixel_art_rgba(pine_tip, "hero_pine_bough_tip.png", scale=4)


# =============================================================================
# 3. Seamless Warm-Brown Grooved Bark (128x128 logical -> 512x512 @ 40 px/m)
# =============================================================================

def height_to_normal(height: np.ndarray, strength: float = 1.65) -> np.ndarray:
    gx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    gy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    r = ((nx / norm) * 0.5 + 0.5) * 255.0
    g = ((ny / norm) * 0.5 + 0.5) * 255.0
    b = ((nz / norm) * 0.5 + 0.5) * 255.0
    a = np.full_like(r, 255.0)
    return np.stack([r, g, b, a], axis=-1)


def generate_bark_textures():
    """128x128 seamless warm oak/pine grooved bark (albedo + normal + roughness) -> 512x512."""
    W, H = 128, 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    u = xx / W * 2.0 * math.pi
    v = yy / H * 2.0 * math.pi

    # Periodic interlocking vertical bark plates & diamond furrows (100% seamless in X & Y!)
    # 12 primary bark columns per 3.2m tile (~26cm wide bark ridges -> crisp at 40 px/m!)
    warp = 0.42 * np.sin(2.0 * v + 1.0 * u) + 0.24 * np.cos(4.0 * v - 2.0 * u)
    ridge_a = np.abs(np.sin(6.0 * u + warp))
    ridge_b = np.abs(np.sin(6.0 * u - 0.55 * warp + 1.57 + 0.35 * np.sin(3.0 * v)))
    # Horizontal plate breaks along bark strips
    plate_break = 0.5 + 0.5 * np.sin(8.0 * v + 2.0 * np.floor((xx + 4.0 * np.sin(2.0 * v)) / 10.66))
    # Combine into blocky pixel-art bark heightfield
    height = 0.52 * ridge_a + 0.34 * ridge_b + 0.14 * plate_break

    # Subtle 2px vertical wood fiber grain (periodic!)
    grain = 0.055 * np.sin(24.0 * u + 3.0 * np.sin(4.0 * v)) + 0.035 * np.cos(16.0 * v + 12.0 * u)
    height = np.clip(height + grain, 0.0, 1.0)

    # Quantize albedo cleanly into 5 warm earthy pixel-art bark tones (no noisy speckles!)
    bark_cols = np.array([
        [44, 30, 22],   # deep bark fissure
        [64, 44, 32],   # dark furrow wall
        [86, 61, 43],   # rich warm oak bark midtone
        [106, 77, 54],  # sunlit warm brown bark plate
        [124, 92, 66],  # crisp outer bark ridge highlight
    ], dtype=np.float32)

    idx = np.zeros((H, W), dtype=np.int32)
    idx = np.where(height >= 0.28, 1, idx)
    idx = np.where(height >= 0.46, 2, idx)
    idx = np.where(height >= 0.66, 3, idx)
    idx = np.where(height >= 0.82, 4, idx)

    alb_rgb = bark_cols[idx]

    # Add subtle restrained mossy green-brown flecks in deep vertical crevices (Octopath warmth!)
    moss_signal = (
        np.sin(3.0 * u + 2.0 * v) * np.cos(5.0 * u - 3.0 * v)
        + 0.4 * np.sin(7.0 * u + 4.0 * v)
    )
    moss_mask = (height < 0.36) & (moss_signal > 0.72)
    alb_rgb[moss_mask] = np.array([62, 74, 44], dtype=np.float32)

    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, :3] = alb_rgb
    alb[:, :, 3] = 255.0

    # Roughness: deep crevices very matte (~0.95), raised plates matte wood (~0.84)
    rough_val = np.clip(244.0 - height * 32.0, 208.0, 248.0)
    rmap = np.zeros((H, W, 4), dtype=np.float32)
    rmap[:, :, 0] = rough_val
    rmap[:, :, 1] = rough_val
    rmap[:, :, 2] = rough_val
    rmap[:, :, 3] = 255.0

    nmap = height_to_normal(height, strength=1.55)

    save_pixel_art_rgba(alb, "hero_bark_albedo.png", scale=4, is_non_color=False)
    save_pixel_art_rgba(nmap, "hero_bark_normal.png", scale=4, is_non_color=True)
    save_pixel_art_rgba(rmap, "hero_bark_roughness.png", scale=4, is_non_color=True)


if __name__ == "__main__":
    generate_oak_textures()
    generate_pine_textures()
    generate_bark_textures()
    print("HERO_TREE_TEXTURES_DONE:", sorted([f for f in os.listdir(OUT_DIR) if f.startswith("hero_")]))
