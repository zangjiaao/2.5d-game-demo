"""Generate crisp Octopath Traveler II 40 px/m pixel-art textures for the Hero Tavern Interior!

Outputs to: assets/textures/tavern_interior/
  - ti_oak_floor_{albedo,normal,roughness}.png   (rich warm-brown aged floorboards, low-noise calm contrast!)
  - ti_wainscot_{albedo,normal,roughness}.png    (carved dark-oak lower wainscoting + warm plaster upper band)
  - ti_hearth_rug_albedo.png                     (woven deep crimson & antique-gold Abyss star medallion tapestry rug)
  - ti_bottle_shelf_{albedo,normal}.png          (pixel-art wooden tavern back-bar shelf stocked with emerald/amber/ruby bottles & tankards!)
  - ti_abyss_map_board_albedo.png                (framed parchment 7-layer Abyss expedition map + pinned bounties!)
  - ti_hearth_embers_{albedo,emission}.png       (crackling bed of orange-gold coals & glowing logs inside fireplace)
  - ti_window_day_rain_{albedo,emission}.png     (leaded tavern window seen from INSIDE: warm sunlit sky core -> tinted by weather!)

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/generate_tavern_interior_textures.py
"""

import os
import math
import bpy
import numpy as np

ROOT = "/Volumes/T3/Games/demo/2.5d-game-demo"
OUT_DIR = os.path.join(ROOT, "assets/textures/tavern_interior")
os.makedirs(OUT_DIR, exist_ok=True)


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


def save_pixel_art(arr_255: np.ndarray, name: str, scale: int = 4, is_non_color: bool = False):
    arr = np.clip(arr_255, 0.0, 255.0) / 255.0
    if scale > 1:
        arr = np.repeat(np.repeat(arr, scale, axis=0), scale, axis=1)
    save_rgba_topdown(arr, os.path.join(OUT_DIR, name), is_non_color=is_non_color)


def height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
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


def make_oak_floor():
    """128x128 seamless rich aged dark-oak tavern floorboards (calm value so characters & firelight POP!)."""
    W, H = 128, 128
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.55, dtype=np.float32)
    rmap = np.full((H, W, 4), 210.0, dtype=np.float32)
    alb[:, :, 3] = 255.0
    rmap[:, :, 3] = 255.0
    rng = np.random.default_rng(108)

    plank_h = 16  # 8 rows of warm broad oak planks per 3.2m tile (= 40cm wide planks!)
    plank_cols = [
        np.array([92, 62, 42]),
        np.array([82, 54, 36]),
        np.array([98, 67, 45]),
        np.array([76, 50, 34]),
        np.array([88, 59, 40]),
        np.array([96, 65, 44]),
        np.array([80, 53, 36]),
        np.array([90, 61, 41]),
    ]
    joints = [28, 84, 52, 108, 18, 72, 44, 96]

    for row in range(8):
        y0 = row * plank_h
        base = plank_cols[row].astype(np.float32)
        jx = joints[row]
        for ly in range(plank_h):
            y = y0 + ly
            for x in range(W):
                # Subtle color shift across plank butt-joint
                shift = 1.04 if x < jx else 0.96
                grain = math.sin(x * 0.16 + row * 1.9 + math.sin(ly * 0.55) * 1.2) * 3.8 + (rng.random() - 0.5) * 3.2
                if ly == 0 or x == jx:
                    # Deep clean plank seam
                    c = np.array([34, 22, 16], dtype=np.float32)
                    h = 0.18
                    rv = 242.0
                elif ly == 1:
                    # Subtle top bevel catching warm hearth sheen!
                    c = base * shift * 1.09 + grain
                    h = 0.68
                    rv = 178.0
                elif ly == plank_h - 1:
                    c = base * shift * 0.86 + grain
                    h = 0.45
                    rv = 212.0
                else:
                    c = base * shift + grain
                    h = 0.58 + 0.03 * math.sin(x * 0.22 + ly)
                    # Subtle worn glossy patches down center of plank (catches warm firelight!)
                    rv = 182.0 + 26.0 * (0.5 + 0.5 * math.sin(x * 0.11 + row))
                # Wood pegs flanking each butt-joint
                if (x == (jx - 3) % W or x == (jx + 3) % W) and ly in (4, 11):
                    c = np.array([42, 28, 20], dtype=np.float32)
                    h = 0.35
                alb[y, x, :3] = np.clip(c, 0, 255)
                hmap[y, x] = h
                rmap[y, x, :3] = rv

    save_pixel_art(alb, "ti_oak_floor_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 1.8), "ti_oak_floor_normal.png", scale=4, is_non_color=True)
    save_pixel_art(rmap, "ti_oak_floor_roughness.png", scale=4, is_non_color=True)


def make_wainscot_wall():
    """128x128 cozy medieval tavern interior wall:
      - Bottom half (y=58..127): rich carved walnut wainscoting panels + baseboard
      - Upper half (y=0..57): warm aged tavern plaster with dark timber chair-rail & header
    """
    W, H = 128, 128
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.5, dtype=np.float32)
    rmap = np.full((H, W, 4), 220.0, dtype=np.float32)
    alb[:, :, 3] = 255.0
    rmap[:, :, 3] = 255.0
    rng = np.random.default_rng(77)

    for y in range(H):
        for x in range(W):
            if y < 6:
                # Top crown timber beam
                c = np.array([60, 38, 26], dtype=np.float32) * (1.12 if y == 1 else (0.72 if y == 5 else 1.0))
                h = 0.85; rv = 215.0
            elif y < 56:
                # Warm aged cream-ochre interior plaster (subtle mottled trowel texture!)
                mottle = math.sin(x * 0.15) * math.cos(y * 0.18) * 6.0 + (rng.random() - 0.5) * 4.5
                # Slight darkening right under ceiling beam & right above chair rail
                ao = 0.86 if y < 11 else (0.90 if y > 51 else 1.0)
                c = (np.array([186, 162, 130], dtype=np.float32) + mottle) * ao
                h = 0.45 + 0.03 * math.sin(x * 0.3 + y * 0.25)
                rv = 236.0
            elif y < 63:
                # Molded dark-oak chair rail ledge
                c = np.array([82, 54, 34], dtype=np.float32)
                if y == 57:
                    c *= 1.22; h = 0.95
                elif y == 62:
                    c *= 0.58; h = 0.30
                else:
                    h = 0.84
                rv = 188.0
            elif y >= 118:
                # Heavy dark floor skirting baseboard
                c = np.array([50, 32, 22], dtype=np.float32) * (1.15 if y == 119 else 0.90)
                h = 0.88; rv = 210.0
            else:
                # Recessed carved wainscoting panels (4 vertical panels per 128px width = 32px each!)
                px = x % 32
                py = y - 63  # 0..54
                grain = math.sin(y * 0.25 + (x // 32) * 1.7) * 3.5 + (rng.random() - 0.5) * 3.0
                if px < 4 or px >= 28 or py < 4 or py >= 51:
                    # Raised stiles & rails
                    c = np.array([76, 49, 31], dtype=np.float32) + grain
                    if px == 4 or py == 4:
                        c *= 0.72
                    h = 0.76; rv = 198.0
                elif px == 5 or py == 5:
                    # Inner shadow bevel
                    c = np.array([42, 26, 18], dtype=np.float32)
                    h = 0.32; rv = 228.0
                elif px == 26 or py == 49:
                    # Inner highlight bevel
                    c = np.array([106, 70, 44], dtype=np.float32)
                    h = 0.62; rv = 185.0
                else:
                    # Recessed panel face
                    c = np.array([66, 42, 27], dtype=np.float32) + grain
                    h = 0.48; rv = 208.0
            alb[y, x, :3] = np.clip(c, 0, 255)
            hmap[y, x] = h
            rmap[y, x, :3] = rv

    save_pixel_art(alb, "ti_wainscot_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 2.2), "ti_wainscot_normal.png", scale=4, is_non_color=True)
    save_pixel_art(rmap, "ti_wainscot_roughness.png", scale=4, is_non_color=True)


def make_hearth_rug():
    """96x64 woven crimson & antique-gold Octopath tapestry hearth rug with compass medallion & fringes."""
    W, H = 96, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0

    crimson = np.array([128, 36, 34], dtype=np.float32)
    crimson_d = np.array([86, 22, 24], dtype=np.float32)
    navy_trim = np.array([38, 42, 64], dtype=np.float32)
    gold = np.array([204, 158, 72], dtype=np.float32)
    gold_d = np.array([148, 108, 48], dtype=np.float32)
    cream = np.array([224, 202, 162], dtype=np.float32)

    for y in range(H):
        for x in range(W):
            weave = 1.04 if ((x + y) % 2 == 0) else 0.94
            if x < 3 or x >= W - 3:
                # Woven side fringe tassels
                c = cream * (1.0 if y % 2 == 0 else 0.68)
            elif x < 6 or x >= W - 6 or y < 4 or y >= H - 4:
                c = navy_trim
            elif x < 9 or x >= W - 9 or y < 7 or y >= H - 7:
                c = gold if ((x + y) % 4 != 0) else gold_d
            elif x < 12 or x >= W - 12 or y < 10 or y >= H - 10:
                c = crimson_d
            else:
                c = crimson
                # Repeating subtle diamond motif along inner border
                if x in (14, W - 15) or y in (12, H - 13):
                    if (x + y) % 4 == 0:
                        c = gold_d
                # Central Abyss compass star medallion!
                dx = (x - W * 0.5) / 17.0
                dy = (y - H * 0.5) / 13.0
                md = abs(dx) + abs(dy)
                if md < 1.05:
                    if 0.86 <= md <= 1.05:
                        c = gold
                    elif md < 0.78:
                        c = navy_trim if md > 0.42 else crimson_d
                        if abs(dx) < 0.14 or abs(dy) < 0.16:
                            c = gold if md < 0.65 else cream
            alb[y, x, :3] = np.clip(c * weave, 0, 255)

    save_pixel_art(alb, "ti_hearth_rug_albedo.png", scale=4)


def make_bottle_shelf():
    """96x64 pixel-art tavern back-bar wooden rack filled with emerald/amber/ruby bottles, mugs & spice jars."""
    W, H = 96, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.35, dtype=np.float32)
    alb[:, :, 3] = 255.0

    # Deep warm wood cabinet backing
    for y in range(H):
        for x in range(W):
            plank = 0.88 if (x % 12 == 0) else 1.0
            alb[y, x, :3] = np.array([42, 26, 18], dtype=np.float32) * plank

    # 3 wooden horizontal shelves + outer cabinet frame
    shelf_ys = [0, 20, 41, 60]
    for sy in shelf_ys:
        for dy in range(4):
            if sy + dy < H:
                shade = 1.18 if dy == 0 else (0.68 if dy == 3 else 1.0)
                alb[sy + dy, :, :3] = np.array([92, 60, 38], dtype=np.float32) * shade
                hmap[sy + dy, :] = 0.88
    for sx in (0, 1, 2, W - 3, W - 2, W - 1, W // 2 - 1, W // 2):
        alb[:, sx, :3] = np.array([68, 44, 28], dtype=np.float32)
        hmap[:, sx] = 0.85

    # Paint colorful glass bottles & gleaming pewter/gold tankards on each shelf!
    bottle_pal = [
        (np.array([58, 124, 68]), np.array([128, 202, 126])),   # emerald wine
        (np.array([164, 92, 34]), np.array([238, 174, 82])),   # honey amber mead
        (np.array([138, 38, 46]), np.array([218, 92, 96])),    # ruby berry wine
        (np.array([68, 108, 146]), np.array([146, 198, 232])), # abyssal blue tonic
        (np.array([154, 134, 98]), np.array([224, 204, 158])), # ceramic jug
    ]

    def draw_bottle(bx, base_y, bw, bh, col_main, col_hi):
        # Bottle body
        top_body = base_y - bh
        for y in range(max(1, top_body), base_y):
            for x in range(bx, min(W - 3, bx + bw)):
                c = col_main.copy()
                if x == bx + 1:
                    c = col_hi
                elif x == bx + bw - 1:
                    c = col_main * 0.58
                # Parchment label band
                if top_body + 3 <= y <= top_body + 6 and bx < x < bx + bw - 1:
                    c = np.array([218, 198, 156], dtype=np.float32)
                alb[y, x, :3] = c
                hmap[y, x] = 0.72
        # Bottle neck + cork
        nx0 = bx + bw // 2 - 1
        for y in range(max(1, top_body - 4), top_body):
            for x in range(nx0, nx0 + 2):
                if 0 <= x < W:
                    alb[y, x, :3] = col_hi if x == nx0 else col_main * 0.75
                    hmap[y, x] = 0.70
        if top_body - 5 >= 0 and nx0 + 1 < W:
            alb[top_body - 5, nx0:nx0 + 2, :3] = np.array([178, 138, 86])

    rng = np.random.default_rng(2026)
    for row_idx, base_y in enumerate((20, 41, 60)):
        x = 5
        while x < W - 9:
            if abs(x - W // 2) < 5:
                x += 6
                continue
            bw = int(rng.integers(5, 8))
            bh = int(rng.integers(8, 13))
            c_m, c_h = bottle_pal[(x + row_idx * 3) % len(bottle_pal)]
            draw_bottle(x, base_y, bw, bh, c_m, c_h)
            x += bw + int(rng.integers(2, 4))

    save_pixel_art(alb, "ti_bottle_shelf_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 2.5), "ti_bottle_shelf_normal.png", scale=4, is_non_color=True)


def make_abyss_map_board():
    """64x48 framed dark-wood expedition bulletin & 7-Layer Abyss parchment chart."""
    W, H = 64, 48
    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0

    # Wooden frame + dark corkboard backing
    for y in range(H):
        for x in range(W):
            if x < 3 or x >= W - 3 or y < 3 or y >= H - 3:
                c = np.array([76, 48, 30]) if (x > 0 and y > 0 and x < W - 1 and y < H - 1) else np.array([42, 26, 18])
            else:
                c = np.array([94, 68, 46]) if ((x + y) % 3) else np.array([82, 58, 38])
            alb[y, x, :3] = c

    # Left large parchment Abyss cross-section map (x=6..36, y=6..41)
    for y in range(6, 42):
        for x in range(6, 37):
            c = np.array([228, 206, 162], dtype=np.float32)
            if x in (6, 36) or y in (6, 41):
                c *= 0.78
            # Funnel-shaped Abyss pit layers sketched in sepia & turquoise ink!
            cx = 21.0
            half_w = max(2.5, 11.0 - (y - 9) * 0.24)
            if 9 <= y <= 38 and abs(x - cx) < half_w:
                if y < 16:
                    c = np.array([154, 186, 134])  # Layer 1 green valley
                elif y < 23:
                    c = np.array([138, 128, 174])  # Layer 2 inverted forest
                elif y < 30:
                    c = np.array([124, 152, 168])  # Layer 3/4 goblets
                else:
                    c = np.array([204, 166, 94])   # Deep golden capital
            alb[y, x, :3] = c
    # Red wax pin at top
    alb[7:9, 20:22, :3] = np.array([196, 54, 46])

    # Right pinned bounty parchment notes
    for (nx, ny, nw, nh) in [(41, 7, 17, 15), (42, 25, 16, 14)]:
        alb[ny:ny + nh, nx:nx + nw, :3] = np.array([232, 214, 176])
        for ly in range(ny + 4, ny + nh - 2, 3):
            alb[ly, nx + 2:nx + nw - 3, :3] = np.array([112, 86, 62])
        alb[ny + 1:ny + 3, nx + nw // 2 - 1:nx + nw // 2 + 1, :3] = np.array([196, 54, 46])

    save_pixel_art(alb, "ti_abyss_map_board_albedo.png", scale=4)


def make_hearth_embers():
    """48x32 glowing bed of fireplace coals, charred logs & warm orange-gold hearth embers."""
    W, H = 48, 32
    alb = np.zeros((H, W, 4), dtype=np.float32)
    emi = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0
    emi[:, :, 3] = 255.0

    for y in range(H):
        for x in range(W):
            nx = (x - W * 0.5) / (W * 0.44)
            ny = (y - H * 0.68) / (H * 0.48)
            d = math.hypot(nx, ny)
            flick = math.sin(x * 0.45) * math.cos(y * 0.55) * 0.14
            heat = max(0.0, min(1.0, 1.08 - d * 0.92 + flick))
            if heat > 0.76:
                c = np.array([255, 234, 142], dtype=np.float32)
            elif heat > 0.52:
                c = np.array([252, 152, 46], dtype=np.float32)
            elif heat > 0.28:
                c = np.array([196, 68, 22], dtype=np.float32)
            elif heat > 0.12:
                c = np.array([76, 30, 20], dtype=np.float32)
            else:
                c = np.array([24, 18, 20], dtype=np.float32)
            alb[y, x, :3] = c
            emi[y, x, :3] = c * (heat ** 1.2)

    save_pixel_art(alb, "ti_hearth_embers_albedo.png", scale=4)
    save_pixel_art(emi, "ti_hearth_embers_emission.png", scale=4)


def make_indoor_window_glass():
    """48x64 leaded tavern window viewed from INSIDE (bright sky-lit glass that shifts warm/cool with weather!)."""
    W, H = 48, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    emi = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0
    emi[:, :, 3] = 255.0

    for y in range(H):
        for x in range(W):
            # Neutral luminous pearl-cream glass so weather tint shifts cleanly between sunset gold & rainy blue!
            t_y = 1.0 - (y / float(H))
            base = np.array([216 + 34 * t_y, 214 + 34 * t_y, 220 + 30 * t_y], dtype=np.float32)
            if ((x + y) % 10 == 0) or ((x - y) % 10 == 0):
                base *= 0.28
                e_fac = 0.08
            else:
                e_fac = 0.65 + 0.35 * t_y
            # Thick dark oak mullions & outer frame
            if x < 5 or x >= W - 5 or y < 5 or y >= H - 5 or (W // 2 - 2 <= x <= W // 2 + 1) or (21 <= y <= 24) or (41 <= y <= 44):
                base = np.array([56, 36, 24], dtype=np.float32)
                e_fac = 0.0
            alb[y, x, :3] = np.clip(base, 0, 255)
            emi[y, x, :3] = np.clip(base * e_fac, 0, 255)

    save_pixel_art(alb, "ti_window_glass_albedo.png", scale=4)
    save_pixel_art(emi, "ti_window_glass_emission.png", scale=4)


def make_guest_quilt(filename: str, primary, secondary, trim):
    """48x64 cozy Octopath II woven quilt bedspread with cream linen fold-over & stitched diamonds."""
    W, H = 48, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0

    for y in range(H):
        for x in range(W):
            if y < 14:
                # Top folded cream linen sheet + stitched piping
                c = np.array([232, 222, 200], dtype=np.float32)
                if y == 13:
                    c *= 0.72
                elif y == 11:
                    c = np.array(trim, dtype=np.float32)
                else:
                    c += (((x * 3 + y * 5) % 5) - 2) * 2.5
            else:
                # Quilted wool blanket with diamond stitches & woven border
                d_edge = min(x, W - 1 - x, H - 1 - y)
                if d_edge < 3:
                    c = np.array(secondary, dtype=np.float32)
                elif d_edge == 4:
                    c = np.array(trim, dtype=np.float32)
                else:
                    c = np.array(primary, dtype=np.float32)
                    if ((x + y) % 10 == 0) or ((x - y) % 10 == 0):
                        c = c * 0.80 + np.array(trim, dtype=np.float32) * 0.22
                    elif ((x + y) % 10 == 5) and ((x - y) % 10 == 5):
                        c = np.array(trim, dtype=np.float32)
                    c += (((x * 7 + y * 11) % 5) - 2) * 2.0
            alb[y, x, :3] = np.clip(c, 0, 255)
    save_pixel_art(alb, filename, scale=4)


def make_bookshelf():
    """64x64 wooden guest-room bookcase filled with colorful leather-bound Abyss expedition tomes."""
    W, H = 64, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.35, dtype=np.float32)
    alb[:, :, 3] = 255.0

    wood_dark = np.array([62, 38, 26], dtype=np.float32)
    wood_mid = np.array([96, 62, 38], dtype=np.float32)
    back_wall = np.array([34, 22, 18], dtype=np.float32)
    alb[:, :, :3] = back_wall

    for x in range(W):
        if x < 4 or x >= W - 4 or (W // 2 - 2 <= x <= W // 2 + 1):
            alb[:, x, :3] = wood_mid if (x % 3) else wood_dark
            hmap[:, x] = 0.88
    for sy in (0, 1, 2, 20, 21, 22, 41, 42, 43, 61, 62, 63):
        alb[sy, :, :3] = wood_mid if sy in (1, 21, 42, 62) else wood_dark
        hmap[sy, :] = 0.90

    book_cols = [
        np.array([154, 46, 42], dtype=np.float32),
        np.array([54, 88, 134], dtype=np.float32),
        np.array([64, 112, 62], dtype=np.float32),
        np.array([168, 122, 48], dtype=np.float32),
        np.array([116, 66, 98], dtype=np.float32),
        np.array([132, 86, 52], dtype=np.float32),
    ]
    rng = np.random.default_rng(771)
    for row_idx, base_y in enumerate((20, 41, 61)):
        x = 5
        while x < W - 7:
            if abs(x - W // 2) < 3:
                x += 4
                continue
            bw = int(rng.integers(3, 6))
            bh = int(rng.integers(10, 15))
            col = book_cols[(x + row_idx * 2) % len(book_cols)]
            for y in range(base_y - bh, base_y):
                for bx in range(x, min(W - 4, x + bw)):
                    c = col.copy()
                    if bx == x:
                        c *= 1.15
                    elif bx == x + bw - 1:
                        c *= 0.68
                    if y in (base_y - bh + 3, base_y - 3):
                        c = np.array([218, 186, 108], dtype=np.float32)
                    alb[y, bx, :3] = np.clip(c, 0, 255)
                    hmap[y, bx] = 0.74
            x += bw + (1 if rng.random() > 0.72 else 0)

    save_pixel_art(alb, "ti_bookshelf_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 2.4), "ti_bookshelf_normal.png", scale=4, is_non_color=True)


def make_treasure_chest():
    """48x32 oak-plank adventurer chest banded with dark iron straps & brass lockplate."""
    W, H = 48, 32
    alb = np.zeros((H, W, 4), dtype=np.float32)
    hmap = np.full((H, W), 0.55, dtype=np.float32)
    alb[:, :, 3] = 255.0

    for y in range(H):
        for x in range(W):
            plank = ((y // 5) % 2) * 8
            c = np.array([124 + plank, 78 + plank * 0.7, 46 + plank * 0.4], dtype=np.float32)
            if y % 5 == 0:
                c *= 0.58
                hmap[y, x] = 0.25
            # Iron side straps & top/bottom bands
            if x < 4 or x >= W - 4 or (10 <= x <= 13) or (W - 14 <= x <= W - 11) or y < 3 or y >= H - 3 or (12 <= y <= 14):
                c = np.array([54, 52, 60], dtype=np.float32)
                hmap[y, x] = 0.82
            # Brass center lockplate
            if (W // 2 - 4 <= x <= W // 2 + 3) and (10 <= y <= 18):
                c = np.array([214, 172, 74], dtype=np.float32)
                hmap[y, x] = 0.92
                if (W // 2 - 1 <= x <= W // 2) and (13 <= y <= 16):
                    c = np.array([28, 22, 20], dtype=np.float32)
                    hmap[y, x] = 0.20
            alb[y, x, :3] = np.clip(c, 0, 255)

    save_pixel_art(alb, "ti_chest_albedo.png", scale=4)
    save_pixel_art(height_to_normal(hmap, 2.5), "ti_chest_normal.png", scale=4, is_non_color=True)


def make_corridor_runner():
    """256x64 (exact 4:1 aspect ratio) woven crimson & gold hallway runner rug with 3 square pixel medallions!"""
    W, H = 256, 64
    alb = np.zeros((H, W, 4), dtype=np.float32)
    alb[:, :, 3] = 255.0

    crimson = np.array([142, 34, 34], dtype=np.float32)
    crimson_dk = np.array([98, 22, 26], dtype=np.float32)
    gold = np.array([214, 174, 84], dtype=np.float32)
    cream = np.array([224, 210, 178], dtype=np.float32)
    navy = np.array([38, 44, 72], dtype=np.float32)

    centers_x = (52, 128, 204)
    cy = H * 0.5
    for y in range(H):
        for x in range(W):
            if x < 6 or x >= W - 6:
                c = cream if (y % 2 == 0) else np.array([54, 38, 28], dtype=np.float32)
            else:
                dx = min(x - 6, W - 7 - x)
                dy = min(y, H - 1 - y)
                d = min(dx, dy)
                if d < 3:
                    c = navy
                elif d < 6:
                    c = gold if ((x + y) % 3 != 0) else crimson_dk
                elif d < 9:
                    c = crimson_dk
                else:
                    c = crimson.copy()
                    # Check nearest of the 3 evenly spaced square-pixel diamond medallions
                    best_md = 999.0
                    for mx in centers_x:
                        md = abs(x - mx) + abs(y - cy) * 1.15
                        if md < best_md:
                            best_md = md
                    if best_md < 10.5:
                        c = gold
                    elif best_md < 14.5:
                        c = navy
                    elif best_md < 18.0:
                        c = cream
                    elif best_md < 20.5:
                        c = crimson_dk
                    # Subtle woven diamond lattice between medallions
                    elif ((x + y) % 12 == 0 or (x - y) % 12 == 0) and 11 <= y <= H - 12:
                        c = crimson * 0.86 + gold * 0.14
                    c += (((x * 5 + y * 9) % 5) - 2) * 2.5
            alb[y, x, :3] = np.clip(c, 0, 255)

    save_pixel_art(alb, "ti_corridor_runner_albedo.png", scale=4)


if __name__ == "__main__":
    make_oak_floor()
    make_wainscot_wall()
    make_hearth_rug()
    make_corridor_runner()
    make_bottle_shelf()
    make_abyss_map_board()
    make_hearth_embers()
    make_indoor_window_glass()
    make_guest_quilt("ti_quilt_crimson_albedo.png", [156, 44, 42], [96, 26, 28], [218, 178, 92])
    make_guest_quilt("ti_quilt_indigo_albedo.png",  [52, 74, 122], [32, 46, 82], [214, 174, 96])
    make_bookshelf()
    make_treasure_chest()
    print("Generated Octopath II Dual-Floor Tavern Interior textures in:", OUT_DIR)
