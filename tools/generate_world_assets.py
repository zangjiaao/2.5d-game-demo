#!/usr/bin/env python3
"""Deterministic generator for HD-2D Fantasy Ruins world textures, props, slime, VFX, and retro SFX."""

from __future__ import annotations

import math
import os
import random
import struct
import wave
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "assets" / "textures"
SPR_MONSTERS = ROOT / "assets" / "sprites" / "monsters"
SPR_PROPS = ROOT / "assets" / "sprites" / "props"
SPR_VFX = ROOT / "assets" / "sprites" / "vfx"
AUDIO_DIR = ROOT / "assets" / "audio"

for d in (TEX_DIR, SPR_MONSTERS, SPR_PROPS, SPR_VFX, AUDIO_DIR):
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
# 1. Seamless 3D Surface Textures (64x64)
# ---------------------------------------------------------------------------

def gen_grass_night() -> None:
    rng = random.Random(101)
    img = Image.new("RGBA", (64, 64), hex_rgba("#243d34"))
    c_dark = hex_rgba("#1b302a")
    c_mid = hex_rgba("#2d4e40")
    c_hi = hex_rgba("#3e6b50")
    c_tip = hex_rgba("#588c63")
    c_flower_b = hex_rgba("#7cc5e8")
    c_flower_y = hex_rgba("#f0d37a")

    for y in range(64):
        for x in range(64):
            n = rng.random()
            if n < 0.22:
                put(img, x, y, c_dark)
            elif n < 0.55:
                put(img, x, y, c_mid)
            elif n < 0.72:
                put(img, x, y, c_hi)

    # Pixel grass blade tufts
    for _ in range(75):
        bx = rng.randrange(64)
        by = rng.randrange(64)
        put_wrap(img, bx, by, c_dark)
        put_wrap(img, bx, by - 1, c_hi)
        put_wrap(img, bx + 1, by - 1, c_mid)
        if rng.random() < 0.55:
            put_wrap(img, bx - 1, by - 2, c_tip)
        else:
            put_wrap(img, bx + 1, by - 2, c_tip)

    # Tiny moonlight wildflowers
    for _ in range(7):
        fx, fy = rng.randrange(64), rng.randrange(64)
        col = c_flower_b if rng.random() < 0.65 else c_flower_y
        put_wrap(img, fx, fy, col)
        put_wrap(img, fx, fy + 1, c_dark)

    img.save(TEX_DIR / "grass_night.png")


def gen_dirt_path() -> None:
    rng = random.Random(202)
    img = Image.new("RGBA", (64, 64), hex_rgba("#544033"))
    palette = [hex_rgba("#413026"), hex_rgba("#544033"), hex_rgba("#69503f"), hex_rgba("#7d604b")]
    pebble_hi = hex_rgba("#997a62")
    pebble_sh = hex_rgba("#33251d")

    for y in range(64):
        for x in range(64):
            r = rng.random()
            idx = 0 if r < 0.2 else (1 if r < 0.6 else (2 if r < 0.88 else 3))
            put(img, x, y, palette[idx])

    for _ in range(38):
        px, py = rng.randrange(64), rng.randrange(64)
        put_wrap(img, px, py, pebble_hi)
        put_wrap(img, px + 1, py, palette[3])
        put_wrap(img, px, py + 1, pebble_sh)
        put_wrap(img, px + 1, py + 1, pebble_sh)

    img.save(TEX_DIR / "dirt_path.png")


def gen_stone_floor() -> None:
    rng = random.Random(303)
    img = Image.new("RGBA", (64, 64), hex_rgba("#272c3a"))
    grout = hex_rgba("#1e2330")
    s_dark = hex_rgba("#3c4456")
    s_mid = hex_rgba("#515b70")
    s_hi = hex_rgba("#6b7790")
    s_rim = hex_rgba("#8794b0")
    moss_d = hex_rgba("#2b4f3d")
    moss_l = hex_rgba("#457856")

    # 4 rows of staggered 16px-tall flagstones
    tiles = [
        (0, 0, 32, 16), (32, 0, 32, 16),
        (0, 16, 16, 16), (16, 16, 32, 16), (48, 16, 16, 16),
        (0, 32, 24, 16), (24, 32, 24, 16), (48, 32, 16, 16),
        (0, 48, 16, 16), (16, 48, 28, 16), (44, 48, 20, 16),
    ]
    for tx, ty, tw, th in tiles:
        tone_shift = rng.choice([-1, 0, 0, 1])
        for y in range(ty + 1, ty + th - 1):
            for x in range(tx + 1, tx + tw - 1):
                if y == ty + 1 or x == tx + 1:
                    col = s_rim if tone_shift >= 0 else s_hi
                elif y == ty + th - 2 or x == tx + tw - 2:
                    col = s_dark
                else:
                    r = rng.random()
                    if r < 0.16:
                        col = s_dark
                    elif r < 0.72:
                        col = s_mid if tone_shift <= 0 else s_hi
                    else:
                        col = s_hi
                put(img, x, y, col)
        # Subtle crack
        if rng.random() < 0.45:
            cx = tx + rng.randint(4, max(4, tw - 5))
            cy = ty + rng.randint(3, th - 4)
            put(img, cx, cy, grout)
            put(img, cx + 1, cy + 1, s_dark)

    # Moss in seams
    for _ in range(36):
        mx = rng.randrange(64)
        my = rng.choice([0, 15, 16, 31, 32, 47, 48, 63])
        put_wrap(img, mx, my, moss_d)
        put_wrap(img, mx + 1, my, moss_l)
        if rng.random() < 0.5:
            put_wrap(img, mx, my + 1, moss_l)

    img.save(TEX_DIR / "stone_floor.png")


def gen_stone_wall() -> None:
    rng = random.Random(404)
    img = Image.new("RGBA", (64, 64), hex_rgba("#1e2330"))
    s_dark = hex_rgba("#343b4c")
    s_mid = hex_rgba("#495266")
    s_hi = hex_rgba("#626d85")
    s_rim = hex_rgba("#7d89a3")
    moss = hex_rgba("#386649")

    for row in range(4):
        y0 = row * 16
        offset = (row % 2) * 16
        for b in range(2):
            x0 = (b * 32 + offset) % 64
            for dy in range(1, 15):
                for dx in range(1, 31):
                    x = (x0 + dx) % 64
                    y = y0 + dy
                    if dy == 1:
                        col = s_rim
                    elif dy == 2 or dx == 1:
                        col = s_hi
                    elif dy == 14 or dx == 30:
                        col = s_dark
                    else:
                        r = rng.random()
                        col = s_dark if r < 0.18 else (s_mid if r < 0.8 else s_hi)
                    put(img, x, y, col)

    for _ in range(28):
        mx = rng.randrange(64)
        my = rng.choice([0, 1, 15, 16, 31, 32, 47, 48])
        put_wrap(img, mx, my, moss)
        put_wrap(img, mx + 1, my, moss)

    img.save(TEX_DIR / "stone_wall.png")


def gen_stone_pillar() -> None:
    rng = random.Random(505)
    img = Image.new("RGBA", (64, 64), hex_rgba("#4a5368"))
    s_dark = hex_rgba("#2f3646")
    s_mid = hex_rgba("#4e586e")
    s_hi = hex_rgba("#6d7994")
    s_rim = hex_rgba("#8e9bb8")
    gold_trim = hex_rgba("#b59254")

    # Vertical fluting
    for y in range(64):
        for x in range(64):
            flute = x % 8
            if flute == 0:
                col = s_dark
            elif flute in (1, 2):
                col = s_hi
            elif flute == 3:
                col = s_rim
            elif flute == 7:
                col = s_dark
            else:
                col = s_mid
            if rng.random() < 0.08:
                col = s_dark
            put(img, x, y, col)

    # Carved horizontal capital & base bands
    for y in (0, 1, 2, 3, 6, 7, 56, 57, 60, 61, 62, 63):
        for x in range(64):
            if y in (2, 61):
                put(img, x, y, gold_trim if (x % 4 != 0) else s_dark)
            elif y in (0, 6, 56, 60):
                put(img, x, y, s_rim)
            elif y in (3, 7, 57, 63):
                put(img, x, y, s_dark)
            else:
                put(img, x, y, s_hi)

    img.save(TEX_DIR / "stone_pillar.png")


def gen_wood_planks() -> None:
    rng = random.Random(606)
    img = Image.new("RGBA", (64, 64), hex_rgba("#382317"))
    w_dark = hex_rgba("#472e1e")
    w_mid = hex_rgba("#63412b")
    w_hi = hex_rgba("#7d5439")
    nail = hex_rgba("#211712")

    for row in range(4):
        y0 = row * 16
        for dy in range(1, 15):
            for x in range(64):
                if dy == 1:
                    col = w_hi
                elif dy == 14:
                    col = w_dark
                else:
                    grain = (x + row * 7) % 11
                    col = w_dark if grain == 0 else (w_hi if grain == 5 and rng.random() < 0.5 else w_mid)
                put(img, x, y0 + dy, col)
        # Seam & nails
        sx = (row * 23 + 12) % 64
        for dy in range(1, 15):
            put(img, sx, y0 + dy, nail)
        for nx in ((sx + 3) % 64, (sx - 3) % 64):
            put(img, nx, y0 + 4, nail)
            put(img, nx, y0 + 11, nail)

    img.save(TEX_DIR / "wood_planks.png")


# ---------------------------------------------------------------------------
# 2. Luminous Slime Sprite Sheet (256x64 = 4 frames of 64x64, foot_y = 58)
# ---------------------------------------------------------------------------

def gen_slime_sheet() -> None:
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    outline = hex_rgba("#122d3a")
    c_shadow = hex_rgba("#1b5b6b")
    c_body = hex_rgba("#2c93a6")
    c_bright = hex_rgba("#5cd6de")
    c_core = hex_rgba("#b5f8fa")
    c_white = hex_rgba("#ebffff")
    c_eye = hex_rgba("#102430")

    # (rx, ry, y_lift, sparkle_phase)
    frames = [
        (16, 13, 0, 0),
        (18, 11, 0, 1),
        (14, 15, 4, 2),
        (15, 14, 2, 3),
    ]
    foot_y = 58

    for idx, (rx, ry, lift, phase) in enumerate(frames):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        cx = 32
        cy = foot_y - ry - lift

        for y in range(64):
            for x in range(64):
                dx = (x - cx) / float(rx)
                # Slightly flatter bottom, domed top
                dy_raw = y - cy
                eff_ry = ry * (0.82 if dy_raw > 0 else 1.08)
                dy = dy_raw / float(eff_ry)
                d2 = dx * dx + dy * dy
                if d2 <= 1.0:
                    # Layered translucent slime shading
                    if dy > 0.35 or d2 > 0.78:
                        col = c_shadow
                    elif dy < -0.15 and dx < 0.25 and d2 < 0.45:
                        col = c_bright
                    else:
                        col = c_body
                    # Inner luminous core
                    core_d2 = ((x - cx) / (rx * 0.48)) ** 2 + ((y - (cy - 1)) / (ry * 0.42)) ** 2
                    if core_d2 < 0.75:
                        col = c_core
                    put(cell, x, y, col)

        # Specular highlight blob top-left
        for hx, hy in [(-6, -6), (-5, -6), (-6, -5), (-5, -5), (-7, -5), (-4, -7)]:
            put(cell, cx + hx, cy + hy, c_white)

        # Cute expressive eyes
        ey = cy + 1
        for ex in (cx - 5, cx + 4):
            for ox in (0, 1):
                for oy in (0, 1, 2):
                    put(cell, ex + ox, ey + oy, c_eye)
            put(cell, ex, ey, c_white)

        cell = add_outline(cell, outline)

        # Floating bioluminescent motes
        motes = [
            (cx - 18, cy - 8 - (phase % 2)),
            (cx + 17, cy - 10 + ((phase + 1) % 3)),
            (cx + 2, cy - ry - 6 - (phase % 3)),
        ]
        for mx, my in motes:
            put(cell, mx, my, c_white if phase % 2 == 0 else c_bright)

        sheet.paste(cell, (idx * 64, 0))

    sheet.save(SPR_MONSTERS / "slime_sheet.png")


# ---------------------------------------------------------------------------
# 3. 2.5D Props (Campfire, Brazier, Pine Tree, Bush, Chest, Signpost, Icons)
# ---------------------------------------------------------------------------

def gen_campfire_sheet() -> None:
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    outline = hex_rgba("#1d161b")
    stone_d = hex_rgba("#383f52")
    stone_l = hex_rgba("#636e87")
    wood_d = hex_rgba("#4a2d1c")
    wood_l = hex_rgba("#784b30")
    f_red = hex_rgba("#c93818")
    f_org = hex_rgba("#f57921")
    f_yel = hex_rgba("#ffd24c")
    f_wht = hex_rgba("#fff6c4")

    foot_y = 58
    for idx in range(4):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        # Crossed logs
        d.line([(20, foot_y - 4), (44, foot_y - 9)], fill=wood_d, width=4)
        d.line([(20, foot_y - 9), (44, foot_y - 4)], fill=wood_l, width=4)

        # Stone fire ring
        stones = [(17, 53), (22, 56), (29, 57), (36, 57), (43, 55), (47, 52), (24, 51), (40, 51)]
        for sx, sy in stones:
            d.rectangle([sx - 3, sy - 2, sx + 3, sy + 2], fill=stone_d)
            d.rectangle([sx - 2, sy - 2, sx + 2, sy], fill=stone_l)

        # Animated dancing flames
        sway = [-2, 1, 2, -1][idx]
        tall = [22, 26, 23, 25][idx]
        for y in range(foot_y - 7 - tall, foot_y - 6):
            t = (y - (foot_y - 7 - tall)) / float(tall)  # 0 at tip, 1 at base
            half_w = int(math.sin(t * math.pi * 0.85) * 11) + 1
            cx = 32 + int(sway * (1.0 - t) * 1.4) + int(math.sin(t * 6.0 + idx * 1.5) * 1.5)
            for x in range(cx - half_w, cx + half_w + 1):
                dist = abs(x - cx) / max(1.0, float(half_w))
                if t > 0.62 and dist < 0.42:
                    col = f_wht
                elif t > 0.35 and dist < 0.65:
                    col = f_yel
                elif dist < 0.85:
                    col = f_org
                else:
                    col = f_red
                put(cell, x, y, col)

        # Rising sparks
        sparks = [(28 + idx * 2, 22 - idx * 2), (37 - idx, 18 - (idx % 2) * 3), (32 + sway, 14 + idx)]
        for sx, sy in sparks:
            put(cell, sx, sy, f_yel)
            put(cell, sx, sy - 1, f_wht)

        cell = add_outline(cell, outline)
        sheet.paste(cell, (idx * 64, 0))

    sheet.save(SPR_PROPS / "campfire_sheet.png")


def gen_brazier_sheet() -> None:
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    outline = hex_rgba("#181a24")
    s_dark = hex_rgba("#31384a")
    s_mid = hex_rgba("#4e576e")
    s_hi = hex_rgba("#76829e")
    gold = hex_rgba("#cfa95d")
    f_red = hex_rgba("#cf3c1b")
    f_org = hex_rgba("#fa8223")
    f_yel = hex_rgba("#ffd859")
    f_wht = hex_rgba("#fff8cc")

    for idx in range(4):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        # Pedestal & bowl (foot_y = 58)
        d.rectangle([23, 52, 41, 58], fill=s_dark)
        d.rectangle([24, 52, 40, 55], fill=s_mid)
        d.rectangle([27, 40, 37, 52], fill=s_mid)
        d.rectangle([28, 40, 32, 52], fill=s_hi)
        d.polygon([(20, 31), (44, 31), (40, 41), (24, 41)], fill=s_dark)
        d.polygon([(22, 31), (42, 31), (39, 38), (25, 38)], fill=s_mid)
        d.rectangle([20, 30, 44, 32], fill=gold)

        # Flame inside bowl
        sway = [-1, 1, 2, -2][idx]
        tall = [16, 19, 17, 20][idx]
        for y in range(30 - tall, 31):
            t = (y - (30 - tall)) / float(tall)
            hw = int(math.sin(t * math.pi * 0.85) * 9) + 1
            cx = 32 + int(sway * (1.0 - t))
            for x in range(cx - hw, cx + hw + 1):
                dist = abs(x - cx) / max(1.0, float(hw))
                col = f_wht if (t > 0.65 and dist < 0.4) else (f_yel if (t > 0.35 and dist < 0.65) else (f_org if dist < 0.85 else f_red))
                put(cell, x, y, col)

        cell = add_outline(cell, outline)
        sheet.paste(cell, (idx * 64, 0))

    sheet.save(SPR_PROPS / "brazier_sheet.png")


def gen_pine_tree() -> None:
    rng = random.Random(707)
    img = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = hex_rgba("#101b1d")
    trunk_d = hex_rgba("#382317")
    trunk_l = hex_rgba("#5c3a26")
    leaf_d = hex_rgba("#172e29")
    leaf_m = hex_rgba("#24473b")
    leaf_h = hex_rgba("#35634d")
    leaf_rim = hex_rgba("#528a68")

    # Trunk (base at y = 120)
    d.rectangle([42, 92, 54, 120], fill=trunk_d)
    d.rectangle([44, 92, 49, 119], fill=trunk_l)
    d.rectangle([39, 116, 57, 120], fill=trunk_d)

    # 4 tiered pine boughs
    tiers = [
        (96, 36, 26),
        (76, 30, 26),
        (56, 24, 24),
        (36, 16, 26),
    ]
    for base_y, half_w, height in tiers:
        top_y = base_y - height
        for y in range(top_y, base_y + 1):
            t = (y - top_y) / float(height)
            w = int(t * half_w) + 1
            for x in range(48 - w, 48 + w + 1):
                # Scalloped bottom edge
                if y > base_y - 3 and ((x + base_y) % 7 in (0, 1)):
                    continue
                rel_x = (x - 48) / max(1.0, float(w))
                r = rng.random()
                if rel_x < -0.35 and t < 0.75:
                    col = leaf_rim if r < 0.5 else leaf_h
                elif rel_x < 0.2 and t < 0.8:
                    col = leaf_h if r < 0.55 else leaf_m
                elif t > 0.82 or rel_x > 0.45:
                    col = leaf_d
                else:
                    col = leaf_m
                put(img, x, y, col)

    img = add_outline(img, outline)
    img.save(SPR_PROPS / "pine_tree.png")


def gen_bush() -> None:
    rng = random.Random(808)
    img = Image.new("RGBA", (48, 36), (0, 0, 0, 0))
    outline = hex_rgba("#101c1c")
    c_d = hex_rgba("#19332b")
    c_m = hex_rgba("#284f3f")
    c_h = hex_rgba("#3e7355")
    c_rim = hex_rgba("#5a966c")
    berry = hex_rgba("#7be0f0")

    blobs = [(16, 22, 11, 9), (24, 17, 12, 11), (32, 22, 11, 9)]
    for bx, by, rx, ry in blobs:
        for y in range(by - ry, by + ry + 1):
            for x in range(bx - rx, bx + rx + 1):
                dx = (x - bx) / float(rx)
                dy = (y - by) / float(ry)
                if dx * dx + dy * dy <= 1.0:
                    if dy < -0.35 and dx < 0.2:
                        col = c_rim if rng.random() < 0.55 else c_h
                    elif dy > 0.35:
                        col = c_d
                    else:
                        col = c_h if rng.random() < 0.35 else c_m
                    put(img, x, y, col)

    for bx, by in [(15, 20), (25, 16), (31, 21), (21, 24)]:
        put(img, bx, by, berry)

    img = add_outline(img, outline)
    img.save(SPR_PROPS / "bush.png")


def gen_chest_sheet() -> None:
    sheet = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    outline = hex_rgba("#1a1418")
    wood_d = hex_rgba("#4c2d1b")
    wood_m = hex_rgba("#734529")
    wood_h = hex_rgba("#995f39")
    gold_d = hex_rgba("#9e7834")
    gold_l = hex_rgba("#e8c36b")
    glow = hex_rgba("#fff0a8")

    # Frame 0: Closed chest (foot_y = 58)
    c0 = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d0 = ImageDraw.Draw(c0)
    d0.rectangle([16, 36, 48, 57], fill=wood_d)
    d0.rectangle([18, 38, 46, 55], fill=wood_m)
    d0.rectangle([17, 30, 47, 38], fill=wood_h)
    d0.rectangle([19, 28, 45, 31], fill=wood_h)
    # Gold bands & lock
    d0.rectangle([16, 37, 48, 39], fill=gold_l)
    d0.rectangle([21, 29, 24, 57], fill=gold_d)
    d0.rectangle([40, 29, 43, 57], fill=gold_d)
    d0.rectangle([29, 35, 35, 43], fill=gold_l)
    d0.rectangle([31, 38, 33, 41], fill=outline)
    c0 = add_outline(c0, outline)
    sheet.paste(c0, (0, 0))

    # Frame 1: Opened chest
    c1 = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d1 = ImageDraw.Draw(c1)
    # Open lid behind
    d1.rectangle([17, 20, 47, 34], fill=wood_d)
    d1.rectangle([19, 22, 45, 32], fill=wood_m)
    d1.rectangle([17, 20, 47, 22], fill=gold_l)
    # Glowing interior
    d1.rectangle([18, 34, 46, 41], fill=glow)
    # Base
    d1.rectangle([16, 40, 48, 57], fill=wood_d)
    d1.rectangle([18, 42, 46, 55], fill=wood_m)
    d1.rectangle([16, 39, 48, 41], fill=gold_l)
    d1.rectangle([21, 40, 24, 57], fill=gold_d)
    d1.rectangle([40, 40, 43, 57], fill=gold_d)
    c1 = add_outline(c1, outline)
    sheet.paste(c1, (64, 0))

    sheet.save(SPR_PROPS / "chest_sheet.png")


def gen_signpost() -> None:
    img = Image.new("RGBA", (48, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = hex_rgba("#1c1514")
    w_d = hex_rgba("#4c301e")
    w_m = hex_rgba("#734a2e")
    w_h = hex_rgba("#996742")
    ink = hex_rgba("#382317")

    d.rectangle([21, 20, 27, 58], fill=w_d)
    d.rectangle([22, 20, 25, 57], fill=w_m)
    d.rectangle([8, 22, 40, 38], fill=w_d)
    d.rectangle([10, 24, 38, 36], fill=w_m)
    d.rectangle([10, 24, 38, 26], fill=w_h)
    # Tiny painted text lines
    d.rectangle([14, 28, 34, 29], fill=ink)
    d.rectangle([14, 32, 28, 33], fill=ink)

    img = add_outline(img, outline)
    img.save(SPR_PROPS / "signpost.png")


def gen_icons_and_particle() -> None:
    # Interact [E] icon
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    bg = hex_rgba("#141b30")
    gold = hex_rgba("#e8c36b")
    wht = hex_rgba("#fff8e1")
    d.rounded_rectangle([3, 3, 28, 26], radius=4, fill=bg, outline=gold, width=2)
    d.polygon([(13, 26), (19, 26), (16, 30)], fill=gold)
    # Crisp pixel 'E'
    d.rectangle([11, 8, 13, 21], fill=wht)
    d.rectangle([11, 8, 21, 10], fill=wht)
    d.rectangle([11, 14, 19, 16], fill=wht)
    d.rectangle([11, 19, 21, 21], fill=wht)
    img.save(SPR_PROPS / "icon_interact.png")

    # Alert ! icon
    alert = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    da = ImageDraw.Draw(alert)
    red = hex_rgba("#d93829")
    da.rounded_rectangle([5, 3, 26, 26], radius=6, fill=red, outline=gold, width=2)
    da.rectangle([14, 7, 17, 17], fill=wht)
    da.rectangle([14, 20, 17, 23], fill=wht)
    alert.save(SPR_PROPS / "icon_alert.png")

    # Ember spark particle (8x8)
    part = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    dp = ImageDraw.Draw(part)
    dp.rectangle([2, 2, 5, 5], fill=hex_rgba("#ff9c38", 230))
    dp.rectangle([3, 3, 4, 4], fill=hex_rgba("#fff6c4", 255))
    part.save(SPR_PROPS / "ember_particle.png")


# ---------------------------------------------------------------------------
# 4. Battle VFX Sheets (256x64 = 4 frames of 64x64)
# ---------------------------------------------------------------------------

def gen_vfx_sheets() -> None:
    # Slash VFX
    slash = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    c_outer = hex_rgba("#7cc5ff", 220)
    c_mid = hex_rgba("#d9f4ff", 245)
    c_core = hex_rgba("#ffffff", 255)
    for f in range(4):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        start_ang = -120 + f * 35
        end_ang = start_ang + 95 - f * 12
        for deg in range(start_ang, end_ang, 2):
            rad = math.radians(deg)
            for r in range(16, 26 - f * 2):
                x = int(32 + math.cos(rad) * r)
                y = int(32 + math.sin(rad) * r)
                col = c_core if abs(r - 21) <= 1 else (c_mid if abs(r - 21) <= 3 else c_outer)
                put(cell, x, y, col)
        slash.paste(cell, (f * 64, 0))
    slash.save(SPR_VFX / "vfx_slash.png")

    # Ember / Skill burst VFX
    ember = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for f in range(4):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        rad_max = 10 + f * 7
        for y in range(64):
            for x in range(64):
                d2 = math.hypot(x - 32, y - 32)
                ring = abs(d2 - rad_max * 0.7)
                if d2 < rad_max and (f < 2 or ring < 6):
                    if d2 < rad_max * 0.45 and f < 3:
                        col = hex_rgba("#fff6c4", 255)
                    elif d2 < rad_max * 0.78:
                        col = hex_rgba("#ffae38", 235)
                    else:
                        col = hex_rgba("#e0431b", 200)
                    put(cell, x, y, col)
        ember.paste(cell, (f * 64, 0))
    ember.save(SPR_VFX / "vfx_ember.png")

    # Heal VFX
    heal = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    g1 = hex_rgba("#5be095", 220)
    g2 = hex_rgba("#b8ffd2", 250)
    gw = hex_rgba("#ffffff", 255)
    for f in range(4):
        cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(cell)
        # Rising halo
        ry = 48 - f * 10
        d.ellipse([16, ry - 4, 48, ry + 4], outline=g1, width=2)
        # Plus sparkles
        pts = [(22, 42 - f * 8), (42, 38 - f * 7), (32, 30 - f * 6), (26, 22 - f * 4)]
        for px, py in pts:
            d.line([(px - 3, py), (px + 3, py)], fill=g2, width=1)
            d.line([(px, py - 3), (px, py + 3)], fill=g2, width=1)
            put(cell, px, py, gw)
        heal.paste(cell, (f * 64, 0))
    heal.save(SPR_VFX / "vfx_heal.png")


# ---------------------------------------------------------------------------
# 5. Synthesized Retro WAV SFX (22050 Hz, 16-bit mono)
# ---------------------------------------------------------------------------

def write_wav(name: str, samples: list[float], sr: int = 22050) -> None:
    path = AUDIO_DIR / name
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames += struct.pack("<h", int(v * 32767))
        wf.writeframes(bytes(frames))


def synth_tone(freq_start: float, freq_end: float, dur: float, wave_type: str = "square", vol: float = 0.28, sr: int = 22050) -> list[float]:
    n = int(sr * dur)
    out = []
    phase = 0.0
    rng = random.Random(int(freq_start * 10) + n)
    for i in range(n):
        t = i / max(1, n - 1)
        f = freq_start + (freq_end - freq_start) * t
        phase += 2.0 * math.pi * f / sr
        env = min(1.0, i / (sr * 0.006)) * ((1.0 - t) ** 1.4)
        if wave_type == "square":
            raw = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave_type == "triangle":
            raw = 2.0 * abs(2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0) - 1.0
        elif wave_type == "noise":
            raw = rng.uniform(-1.0, 1.0)
        else:
            raw = math.sin(phase)
        out.append(raw * env * vol)
    return out


def gen_sfx() -> None:
    write_wav("step.wav", synth_tone(140, 80, 0.06, "noise", 0.14))
    write_wav("ui_move.wav", synth_tone(640, 720, 0.055, "square", 0.18))
    write_wav("ui_confirm.wav", synth_tone(523.25, 523.25, 0.06, "square", 0.2) + synth_tone(783.99, 783.99, 0.10, "square", 0.2))
    write_wav("ui_cancel.wav", synth_tone(392.0, 261.63, 0.11, "triangle", 0.22))
    write_wav("alert.wav", synth_tone(587.3, 880.0, 0.08, "square", 0.24) + synth_tone(880.0, 1174.6, 0.12, "square", 0.22))
    write_wav("slash.wav", synth_tone(900, 180, 0.14, "noise", 0.28))
    write_wav("skill.wav", synth_tone(320, 960, 0.16, "square", 0.24) + synth_tone(800, 220, 0.18, "noise", 0.24))
    write_wav("hit.wav", synth_tone(210, 55, 0.16, "square", 0.30))
    write_wav("defend.wav", synth_tone(440, 660, 0.14, "triangle", 0.25))
    write_wav("heal.wav", synth_tone(523.25, 659.25, 0.10, "triangle", 0.22) + synth_tone(659.25, 1046.5, 0.20, "sine", 0.24))
    write_wav(
        "victory.wav",
        synth_tone(523.25, 523.25, 0.11, "square", 0.20)
        + synth_tone(659.25, 659.25, 0.11, "square", 0.20)
        + synth_tone(783.99, 783.99, 0.11, "square", 0.20)
        + synth_tone(1046.5, 1046.5, 0.28, "square", 0.22),
    )
    write_wav(
        "defeat.wav",
        synth_tone(392.0, 349.2, 0.18, "triangle", 0.22)
        + synth_tone(329.6, 261.6, 0.22, "triangle", 0.22)
        + synth_tone(246.9, 174.6, 0.35, "triangle", 0.22),
    )


def main() -> None:
    gen_grass_night()
    gen_dirt_path()
    gen_stone_floor()
    gen_stone_wall()
    gen_stone_pillar()
    gen_wood_planks()
    gen_slime_sheet()
    gen_campfire_sheet()
    gen_brazier_sheet()
    gen_pine_tree()
    gen_bush()
    gen_chest_sheet()
    gen_signpost()
    gen_icons_and_particle()
    gen_vfx_sheets()
    gen_sfx()
    print("Generated world textures, props, slime, VFX, and SFX successfully.")


if __name__ == "__main__":
    main()
