#!/usr/bin/env python3
"""Generate Chapter 1 expansion assets: Town & Abyss Layer 1 textures, puzzle props, monsters, Eira sleeping, and Beam VFX."""

from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "assets" / "textures"
SPR_MONSTERS = ROOT / "assets" / "sprites" / "monsters"
SPR_PROPS = ROOT / "assets" / "sprites" / "props"
SPR_VFX = ROOT / "assets" / "sprites" / "vfx"

for d in (TEX_DIR, SPR_MONSTERS, SPR_PROPS, SPR_VFX):
    d.mkdir(parents=True, exist_ok=True)


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def put(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    w, h = img.size
    if 0 <= x < w and 0 <= y < h:
        img.putpixel((x, y), col)


def put_wrap(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    w, h = img.size
    img.putpixel((x % w, y % h), col)


def add_outline(img: Image.Image, outline_col: tuple[int, int, int, int]) -> Image.Image:
    w, h = img.size
    px = img.load()
    out = img.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 200:
                        opx[x, y] = outline_col
                        break
    return out


# ---------------------------------------------------------------------------
# 1. Town & Abyss Layer 1 Seamless 3D Textures (64x64)
# ---------------------------------------------------------------------------

def gen_cobble_town() -> None:
    rng = random.Random(1001)
    img = Image.new("RGBA", (64, 64), hex_rgba("#38312e"))
    c_dark = hex_rgba("#524844")
    c_mid = hex_rgba("#6e625b")
    c_hi = hex_rgba("#8a7b72")
    c_rim = hex_rgba("#a39387")

    for row in range(8):
        y0 = row * 8
        off = (row % 2) * 6
        for col_i in range(6):
            x0 = (col_i * 11 + off) % 64
            w = 9
            h = 6
            shift = rng.choice([-1, 0, 0, 1])
            for dy in range(h):
                for dx in range(w):
                    if (dx == 0 or dx == w - 1) and (dy == 0 or dy == h - 1):
                        continue
                    if dy == 0:
                        col = c_rim if shift >= 0 else c_hi
                    elif dy == h - 1:
                        col = c_dark
                    else:
                        col = c_hi if shift > 0 else (c_dark if shift < 0 else c_mid)
                    put_wrap(img, x0 + dx, y0 + 1 + dy, col)
    img.save(TEX_DIR / "cobble_town.png")


def gen_house_wall() -> None:
    rng = random.Random(1002)
    img = Image.new("RGBA", (64, 64), hex_rgba("#d4c3a3"))
    p_d = hex_rgba("#b5a07d")
    p_m = hex_rgba("#ccb895")
    p_h = hex_rgba("#e0cfa9")
    beam_d = hex_rgba("#422819")
    beam_m = hex_rgba("#613d26")
    beam_h = hex_rgba("#7a4f32")
    win_glow = hex_rgba("#ffd97a")
    win_hi = hex_rgba("#fff3b8")

    # Warm plaster
    for y in range(64):
        for x in range(64):
            r = rng.random()
            put(img, x, y, p_d if r < 0.18 else (p_h if r > 0.82 else p_m))

    # Timber framing (top, mid, bottom, sides)
    d = ImageDraw.Draw(img)
    for y in (0, 28, 58):
        d.rectangle([0, y, 63, y + 5], fill=beam_d)
        d.rectangle([0, y + 1, 63, y + 3], fill=beam_m)
        d.rectangle([0, y + 1, 63, y + 1], fill=beam_h)
    for x in (0, 58):
        d.rectangle([x, 0, x + 5, 63], fill=beam_d)
        d.rectangle([x + 1, 0, x + 3, 63], fill=beam_m)

    # Cozy warm lit window
    d.rectangle([20, 10, 43, 24], fill=beam_d)
    d.rectangle([22, 12, 41, 22], fill=win_glow)
    d.rectangle([23, 13, 31, 18], fill=win_hi)
    d.rectangle([31, 12, 32, 22], fill=beam_d)
    d.rectangle([22, 17, 41, 18], fill=beam_d)

    img.save(TEX_DIR / "house_wall.png")


def gen_roof_tile() -> None:
    rng = random.Random(1003)
    img = Image.new("RGBA", (64, 64), hex_rgba("#38201e"))
    r_d = hex_rgba("#5c2e28")
    r_m = hex_rgba("#7d3d33")
    r_h = hex_rgba("#9c4f41")
    r_rim = hex_rgba("#b56250")

    for row in range(8):
        y0 = row * 8
        off = (row % 2) * 4
        for col_i in range(8):
            x0 = (col_i * 8 + off) % 64
            for dy in range(7):
                for dx in range(7):
                    if dy == 0:
                        col = r_rim if rng.random() < 0.7 else r_h
                    elif dy == 6:
                        col = r_d
                    else:
                        col = r_h if dy < 3 else r_m
                    put_wrap(img, x0 + dx, y0 + dy, col)
    img.save(TEX_DIR / "roof_tile.png")


def gen_abyss_floor() -> None:
    rng = random.Random(2001)
    img = Image.new("RGBA", (64, 64), hex_rgba("#122126"))
    s_d = hex_rgba("#1b3036")
    s_m = hex_rgba("#24424a")
    s_h = hex_rgba("#315961")
    moss_d = hex_rgba("#1a5c4c")
    moss_l = hex_rgba("#32a885")
    glow = hex_rgba("#73f5cf")

    for y in range(64):
        for x in range(64):
            r = rng.random()
            put(img, x, y, s_d if r < 0.35 else (s_m if r < 0.8 else s_h))

    # Flagstone grid with glowing emerald moss veins
    for y in (0, 16, 32, 48):
        for x in range(64):
            put(img, x, y, hex_rgba("#0d181c"))
            if rng.random() < 0.35:
                put(img, x, (y + 1) % 64, moss_d)
                if rng.random() < 0.35:
                    put(img, x, y, moss_l)
    for row in range(4):
        off = (row % 2) * 16
        for x in (off, (off + 32) % 64):
            for dy in range(16):
                put(img, x, row * 16 + dy, hex_rgba("#0d181c"))

    # Tiny glowing moss spores
    for _ in range(14):
        gx, gy = rng.randrange(64), rng.randrange(64)
        put(img, gx, gy, glow)
        put_wrap(img, gx + 1, gy, moss_l)

    img.save(TEX_DIR / "abyss_floor.png")


def gen_abyss_wall() -> None:
    rng = random.Random(2002)
    img = Image.new("RGBA", (64, 64), hex_rgba("#0e191f"))
    r_d = hex_rgba("#172a33")
    r_m = hex_rgba("#213d47")
    r_h = hex_rgba("#2f5561")
    crys_d = hex_rgba("#1d8078")
    crys_l = hex_rgba("#52e3cc")
    crys_w = hex_rgba("#b8fff2")

    for row in range(4):
        y0 = row * 16
        off = (row % 2) * 16
        for b in range(2):
            x0 = (b * 32 + off) % 64
            for dy in range(1, 15):
                for dx in range(1, 31):
                    col = r_h if dy <= 2 else (r_d if dy >= 13 else r_m)
                    if rng.random() < 0.14:
                        col = r_d
                    put_wrap(img, x0 + dx, y0 + dy, col)

    # Embedded glowing crystal veins
    for cx, cy in [(14, 10), (46, 26), (22, 44), (52, 56)]:
        for dx, dy in [(-2, 0), (-1, 0), (0, 0), (1, 0), (0, -1), (0, 1)]:
            put_wrap(img, cx + dx, cy + dy, crys_d)
        put_wrap(img, cx, cy, crys_w)
        put_wrap(img, cx - 1, cy, crys_l)
        put_wrap(img, cx, cy - 1, crys_l)

    img.save(TEX_DIR / "abyss_wall.png")


def gen_push_block_tex() -> None:
    img = Image.new("RGBA", (64, 64), hex_rgba("#1b2530"))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, 61, 61], fill=hex_rgba("#384759"))
    d.rectangle([4, 4, 59, 59], fill=hex_rgba("#4e6278"))
    d.rectangle([6, 6, 57, 57], fill=hex_rgba("#384759"))
    d.rectangle([8, 8, 55, 55], fill=hex_rgba("#2a3747"))
    # Glowing cyan-gold ancient Abyssal rune diamond in center
    rune_outer = hex_rgba("#32a898")
    rune_inner = hex_rgba("#8cfce8")
    rune_core = hex_rgba("#ffffff")
    d.polygon([(32, 14), (50, 32), (32, 50), (14, 32)], outline=rune_outer, width=3)
    d.polygon([(32, 20), (44, 32), (32, 44), (20, 32)], outline=rune_inner, width=2)
    d.rectangle([29, 29, 35, 35], fill=rune_core)
    # Corner rivets
    for rx, ry in [(10, 10), (50, 10), (10, 50), (50, 50)]:
        d.rectangle([rx, ry, rx + 3, ry + 3], fill=hex_rgba("#cfa95d"))
    img.save(TEX_DIR / "push_block.png")


# ---------------------------------------------------------------------------
# 2. Monsters: Abyss Crystal Slime & Forest Crisis Beast
# ---------------------------------------------------------------------------

def gen_crystal_slime() -> None:
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    outline = hex_rgba("#0c2624")
    c_sh = hex_rgba("#14594c")
    c_mid = hex_rgba("#239c80")
    c_hi = hex_rgba("#5ce8c0")
    c_core = hex_rgba("#c9fff0")
    c_eye = hex_rgba("#0d1e24")
    c_gold = hex_rgba("#ffe478")

    frames = [(16, 13, 0), (18, 11, 0), (14, 16, 4), (15, 14, 2)]
    foot_y = 58
    for idx, (rx, ry, lift) in enumerate(frames):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        cx, cy = 32, foot_y - ry - lift
        d = ImageDraw.Draw(cell)
        # Crystalline back spikes
        d.polygon([(cx - 10, cy - 6), (cx - 16, cy - 19), (cx - 3, cy - 11)], fill=c_hi)
        d.polygon([(cx + 9, cy - 6), (cx + 15, cy - 18), (cx + 2, cy - 11)], fill=c_mid)
        d.polygon([(cx - 3, cy - 10), (cx, cy - 23), (cx + 4, cy - 10)], fill=c_core)

        for y in range(64):
            for x in range(64):
                dx = (x - cx) / float(rx)
                dy_raw = y - cy
                eff_ry = ry * (0.82 if dy_raw > 0 else 1.08)
                dy = dy_raw / float(eff_ry)
                d2 = dx * dx + dy * dy
                if d2 <= 1.0:
                    col = c_sh if (dy > 0.35 or d2 > 0.78) else (c_hi if (dy < -0.15 and dx < 0.25) else c_mid)
                    if ((x - cx) / (rx * 0.45)) ** 2 + ((y - cy) / (ry * 0.42)) ** 2 < 0.75:
                        col = c_core
                    put(cell, x, y, col)

        # Glowing golden eyes
        for ex in (cx - 5, cx + 4):
            d.rectangle([ex, cy, ex + 2, cy + 3], fill=c_eye)
            put(cell, ex + 1, cy + 1, c_gold)

        cell = add_outline(cell, outline)
        sheet.paste(cell, (idx * 64, 0))
    sheet.save(SPR_MONSTERS / "crystal_slime_sheet.png")


def gen_abyss_beast() -> None:
    """Menacing Abyssal Rampager Beast (4 frames of 96x96 = 384x96) for the forest rescue crisis."""
    sheet = Image.new("RGBA", (384, 96), (0, 0, 0, 0))
    outline = hex_rgba("#120c14")
    fur_d = hex_rgba("#241b2e")
    fur_m = hex_rgba("#392a47")
    fur_h = hex_rgba("#543f69")
    bone = hex_rgba("#dfd2ba")
    bone_d = hex_rgba("#a8987e")
    red = hex_rgba("#ff3b4a")
    red_w = hex_rgba("#ffd6d9")

    for idx in range(4):
        cell = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        bob = [0, -2, -3, -1][idx]
        # Hunched shadowy beast body (facing right in battle/forest)
        d.ellipse([18, 38 + bob, 68, 76 + bob], fill=fur_d)
        d.ellipse([22, 40 + bob, 64, 68 + bob], fill=fur_m)
        d.ellipse([26, 42 + bob, 56, 56 + bob], fill=fur_h)
        # Back bone spines
        for sx, sy in [(28, 39), (38, 35), (48, 36), (56, 40)]:
            d.polygon([(sx - 3, sy + bob + 4), (sx - 1, sy + bob - 9), (sx + 4, sy + bob + 3)], fill=bone)
        # Heavy clawed legs (foot_y = 86)
        d.rectangle([24, 68 + bob, 36, 86], fill=fur_d)
        d.rectangle([50, 68 + bob, 64, 86], fill=fur_m)
        for cx in (26, 31, 52, 58, 63):
            d.rectangle([cx, 83, cx + 2, 86], fill=bone)
        # Skull-masked feral head
        hx, hy = 58, 34 + bob
        d.ellipse([hx, hy, hx + 26, hy + 24], fill=bone_d)
        d.ellipse([hx + 2, hy + 1, hx + 24, hy + 20], fill=bone)
        # Horns
        d.polygon([(hx + 4, hy + 3), (hx - 5, hy - 11), (hx + 10, hy + 1)], fill=bone)
        d.polygon([(hx + 14, hy + 2), (hx + 10, hy - 12), (hx + 19, hy + 2)], fill=bone_d)
        # Glowing crimson predator eyes
        d.rectangle([hx + 13, hy + 8, hx + 18, hy + 12], fill=outline)
        d.rectangle([hx + 14, hy + 9, hx + 17, hy + 11], fill=red)
        put(cell, hx + 15, hy + 9, red_w)
        # Snarling jaw
        d.rectangle([hx + 10, hy + 18, hx + 24, hy + 23], fill=outline)
        for fx in (12, 16, 20):
            put(cell, hx + fx, hy + 19, bone)
            put(cell, hx + fx, hy + 20, bone)

        cell = add_outline(cell, outline)
        sheet.paste(cell, (idx * 96, 0))
    sheet.save(SPR_MONSTERS / "abyss_beast_sheet.png")


# ---------------------------------------------------------------------------
# 3. Puzzle Props, Town Lantern, Sleeping Eira & Beam VFX
# ---------------------------------------------------------------------------

def gen_rune_brazier_sheet() -> None:
    """2 frames of 64x64: frame 0 unlit rune brazier, frame 1 lit cyan-gold starlight flame."""
    sheet = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    outline = hex_rgba("#161a24")
    s_d = hex_rgba("#2f3747")
    s_m = hex_rgba("#4c5870")
    s_h = hex_rgba("#7685a3")
    gold = hex_rgba("#d9b462")

    for lit in (0, 1):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        d.rectangle([22, 52, 42, 58], fill=s_d)
        d.rectangle([24, 52, 40, 55], fill=s_m)
        d.rectangle([27, 39, 37, 52], fill=s_m)
        d.rectangle([28, 39, 32, 52], fill=s_h)
        d.polygon([(19, 30), (45, 30), (41, 40), (23, 40)], fill=s_d)
        d.polygon([(21, 30), (43, 30), (40, 37), (24, 37)], fill=s_m)
        d.rectangle([19, 29, 45, 31], fill=gold)
        # Rune mark on pedestal
        d.rectangle([30, 43, 34, 48], fill=hex_rgba("#70f2ff") if lit else hex_rgba("#232a38"))

        if lit:
            for y in range(11, 30):
                t = (y - 11) / 19.0
                hw = int(math.sin(t * math.pi * 0.85) * 10) + 1
                for x in range(32 - hw, 32 + hw + 1):
                    dist = abs(x - 32) / max(1.0, float(hw))
                    if t > 0.6 and dist < 0.4:
                        col = hex_rgba("#ffffff")
                    elif t > 0.3 and dist < 0.68:
                        col = hex_rgba("#8cf7ff")
                    else:
                        col = hex_rgba("#38a8e8")
                    put(cell, x, y, col)

        cell = add_outline(cell, outline)
        sheet.paste(cell, (lit * 64, 0))
    sheet.save(SPR_PROPS / "rune_brazier_sheet.png")


def gen_crystal_switch_sheet() -> None:
    """2 frames of 64x64: dim vs glowing emerald-cyan resonance crystal pillar."""
    sheet = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    outline = hex_rgba("#0d1c22")
    base_d = hex_rgba("#2a3542")
    base_h = hex_rgba("#4c5d70")

    for lit in (0, 1):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        d.rectangle([20, 50, 44, 58], fill=base_d)
        d.rectangle([22, 48, 42, 53], fill=base_h)
        c1 = hex_rgba("#28706b") if not lit else hex_rgba("#24b89f")
        c2 = hex_rgba("#3e948c") if not lit else hex_rgba("#70ffe4")
        c3 = hex_rgba("#62b8ae") if not lit else hex_rgba("#e8fffb")
        d.polygon([(32, 10), (42, 26), (39, 49), (25, 49), (22, 26)], fill=c1)
        d.polygon([(32, 12), (37, 26), (35, 48), (27, 48), (25, 26)], fill=c2)
        d.polygon([(31, 14), (34, 26), (32, 42), (29, 26)], fill=c3)
        cell = add_outline(cell, outline)
        sheet.paste(cell, (lit * 64, 0))
    sheet.save(SPR_PROPS / "crystal_switch_sheet.png")


def gen_lantern_post() -> None:
    img = Image.new("RGBA", (48, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = hex_rgba("#1c1512")
    wood_d = hex_rgba("#4a2d1b")
    wood_h = hex_rgba("#784c30")
    iron = hex_rgba("#2c323d")
    d.rectangle([22, 12, 26, 58], fill=wood_d)
    d.rectangle([23, 12, 25, 57], fill=wood_h)
    d.rectangle([16, 12, 34, 15], fill=wood_d)
    # Hanging lantern
    d.rectangle([28, 15, 34, 17], fill=iron)
    d.rectangle([27, 17, 35, 27], fill=hex_rgba("#ffae38"))
    d.rectangle([29, 19, 33, 25], fill=hex_rgba("#fff3b0"))
    d.rectangle([27, 27, 35, 29], fill=iron)
    img = add_outline(img, outline)
    img.save(SPR_PROPS / "lantern_post.png")


def gen_eira_sleeping() -> None:
    """Resting/unconscious mechanical girl Eira on a warm camp blanket (64x64)."""
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = hex_rgba("#181a26")
    # Warm woven blanket mat (foot_y = 58)
    d.rounded_rectangle([8, 42, 56, 58], radius=4, fill=hex_rgba("#5c3a2b"))
    d.rounded_rectangle([10, 44, 54, 56], radius=3, fill=hex_rgba("#875840"))
    # Sleeping body & teal capelet
    d.ellipse([24, 38, 48, 52], fill=hex_rgba("#25374f"))
    d.ellipse([28, 40, 46, 50], fill=hex_rgba("#386178"))
    # Dim core crystal on chest
    d.rectangle([34, 43, 37, 46], fill=hex_rgba("#52b8c4"))
    # Silver bob head resting on pillow
    d.ellipse([14, 34, 30, 50], fill=hex_rgba("#c5cfd9"))
    d.ellipse([16, 36, 28, 48], fill=hex_rgba("#ebf2f7"))
    # Face & closed eyes
    d.rectangle([19, 41, 26, 47], fill=hex_rgba("#f5d6be"))
    d.line([(20, 44), (22, 44)], fill=hex_rgba("#40485c"), width=1)
    d.line([(24, 44), (26, 44)], fill=hex_rgba("#40485c"), width=1)
    # Mechanical ear-fin accent
    d.rectangle([16, 37, 19, 41], fill=hex_rgba("#cfa95d"))
    put(img, 17, 39, hex_rgba("#52e3cc"))
    img = add_outline(img, outline)
    img.save(SPR_PROPS / "eira_sleeping.png")


def gen_vfx_beam() -> None:
    """4 frames of 64x64: Eira's Starlight Relic Cannon beam burst."""
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for f in range(4):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        half_h = [4, 14, 18, 10][f]
        d.rectangle([0, 32 - half_h, 63, 32 + half_h], fill=hex_rgba("#25a8c4", 210))
        d.rectangle([0, 32 - max(2, half_h - 4), 63, 32 + max(2, half_h - 4)], fill=hex_rgba("#8cf7ff", 240))
        d.rectangle([0, 32 - max(1, half_h - 8), 63, 32 + max(1, half_h - 8)], fill=hex_rgba("#ffffff", 255))
        # Starburst impact ring
        r = 10 + f * 6
        d.ellipse([32 - r, 32 - r, 32 + r, 32 + r], outline=hex_rgba("#ffe478", 240), width=2)
        sheet.paste(cell, (f * 64, 0))
    sheet.save(SPR_VFX / "vfx_beam.png")


def main() -> None:
    gen_cobble_town()
    gen_house_wall()
    gen_roof_tile()
    gen_abyss_floor()
    gen_abyss_wall()
    gen_push_block_tex()
    gen_crystal_slime()
    gen_abyss_beast()
    gen_rune_brazier_sheet()
    gen_crystal_switch_sheet()
    gen_lantern_post()
    gen_eira_sleeping()
    gen_vfx_beam()
    print("Generated Chapter 1 expansion assets successfully.")


if __name__ == "__main__":
    main()
