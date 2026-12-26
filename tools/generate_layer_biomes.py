#!/usr/bin/env python3
"""Generate Made-in-Abyss Layer 1 (Sunlit Highland Canyon) & Layer 2 (Inverted Forest) pixel art assets."""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_chapter1_characters import build_1dir_strip, hex_rgba

TEX_DIR = ROOT / "assets" / "textures"
PROP_DIR = ROOT / "assets" / "sprites" / "props"
CHAR_DIR = ROOT / "assets" / "sprites" / "characters"
MON_DIR = ROOT / "assets" / "sprites" / "monsters"

for d in (TEX_DIR, PROP_DIR, CHAR_DIR, MON_DIR):
    d.mkdir(parents=True, exist_ok=True)


def _save(img: Image.Image, path: Path) -> None:
    img.save(path, format="PNG")
    print(f"  Generated: {path.relative_to(ROOT)} ({img.size[0]}x{img.size[1]})")


# ---------------------------------------------------------------------------
# 1. Layer 1 & Layer 2 Seamless Pixel Textures (64x64 crisp pixel tiles)
# ---------------------------------------------------------------------------

def gen_sunlit_grass() -> None:
    rng = random.Random(101)
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (78, 152, 68, 255))
    px = img.load()
    palette = [
        (68, 138, 60, 255),
        (78, 152, 68, 255),
        (92, 168, 74, 255),
        (114, 184, 82, 255),
        (60, 124, 54, 255),
    ]
    for y in range(h):
        for x in range(w):
            n = (math.sin(x * 0.25) + math.cos(y * 0.28)) * 0.5 + rng.uniform(-0.6, 0.6)
            idx = max(0, min(len(palette) - 1, int((n + 1.2) / 2.4 * len(palette))))
            px[x, y] = palette[idx]
    # Crisp grass blades & sunlit wildflowers
    for _ in range(95):
        bx, by = rng.randrange(w), rng.randrange(h)
        px[bx, by] = (138, 204, 92, 255)
        px[bx, (by - 1) % h] = (158, 218, 108, 255)
        px[bx, (by + 1) % h] = (52, 112, 48, 255)
    for _ in range(18):
        fx, fy = rng.randrange(w), rng.randrange(h)
        col = rng.choice([(252, 246, 178, 255), (255, 255, 245, 255), (248, 188, 120, 255)])
        px[fx, fy] = col
        px[(fx + 1) % w, fy] = col
    _save(img, TEX_DIR / "sunlit_grass.png")


def gen_canyon_cliff() -> None:
    rng = random.Random(102)
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (146, 116, 86, 255))
    px = img.load()
    for y in range(h):
        band = int((y + math.sin(y * 0.35) * 2.0) // 8) % 4
        base_cols = [
            (158, 126, 94),
            (142, 110, 82),
            (126, 98, 74),
            (166, 136, 102),
        ]
        br, bg, bb = base_cols[band]
        for x in range(w):
            jit = rng.randint(-10, 10)
            # Horizontal strata crack
            if (y + int(math.sin(x * 0.2) * 1.5)) % 16 == 0:
                px[x, y] = (74, 58, 46, 255)
            else:
                px[x, y] = (
                    max(0, min(255, br + jit)),
                    max(0, min(255, bg + jit)),
                    max(0, min(255, bb + jit)),
                    255,
                )
    # Sunlit green moss crevices hanging along top ridges
    for x in range(w):
        moss_len = 2 + int((math.sin(x * 0.35) + 1.0) * 2.5) + rng.randint(0, 2)
        for dy in range(moss_len):
            px[x, dy % h] = (86, 158, 72, 255) if dy < moss_len - 1 else (58, 118, 54, 255)
    _save(img, TEX_DIR / "canyon_cliff.png")


def gen_waterfall_water() -> None:
    rng = random.Random(103)
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (58, 178, 198, 255))
    px = img.load()
    for y in range(h):
        for x in range(w):
            wave = math.sin(x * 0.45 + math.sin(y * 0.2)) * 0.5 + math.cos(y * 0.32) * 0.5
            if wave > 0.55:
                px[x, y] = (176, 242, 246, 255)
            elif wave > 0.15:
                px[x, y] = (92, 210, 224, 255)
            elif wave > -0.35:
                px[x, y] = (54, 174, 196, 255)
            else:
                px[x, y] = (36, 138, 166, 255)
    # Vertical foam streaks for rushing sunlit water
    for _ in range(36):
        sx = rng.randrange(w)
        sy = rng.randrange(h)
        slen = rng.randint(4, 12)
        for dy in range(slen):
            px[sx, (sy + dy) % h] = (224, 252, 255, 255)
    _save(img, TEX_DIR / "waterfall_water.png")


def gen_inverted_moss() -> None:
    rng = random.Random(201)
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (38, 48, 66, 255))
    px = img.load()
    palette = [
        (30, 38, 58, 255),
        (38, 54, 70, 255),
        (48, 68, 78, 255),
        (56, 44, 78, 255),
        (34, 66, 68, 255),
    ]
    for y in range(h):
        for x in range(w):
            n = (math.sin(x * 0.3) + math.cos(y * 0.25)) * 0.5 + rng.uniform(-0.6, 0.6)
            idx = max(0, min(len(palette) - 1, int((n + 1.2) / 2.4 * len(palette))))
            px[x, y] = palette[idx]
    # Bioluminescent violet & cyan spores embedded in moss
    for _ in range(42):
        sx, sy = rng.randrange(w), rng.randrange(h)
        px[sx, sy] = rng.choice([(112, 236, 218, 255), (186, 122, 248, 255), (84, 188, 176, 255)])
    _save(img, TEX_DIR / "inverted_moss.png")


def gen_inverted_bark() -> None:
    rng = random.Random(202)
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (56, 40, 62, 255))
    px = img.load()
    for y in range(h):
        for x in range(w):
            ridge = math.sin(x * 0.55 + math.sin(y * 0.18) * 1.6)
            jit = rng.randint(-6, 6)
            if ridge < -0.55:
                px[x, y] = (30, 20, 38, 255)
            elif ridge > 0.55:
                px[x, y] = (86, 62, 92, 255)
            else:
                px[x, y] = (max(0, 58 + jit), max(0, 42 + jit), max(0, 66 + jit), 255)
    # Glowing emerald-violet lichen veins
    for _ in range(16):
        vx, vy = rng.randrange(w), rng.randrange(h)
        for dy in range(rng.randint(3, 8)):
            px[(vx + (dy % 2)) % w, (vy + dy) % h] = (92, 206, 186, 255)
    _save(img, TEX_DIR / "inverted_bark.png")


# ---------------------------------------------------------------------------
# 2. Biome Props
# ---------------------------------------------------------------------------

def gen_windmill_prop() -> None:
    w, h = 96, 112
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Wooden support tower
    d.polygon([(36, 108), (60, 108), (54, 42), (42, 42)], fill=(122, 82, 50, 255), outline=(44, 28, 18, 255))
    # Cross braces
    for y in (58, 76, 94):
        d.line([(40, y), (56, y)], fill=(76, 48, 28, 255), width=2)
    d.line([(41, 60), (55, 76)], fill=(76, 48, 28, 255), width=2)
    d.line([(55, 60), (41, 76)], fill=(76, 48, 28, 255), width=2)
    # Roof cap
    d.polygon([(38, 44), (58, 44), (48, 30)], fill=(168, 72, 54, 255), outline=(48, 24, 20, 255))
    # 4 Windmill canvas sails angled diagonally
    cx, cy = 48, 42
    for ang_deg in (30, 120, 210, 300):
        rad = math.radians(ang_deg)
        dx, dy = math.cos(rad), math.sin(rad)
        px_v, py_v = -dy, dx
        x1, y1 = cx + dx * 6, cy + dy * 6
        x2, y2 = cx + dx * 38, cy + dy * 38
        poly = [
            (x1, y1),
            (x2, y2),
            (x2 + px_v * 11, y2 + py_v * 11),
            (x1 + px_v * 8, y1 + py_v * 8),
        ]
        d.polygon(poly, fill=(242, 232, 204, 255), outline=(88, 66, 46, 255))
        d.line([(cx, cy), (x2, y2)], fill=(96, 62, 36, 255), width=3)
    d.ellipse([(cx - 5, cy - 5), (cx + 5, cy + 5)], fill=(186, 138, 68, 255), outline=(48, 28, 18, 255))
    _save(img, PROP_DIR / "windmill_prop.png")


def gen_giant_mushroom() -> None:
    w, h = 64, 72
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Thick curved glowing stalk
    d.polygon([(26, 68), (38, 68), (35, 30), (28, 30)], fill=(208, 198, 226, 255), outline=(48, 34, 68, 255))
    d.line([(30, 66), (31, 34)], fill=(238, 234, 250, 255), width=2)
    # Underside glowing cyan gills
    d.ellipse([(10, 22), (54, 38)], fill=(86, 226, 214, 255), outline=(36, 86, 94, 255))
    # Giant dome violet-indigo cap
    d.pieslice([(6, 6), (58, 46)], 180, 360, fill=(116, 62, 168, 255), outline=(36, 18, 56, 255))
    d.chord([(6, 20), (58, 34)], 0, 180, fill=(146, 86, 204, 255), outline=(36, 18, 56, 255))
    # Bioluminescent spots on cap
    for sx, sy, r in [(18, 18, 3), (30, 13, 4), (44, 17, 3), (24, 24, 2), (38, 23, 2)]:
        d.ellipse([(sx - r, sy - r), (sx + r, sy + r)], fill=(122, 248, 232, 255))
    _save(img, PROP_DIR / "giant_mushroom.png")


def gen_hanging_foliage() -> None:
    rng = random.Random(204)
    w, h = 96, 96
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Upside-down hanging glowing canopy cluster (dense at top, trailing vines downward!)
    for cx, cy, rx, ry, col in [
        (48, 18, 42, 16, (38, 72, 82, 255)),
        (28, 28, 24, 18, (52, 92, 96, 255)),
        (68, 28, 24, 18, (52, 92, 96, 255)),
        (48, 34, 30, 20, (62, 118, 112, 255)),
        (34, 44, 18, 16, (76, 62, 128, 255)),
        (62, 44, 18, 16, (76, 62, 128, 255)),
    ]:
        d.ellipse([(cx - rx, cy - ry), (cx + rx, cy + ry)], fill=col, outline=(22, 34, 46, 255))
    # Long glowing trailing vines dangling downward
    for vx in (18, 30, 42, 54, 66, 78):
        vlen = rng.randint(46, 88)
        for y in range(28, vlen):
            ox = int(math.sin(y * 0.16 + vx) * 2.5)
            col = (88, 224, 198, 255) if y % 7 == 0 else (48, 132, 118, 255)
            d.rectangle([(vx + ox, y), (vx + ox + 1, y + 1)], fill=col)
            if y % 11 == 0:
                d.ellipse([(vx + ox - 2, y - 1), (vx + ox + 3, y + 3)], fill=(154, 114, 246, 255))
    _save(img, PROP_DIR / "hanging_foliage.png")


def gen_relic_beacon_sheet() -> None:
    w, h = 128, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for idx, lit in enumerate((False, True)):
        ox = idx * 64
        # Stone plinth & iron cradle
        d.rectangle([(ox + 20, 48), (ox + 44, 60)], fill=(78, 72, 94, 255), outline=(24, 20, 34, 255))
        d.rectangle([(ox + 25, 22), (ox + 39, 48)], fill=(62, 56, 78, 255), outline=(24, 20, 34, 255))
        # Ancient Abyssal Relic Lantern Orb
        orb_col = (196, 132, 255, 255) if lit else (84, 78, 104, 255)
        core_col = (242, 232, 255, 255) if lit else (112, 108, 132, 255)
        if lit:
            d.ellipse([(ox + 15, 4), (ox + 49, 38)], fill=(142, 86, 236, 95))
        d.ellipse([(ox + 21, 10), (ox + 43, 32)], fill=orb_col, outline=(34, 22, 54, 255))
        d.ellipse([(ox + 26, 15), (ox + 38, 27)], fill=core_col)
        # Crown ring
        d.polygon([(ox + 22, 11), (ox + 32, 4), (ox + 42, 11)], fill=(192, 162, 92, 255), outline=(44, 34, 20, 255))
    _save(img, PROP_DIR / "relic_beacon_sheet.png")


# ---------------------------------------------------------------------------
# 3. Seeker Camp Watcher NPC (Painted onto nb3 CC0 studio_64 8-frame mannequin!)
# ---------------------------------------------------------------------------

def gen_watcher_npc() -> None:
    watcher = {
        "kind": "friend_a",
        "skin": (hex_rgba("#ecd0bc"), hex_rgba("#d1ae96"), hex_rgba("#a8846e")),
        "hair": (hex_rgba("#c8c2dc"), hex_rgba("#928aa8"), hex_rgba("#605874")),
        "top": (hex_rgba("#463864"), hex_rgba("#312548"), hex_rgba("#1f1630")),
        "bottom": (hex_rgba("#2f2940"), hex_rgba("#201b2c"), hex_rgba("#14101e")),
        "boots": (hex_rgba("#382b44"), hex_rgba("#22192c")),
        "accent": (hex_rgba("#52e8d2"), hex_rgba("#289c94")),
        "eye": hex_rgba("#64f4e4"),
        "outline": hex_rgba("#120d1c"),
        "scarf": True,
    }
    build_1dir_strip("idle.png", 0, "S", "npc_watcher.png", watcher)
    print("  Generated: assets/sprites/characters/npc_watcher.png (studio_64 8-frame)")


# ---------------------------------------------------------------------------
# 4. Made-in-Abyss Inspired Monsters (4-frame animated pixel sprite sheets!)
# ---------------------------------------------------------------------------

def gen_silkfang_sheet() -> None:
    """Layer 1: 丝牙蛇 (Silkfang) — Emerald-striped sinuous serpent with glowing silk gland (256x64, 4 frames)."""
    img = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f in range(4):
        ox = f * 64
        phase = f * (math.pi / 2.0)
        # Coiled body segments
        pts = [
            (ox + 18, 52),
            (ox + 30 + int(math.sin(phase) * 2), 54),
            (ox + 44, 50),
            (ox + 46 + int(math.cos(phase) * 2), 41),
            (ox + 34, 37),
            (ox + 24 + int(math.sin(phase) * 2), 31),
            (ox + 32, 22 + int(math.sin(phase) * 2)),
        ]
        for idx in range(len(pts) - 1):
            x0, y0 = pts[idx]
            x1, y1 = pts[idx + 1]
            col = (56, 158, 86, 255) if idx % 2 == 0 else (38, 118, 68, 255)
            d.line([(x0, y0), (x1, y1)], fill=(20, 44, 26, 255), width=11)
            d.line([(x0, y0), (x1, y1)], fill=col, width=7)
            d.line([(x0, y0 + 2), (x1, y1 + 2)], fill=(214, 226, 134, 255), width=2)
        # Serpent head + glowing white-gold silk fangs
        hx, hy = pts[-1]
        d.ellipse([(hx - 9, hy - 7), (hx + 11, hy + 7)], fill=(68, 178, 96, 255), outline=(22, 48, 28, 255))
        # Amber eyes
        d.rectangle([(hx - 3, hy - 3), (hx - 1, hy - 1)], fill=(255, 214, 62, 255))
        d.rectangle([(hx + 4, hy - 3), (hx + 6, hy - 1)], fill=(255, 214, 62, 255))
        # Fangs & silk thread shimmer
        d.polygon([(hx + 2, hy + 5), (hx + 4, hy + 10), (hx + 5, hy + 5)], fill=(248, 250, 255, 255))
        d.polygon([(hx + 6, hy + 5), (hx + 8, hy + 10), (hx + 9, hy + 5)], fill=(248, 250, 255, 255))
        if f in (1, 2):
            d.line([(hx + 8, hy + 9), (hx + 16, hy + 16)], fill=(235, 252, 255, 200), width=1)
    _save(img, MON_DIR / "silkfang_sheet.png")


def gen_hammerbeak_sheet() -> None:
    """Layer 1: 锤喙鸟 (Hammerbeak) — Sunlit ochre cliff bird with oversized metallic hammer beak (256x64, 4 frames)."""
    img = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f in range(4):
        ox = f * 64
        bob = -2 if f in (1, 2) else 0
        wing_up = -5 if f in (1, 2) else 3
        # Legs
        d.line([(ox + 26, 46), (ox + 24, 58)], fill=(198, 142, 66, 255), width=3)
        d.line([(ox + 36, 46), (ox + 38, 58)], fill=(198, 142, 66, 255), width=3)
        # Plump feathered body
        d.ellipse([(ox + 16, 24 + bob), (ox + 48, 50 + bob)], fill=(196, 128, 72, 255), outline=(56, 32, 18, 255))
        d.ellipse([(ox + 22, 30 + bob), (ox + 44, 48 + bob)], fill=(238, 214, 162, 255))
        # Flapping wing
        d.polygon([
            (ox + 18, 34 + bob),
            (ox + 6, 28 + bob + wing_up),
            (ox + 14, 44 + bob),
        ], fill=(164, 88, 54, 255), outline=(56, 32, 18, 255))
        # Red crest & head
        d.polygon([(ox + 28, 14 + bob), (ox + 35, 8 + bob), (ox + 40, 16 + bob)], fill=(216, 68, 58, 255), outline=(56, 20, 18, 255))
        d.ellipse([(ox + 24, 14 + bob), (ox + 44, 32 + bob)], fill=(208, 138, 78, 255), outline=(56, 32, 18, 255))
        # Iconic heavy hammer-shaped stone/iron beak!
        d.rectangle([(ox + 40, 17 + bob), (ox + 56, 26 + bob)], fill=(142, 152, 168, 255), outline=(36, 40, 52, 255))
        d.rectangle([(ox + 50, 12 + bob), (ox + 58, 30 + bob)], fill=(176, 186, 204, 255), outline=(36, 40, 52, 255))
        # Fierce eye
        d.rectangle([(ox + 34, 20 + bob), (ox + 38, 23 + bob)], fill=(26, 22, 28, 255))
        d.point((ox + 36, 21 + bob), fill=(255, 242, 120, 255))
    _save(img, MON_DIR / "hammerbeak_sheet.png")


def gen_corpse_weeper_sheet() -> None:
    """Layer 2: 泣尸鸟 (Corpse-Weeper) — Eerie deep-violet mimic predator with pale bone mask (256x64, 4 frames)."""
    img = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f in range(4):
        ox = f * 64
        bob = -3 if f in (1, 2) else 1
        flap = -8 if f in (1, 2) else 6
        # Wide dark-violet predatory wings
        d.polygon([(ox + 24, 28 + bob), (ox + 4, 18 + bob + flap), (ox + 8, 38 + bob + flap // 2), (ox + 24, 38 + bob)],
                  fill=(74, 42, 114, 255), outline=(22, 12, 36, 255))
        d.polygon([(ox + 40, 28 + bob), (ox + 60, 18 + bob + flap), (ox + 56, 38 + bob + flap // 2), (ox + 40, 38 + bob)],
                  fill=(74, 42, 114, 255), outline=(22, 12, 36, 255))
        # Slender body & barbed tail plumes
        d.polygon([(ox + 28, 44 + bob), (ox + 32, 60 + bob), (ox + 36, 44 + bob)], fill=(116, 54, 146, 255), outline=(24, 12, 38, 255))
        d.ellipse([(ox + 22, 22 + bob), (ox + 42, 46 + bob)], fill=(96, 52, 138, 255), outline=(24, 12, 38, 255))
        # Eerie pale skull-like face mask + glowing crimson/magenta eyes!
        d.ellipse([(ox + 24, 12 + bob), (ox + 40, 28 + bob)], fill=(228, 222, 236, 255), outline=(32, 18, 46, 255))
        d.polygon([(ox + 29, 25 + bob), (ox + 32, 33 + bob), (ox + 35, 25 + bob)], fill=(186, 176, 198, 255), outline=(32, 18, 46, 255))
        d.rectangle([(ox + 27, 18 + bob), (ox + 30, 21 + bob)], fill=(255, 62, 142, 255))
        d.rectangle([(ox + 34, 18 + bob), (ox + 37, 21 + bob)], fill=(255, 62, 142, 255))
    _save(img, MON_DIR / "corpse_weeper_sheet.png")


def gen_inbyo_sheet() -> None:
    """Layer 2: 暗影茵必幼 (Inbyo Stalker) — Agile twilight forest ambush predator (256x64, 4 frames)."""
    img = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f in range(4):
        ox = f * 64
        crouch = 2 if f in (1, 2) else 0
        # Long agile arms/claws & legs
        d.line([(ox + 20, 36 + crouch), (ox + 12, 56)], fill=(48, 36, 72, 255), width=5)
        d.line([(ox + 44, 36 + crouch), (ox + 52, 56)], fill=(48, 36, 72, 255), width=5)
        d.line([(ox + 26, 44 + crouch), (ox + 24, 58)], fill=(38, 28, 58, 255), width=5)
        d.line([(ox + 38, 44 + crouch), (ox + 40, 58)], fill=(38, 28, 58, 255))
        # Shaggy moss-violet hunched torso
        d.ellipse([(ox + 16, 22 + crouch), (ox + 48, 48 + crouch)], fill=(64, 46, 94, 255), outline=(20, 14, 34, 255))
        d.ellipse([(ox + 20, 20 + crouch), (ox + 44, 36 + crouch)], fill=(46, 98, 92, 255), outline=(18, 34, 38, 255))
        # Head & twin glowing cyan-violet eyes + fangs
        d.ellipse([(ox + 22, 14 + crouch), (ox + 42, 32 + crouch)], fill=(84, 58, 118, 255), outline=(20, 14, 34, 255))
        d.rectangle([(ox + 26, 20 + crouch), (ox + 30, 23 + crouch)], fill=(116, 250, 232, 255))
        d.rectangle([(ox + 34, 20 + crouch), (ox + 38, 23 + crouch)], fill=(116, 250, 232, 255))
        d.line([(ox + 27, 27 + crouch), (ox + 37, 27 + crouch)], fill=(238, 236, 248, 255), width=2)
    _save(img, MON_DIR / "inbyo_sheet.png")


def gen_boss_corpse_sovereign() -> None:
    """Layer 2 Boss: 逆森泣尸巨枭 (Sovereign Corpse-Weeper) — 96x96 per frame, 4 frames (384x96)."""
    img = Image.new("RGBA", (384, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f in range(4):
        ox = f * 96
        bob = -4 if f in (1, 2) else 2
        flap = -10 if f in (1, 2) else 8
        # Glowing violet abyssal aura behind boss
        d.ellipse([(ox + 12, 12 + bob), (ox + 84, 84 + bob)], fill=(124, 54, 214, 52))
        # Colossal crimson-indigo feathered wings
        d.polygon([
            (ox + 34, 38 + bob), (ox + 4, 18 + bob + flap),
            (ox + 8, 52 + bob + flap // 2), (ox + 22, 64 + bob), (ox + 36, 56 + bob)
        ], fill=(82, 36, 126, 255), outline=(22, 10, 38, 255))
        d.polygon([
            (ox + 62, 38 + bob), (ox + 92, 18 + bob + flap),
            (ox + 88, 52 + bob + flap // 2), (ox + 74, 64 + bob), (ox + 60, 56 + bob)
        ], fill=(82, 36, 126, 255), outline=(22, 10, 38, 255))
        # Crimson wingtip accents
        d.polygon([(ox + 6, 20 + bob + flap), (ox + 18, 28 + bob + flap), (ox + 12, 42 + bob + flap // 2)], fill=(196, 48, 108, 255))
        d.polygon([(ox + 90, 20 + bob + flap), (ox + 78, 28 + bob + flap), (ox + 84, 42 + bob + flap // 2)], fill=(196, 48, 108, 255))
        # Tail & talons
        d.polygon([(ox + 40, 68 + bob), (ox + 48, 92 + bob), (ox + 56, 68 + bob)], fill=(116, 48, 152, 255), outline=(22, 10, 38, 255))
        d.ellipse([(ox + 30, 32 + bob), (ox + 66, 72 + bob)], fill=(104, 48, 148, 255), outline=(22, 10, 38, 255))
        # Crowned skull-mask head with triple glowing eyes
        d.polygon([(ox + 34, 18 + bob), (ox + 42, 4 + bob), (ox + 48, 14 + bob), (ox + 54, 4 + bob), (ox + 62, 18 + bob)],
                  fill=(218, 186, 114, 255), outline=(44, 28, 18, 255))
        d.ellipse([(ox + 34, 14 + bob), (ox + 62, 42 + bob)], fill=(238, 232, 246, 255), outline=(34, 18, 48, 255))
        d.polygon([(ox + 43, 36 + bob), (ox + 48, 50 + bob), (ox + 53, 36 + bob)], fill=(176, 166, 196, 255), outline=(34, 18, 48, 255))
        # Fierce glowing magenta eyes + forehead third eye
        d.rectangle([(ox + 39, 25 + bob), (ox + 44, 29 + bob)], fill=(255, 52, 134, 255))
        d.rectangle([(ox + 52, 25 + bob), (ox + 57, 29 + bob)], fill=(255, 52, 134, 255))
        d.ellipse([(ox + 46, 18 + bob), (ox + 50, 22 + bob)], fill=(116, 252, 236, 255))
    _save(img, MON_DIR / "boss_corpse_sovereign.png")


def main() -> None:
    print("=== Generating Made-in-Abyss Layer 1 & Layer 2 Biome Assets ===")
    gen_sunlit_grass()
    gen_canyon_cliff()
    gen_waterfall_water()
    gen_inverted_moss()
    gen_inverted_bark()
    gen_windmill_prop()
    gen_giant_mushroom()
    gen_hanging_foliage()
    gen_relic_beacon_sheet()
    gen_watcher_npc()
    gen_silkfang_sheet()
    gen_hammerbeak_sheet()
    gen_corpse_weeper_sheet()
    gen_inbyo_sheet()
    gen_boss_corpse_sovereign()
    print("=== All Layer 1 & Layer 2 assets generated ===")


if __name__ == "__main__":
    main()
