"""Generate crisp Octopath Traveler II style 16-bit/32-bit pixel-art architectural detail
textures + calm calibrated cobblestone/stone PBR maps (40 px/m visual lock).

Outputs to: assets/textures/beauty_corner/
  - bc_window_leaded_{albedo,emission,normal}.png
  - bc_tavern_door_{albedo,normal}.png
  - bc_tavern_sign_albedo.png
  - bc_shutter_{albedo,normal}.png
  - bc_lantern_glass_{albedo,emission}.png
  - bc_flowerbox_albedo.png
  - bc_cobble_calm_{albedo,normal,roughness}.png
  - bc_stone_calm_{albedo,normal,roughness}.png
"""

import os
import math
import bpy
import numpy as np

ROOT = "/Volumes/T3/Games/demo/2.5d-game-demo"
PBR_SRC = os.path.join(ROOT, "assets/textures/hd2d_pbr")
OUT_DIR = os.path.join(ROOT, "assets/textures/beauty_corner")
os.makedirs(OUT_DIR, exist_ok=True)


def load_rgba_topdown(path: str) -> np.ndarray:
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape((h, w, 4))[::-1].copy()


def save_rgba_topdown(arr_f32: np.ndarray, path: str, is_non_color: bool = False):
    h, w, c = arr_f32.shape
    if c == 3:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = arr_f32
    else:
        rgba = arr_f32.astype(np.float32)
    bu = np.clip(rgba[::-1], 0.0, 1.0)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=True, float_buffer=False)
    if is_non_color:
        img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(bu.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def save_pixel_art(arr_rgba_255: np.ndarray, name: str, scale: int = 4, is_non_color: bool = False):
    """Upscale exact pixel-art grid by integer nearest-neighbor factor so UV seams stay crisp."""
    arr = np.clip(arr_rgba_255, 0.0, 255.0) / 255.0
    if scale > 1:
        arr = np.repeat(np.repeat(arr, scale, axis=0), scale, axis=1)
    path = os.path.join(OUT_DIR, name)
    save_rgba_topdown(arr, path, is_non_color=is_non_color)
    return path


def height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """Convert float [0..1] height map (H, W) into OpenGL +Y tangent-space normal RGBA."""
    gx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    gy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx = -gx * strength
    ny = gy * strength  # OpenGL +Y up
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    r = ((nx / norm) * 0.5 + 0.5) * 255.0
    g = ((ny / norm) * 0.5 + 0.5) * 255.0
    b = ((nz / norm) * 0.5 + 0.5) * 255.0
    a = np.full_like(r, 255.0)
    return np.stack([r, g, b, a], axis=-1)


def make_leaded_window():
    """48x64 pixel-art glowing leaded-glass Octopath pub window + emission mask + normal."""
    W, H = 48, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    emi = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.25, dtype=np.float32)
    alb[:, :, 3] = 255.0
    emi[:, :, 3] = 255.0

    # Bayer 4x4 ordered dithering matrix for genuine pixel-art warm gradient!
    bayer = np.array([
        [0, 8, 2, 10],
        [12, 4, 14, 6],
        [3, 11, 1, 9],
        [15, 7, 13, 5],
    ], dtype=np.float32) / 16.0 - 0.5

    # Warm honey-amber interior glass gradient (bright warm cream-gold center, deep amber corners, subtle curtain shadow at top)
    palette_glass = np.array([
        [92, 42, 18],    # deep warm shadow edge
        [156, 76, 26],   # dark amber
        [214, 122, 42],  # rich honey orange
        [244, 174, 72],  # warm golden lantern light
        [255, 224, 132], # bright warm cream core
        [255, 245, 198], # specular highlight hotspot
    ], dtype=np.float32)

    for y in range(H):
        for x in range(W):
            # Normalized coords inside glass area
            nx = (x - W * 0.5) / (W * 0.44)
            ny = (y - H * 0.54) / (H * 0.44)
            dist = math.sqrt(nx * nx * 0.95 + ny * ny * 0.85)
            # Subtle warm curtain drape darkening upper-left and upper-right corners
            curtain = 0.0
            if y < 24 and abs(x - W * 0.5) > (10 + (y * 0.45)):
                curtain = 0.36
            # Subtle interior beam/candle warmth variation
            val = (1.0 - dist * 0.88) - curtain + 0.08 * math.sin(x * 0.32) * math.cos(y * 0.22)
            val = max(0.0, min(1.0, val))
            d = bayer[y % 4, x % 4] * 0.16
            idx = int(round(max(0.0, min(1.0, val + d)) * (len(palette_glass) - 1)))
            c = palette_glass[idx]
            alb[y, x, :3] = c
            # Emission tracks brightness quadratically so core blooms softly
            e_fac = (val ** 1.35) * (0.45 if curtain > 0.1 else 1.0)
            emi[y, x, :3] = c * e_fac
            hmap[y, x] = 0.22 + 0.06 * ((x + y) % 2)

    # Subtle diagonal diamond lead-came lattice inside the glass
    lead_col = np.array([58, 34, 22], dtype=np.float32)
    for y in range(6, H - 6):
        for x in range(5, W - 5):
            if ((x + y) % 10 == 0) or ((x - y) % 10 == 0):
                alb[y, x, :3] = alb[y, x, :3] * 0.35 + lead_col * 0.65
                emi[y, x, :3] *= 0.18
                hmap[y, x] = 0.42

    # Thick dark espresso timber outer frame & central cross mullions
    wood_dark = np.array([46, 30, 22], dtype=np.float32)
    wood_mid = np.array([76, 50, 34], dtype=np.float32)
    wood_hi = np.array([104, 70, 46], dtype=np.float32)

    def paint_wood_rect(x0, y0, x1, y1):
        for y in range(max(0, y0), min(H, y1)):
            for x in range(max(0, x0), min(W, x1)):
                if x == x0 or y == y0:
                    c = wood_hi
                elif x == x1 - 1 or y == y1 - 1:
                    c = wood_dark
                else:
                    grain = ((x * 7 + y * 3) % 5 == 0)
                    c = wood_dark if grain else wood_mid
                alb[y, x, :3] = c
                emi[y, x, :3] = 0.0
                hmap[y, x] = 0.85

    # Outer frame
    paint_wood_rect(0, 0, W, 6)
    paint_wood_rect(0, H - 6, W, H)
    paint_wood_rect(0, 0, 5, H)
    paint_wood_rect(W - 5, 0, W, H)
    # Cross mullions (vertical center + 2 horizontal bars)
    paint_wood_rect(W // 2 - 2, 5, W // 2 + 2, H - 5)
    paint_wood_rect(5, 22, W - 5, 26)
    paint_wood_rect(5, 42, W - 5, 45)

    # Warm reflected rim light along inner edge of mullions
    for y in range(6, H - 6):
        alb[y, 5, :3] = np.clip(alb[y, 5, :3] + np.array([25, 16, 6]), 0, 255)
        alb[y, W - 6, :3] = np.clip(alb[y, W - 6, :3] + np.array([25, 16, 6]), 0, 255)

    save_pixel_art(alb, "bc_window_leaded_albedo.png", scale=4)
    save_pixel_art(emi, "bc_window_leaded_emission.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 3.2), "bc_window_leaded_normal.png", scale=4, is_non_color=True)


def make_tavern_door():
    """48x80 heavy arched medieval oak tavern door with wrought-iron straps & ring handle."""
    W, H = 48, 80
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.5, dtype=np.float32)
    alb[:, :, 3] = 255.0

    # 6 vertical weathered oak planks
    plank_w = 8
    rng = np.random.default_rng(42)
    plank_tints = [
        np.array([94, 62, 38]),
        np.array([82, 53, 33]),
        np.array([102, 68, 42]),
        np.array([88, 58, 36]),
        np.array([98, 65, 40]),
        np.array([78, 50, 31]),
    ]
    for y in range(H):
        # Bottom moisture/moss darkening
        bot_ao = 0.68 + 0.32 * min(1.0, (H - 1 - y) / 16.0)
        # Top arch shadow
        top_ao = 0.72 + 0.28 * min(1.0, y / 12.0)
        for x in range(W):
            p = min(5, x // plank_w)
            lx = x % plank_w
            base = plank_tints[p].astype(np.float32)
            # Vertical wood grain & subtle knot streaks
            grain = math.sin(y * 0.28 + p * 2.1) * 5.0 + (rng.random() - 0.5) * 6.0
            if lx == 0:
                c = np.array([34, 21, 14], dtype=np.float32)
                h = 0.15
            elif lx == 1:
                c = base * 1.12 + grain
                h = 0.68
            elif lx == plank_w - 1:
                c = base * 0.78 + grain
                h = 0.42
            else:
                c = base + grain
                h = 0.58 + 0.04 * math.sin(y * 0.35 + x)
            alb[y, x, :3] = np.clip(c * bot_ao * top_ao, 0, 255)
            hmap[y, x] = h

    # Outer heavy timber border frame
    frame_d = np.array([44, 28, 19], dtype=np.float32)
    frame_m = np.array([68, 44, 28], dtype=np.float32)
    for y in range(H):
        for x in range(W):
            if x < 3 or x >= W - 3 or y < 3 or y >= H - 3:
                alb[y, x, :3] = frame_d if (x == 0 or x == W - 1 or y == 0 or y == H - 1) else frame_m
                hmap[y, x] = 0.78

    # Two thick forged-iron horizontal hinge straps + studs
    iron_d = np.array([28, 30, 36], dtype=np.float32)
    iron_m = np.array([50, 54, 62], dtype=np.float32)
    iron_hi = np.array([88, 92, 102], dtype=np.float32)
    for sy in (18, 56):
        for y in range(sy, sy + 6):
            for x in range(3, 36):
                # Tapering spear tip on right
                if x > 30 and (y == sy or y == sy + 5):
                    continue
                if y == sy:
                    c = iron_hi
                elif y == sy + 5:
                    c = iron_d
                else:
                    c = iron_m
                alb[y, x, :3] = c
                hmap[y, x] = 0.92
            # Drop shadow right below strap
            if sy + 6 < H:
                for x in range(3, 35):
                    alb[sy + 6, x, :3] *= 0.55
        # Iron studs
        for rx in (8, 16, 24, 31):
            alb[sy + 2:sy + 4, rx:rx + 2, :3] = iron_hi
            alb[sy + 3, rx + 1, :3] = iron_d
            hmap[sy + 2:sy + 4, rx:rx + 2] = 1.0

    # Brass/Iron door ring handle on right side (x=37, y=41)
    cx, cy = 37, 41
    for y in range(cy - 6, cy + 7):
        for x in range(cx - 5, cx + 6):
            d = math.hypot(x - cx, y - cy)
            if 3.0 <= d <= 4.8:
                alb[y, x, :3] = np.array([186, 144, 72]) if y < cy else np.array([112, 82, 40])
                hmap[y, x] = 0.98
    alb[cy - 4:cy - 1, cx - 1:cx + 2, :3] = iron_hi

    # Small recessed peep-window grille near upper center
    for y in range(8, 16):
        for x in range(18, 30):
            if y in (8, 15) or x in (18, 29) or x in (22, 25):
                alb[y, x, :3] = iron_d
                hmap[y, x] = 0.85
            else:
                alb[y, x, :3] = np.array([228, 148, 58])  # warm peek of tavern firelight!
                hmap[y, x] = 0.20

    save_pixel_art(alb, "bc_tavern_door_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 3.5), "bc_tavern_door_normal.png", scale=4, is_non_color=True)


def make_tavern_sign():
    """48x36 hanging wooden tavern sign with foaming golden ale mug pixel emblem."""
    W, H = 48, 36
    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0

    # Deep espresso wooden plaque + warm carved wood inset + forged iron rim
    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 2 or y >= H - 2:
                alb[y, x, :3] = np.array([40, 42, 48])  # iron rim
            elif x < 4 or x >= W - 4 or y < 4 or y >= H - 4:
                alb[y, x, :3] = np.array([162, 118, 58])  # warm brass/ochre trim
            else:
                stripe = 8 if (y % 6 == 0) else 0
                alb[y, x, :3] = np.array([74 - stripe, 46 - stripe // 2, 30 - stripe // 2])

    # Golden ale mug icon centered
    for y in range(13, 28):
        for x in range(17, 29):
            shade = 1.0 - abs(x - 21) * 0.04
            c = np.array([228, 164, 58]) * shade
            if y in (15, 25):
                c = np.array([154, 102, 42])  # mug bands
            alb[y, x, :3] = np.clip(c, 0, 255)
    # Mug handle on right
    for y in range(16, 25):
        for x in range(29, 34):
            if y in (16, 17, 23, 24) or x in (32, 33):
                alb[y, x, :3] = np.array([196, 136, 52])
    # Frothy white foam crown!
    for y in range(8, 14):
        for x in range(16, 30):
            d = math.hypot((x - 22.5) * 0.85, (y - 11.5) * 1.3)
            if d < 5.5 or (y >= 11 and 17 <= x <= 28):
                alb[y, x, :3] = np.array([252, 244, 218]) if y < 12 else np.array([224, 206, 170])
    # Foam drip down front
    alb[14:19, 19:21, :3] = np.array([248, 238, 208])
    # Little golden stars flanking mug
    for sx, sy in [(10, 18), (38, 18)]:
        alb[sy - 1:sy + 2, sx, :3] = np.array([244, 198, 92])
        alb[sy, sx - 1:sx + 2, :3] = np.array([244, 198, 92])

    save_pixel_art(alb, "bc_tavern_sign_albedo.png", scale=4)


def make_shutter():
    """24x48 louvered rustic wooden window shutter."""
    W, H = 24, 48
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.55, dtype=np.float32)
    alb[:, :, 3] = 255.0

    for y in range(H):
        for x in range(W):
            if x < 3 or x >= W - 3 or y < 3 or y >= H - 3 or (22 <= y <= 25):
                c = np.array([86, 54, 34]) if (x + y) % 3 else np.array([72, 44, 28])
                h = 0.82
            else:
                slat = y % 4
                if slat == 0:
                    c = np.array([42, 26, 18]); h = 0.20
                elif slat == 1:
                    c = np.array([112, 74, 46]); h = 0.72
                else:
                    c = np.array([88, 56, 36]); h = 0.55
            if x == 0 or y == 0:
                c = c * 1.18
            elif x == W - 1 or y == H - 1:
                c = c * 0.65
            alb[y, x, :3] = np.clip(c, 0, 255)
            hmap[y, x] = h

    save_pixel_art(alb, "bc_shutter_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 3.0), "bc_shutter_normal.png", scale=4, is_non_color=True)


def make_lantern_glass():
    """24x32 warm flickering oil-lantern glass panel with bright flame core + wrought iron frame."""
    W, H = 24, 32
    alb = np.zeros((H, W, 4), dtype=np.float32)
    emi = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0
    emi[:, :, 3] = 255.0

    for y in range(H):
        for x in range(W):
            if x < 2 or x >= W - 2 or y < 2 or y >= H - 2:
                alb[y, x, :3] = np.array([32, 30, 34])
                continue
            d = math.hypot((x - W * 0.5) / 9.0, (y - H * 0.52) / 11.0)
            t = max(0.0, 1.0 - d)
            if t > 0.72:
                c = np.array([255, 250, 214])
            elif t > 0.48:
                c = np.array([255, 206, 98])
            elif t > 0.24:
                c = np.array([236, 134, 44])
            else:
                c = np.array([162, 74, 26])
            alb[y, x, :3] = c
            emi[y, x, :3] = c * (0.35 + 0.65 * t)

    save_pixel_art(alb, "bc_lantern_glass_albedo.png", scale=4)
    save_pixel_art(emi, "bc_lantern_glass_emission.png", scale=4)


def make_flowerbox_texture():
    """48x24 lush pixel greenery & warm blossom planter box front."""
    W, H = 48, 24
    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0
    rng = np.random.default_rng(7)

    # Bottom wooden planter box
    for y in range(11, H):
        for x in range(W):
            c = np.array([96, 62, 38], dtype=np.float32)
            if y in (11, 17, H - 1) or x in (0, W - 1):
                c *= 0.58
            elif y == 12:
                c *= 1.15
            alb[y, x, :3] = c

    # Lush foliage & warm golden/coral/cream flowers spilling over top edge!
    greens = [
        np.array([36, 68, 38]),
        np.array([54, 96, 48]),
        np.array([78, 128, 58]),
        np.array([104, 152, 68]),
    ]
    flowers = [
        np.array([248, 214, 98]),
        np.array([238, 118, 86]),
        np.array([252, 242, 206]),
    ]
    for y in range(0, 16):
        for x in range(W):
            # Wavy overhanging foliage silhouette over top of planter
            overhang = 11 + int(2.5 * math.sin(x * 0.45) + 1.5 * math.cos(x * 0.9))
            if y <= overhang:
                gi = min(3, max(0, int((1.0 - y / 15.0) * 3.2 + (rng.random() - 0.4))))
                alb[y, x, :3] = greens[gi]

    for fx in (6, 13, 21, 29, 36, 42):
        fy = 4 + (fx % 5)
        fc = flowers[(fx // 6) % len(flowers)]
        alb[max(0, fy - 1):fy + 2, max(0, fx - 1):min(W, fx + 2), :3] = fc
        alb[fy, fx, :3] = np.array([255, 248, 224])

    save_pixel_art(alb, "bc_flowerbox_albedo.png", scale=4)


def make_calibrated_octopath_ground():
    """Calibrate hd2d_cobble and hd2d_stone_wall for Octopath II figure-ground readability:
    - Gently lower high-frequency mortar contrast so road doesn't swallow the pixel hero
    - Warm-neutral earthy stone grade + softened normal map (zero TV-static noise!)
    - Preserves crisp 128x128 pixel-art grid!
    """
    for src_prefix, dst_prefix, lum_scale, contrast, norm_damp in [
        ("hd2d_cobble", "bc_cobble_calm", 0.78, 0.72, 0.55),
        ("hd2d_stone_wall", "bc_stone_calm", 0.86, 0.80, 0.65),
    ]:
        # Albedo: compress harsh black/white micro-contrast toward warm stone midtone
        arr = load_rgba_topdown(os.path.join(PBR_SRC, f"{src_prefix}_albedo.png"))
        rgb = arr[:, :, :3]
        mid = np.mean(rgb, axis=(0, 1), keepdims=True)
        rgb = mid + (rgb - mid) * contrast
        rgb[:, :, 0] *= lum_scale * 1.04
        rgb[:, :, 1] *= lum_scale * 1.00
        rgb[:, :, 2] *= lum_scale * 0.94
        arr[:, :, :3] = np.clip(rgb, 0.0, 1.0)
        arr[:, :, 3] = 1.0
        save_rgba_topdown(arr, os.path.join(OUT_DIR, f"{dst_prefix}_albedo.png"), is_non_color=False)

        # Normal: gently dampen XY deviation toward neutral (0.5, 0.5, 1.0)
        narr = load_rgba_topdown(os.path.join(PBR_SRC, f"{src_prefix}_normal.png"))
        narr[:, :, 0] = 0.5 + (narr[:, :, 0] - 0.5) * norm_damp
        narr[:, :, 1] = 0.5 + (narr[:, :, 1] - 0.5) * norm_damp
        narr[:, :, 3] = 1.0
        save_rgba_topdown(narr, os.path.join(OUT_DIR, f"{dst_prefix}_normal.png"), is_non_color=True)

        # Roughness: keep tactile matte stone range [0.68 .. 0.94] so golden streetlamp grazes cobble tops!
        rarr = load_rgba_topdown(os.path.join(PBR_SRC, f"{src_prefix}_roughness.png"))
        rgray = 0.68 + rarr[:, :, 0] * 0.26
        rarr[:, :, 0] = rgray
        rarr[:, :, 1] = rgray
        rarr[:, :, 2] = rgray
        rarr[:, :, 3] = 1.0
        save_rgba_topdown(rarr, os.path.join(OUT_DIR, f"{dst_prefix}_roughness.png"), is_non_color=True)


if __name__ == "__main__":
    make_leaded_window()
    make_tavern_door()
    make_tavern_sign()
    make_shutter()
    make_lantern_glass()
    make_flowerbox_texture()
    make_calibrated_octopath_ground()
    print("Generated Octopath II architectural detail textures in:", OUT_DIR)
