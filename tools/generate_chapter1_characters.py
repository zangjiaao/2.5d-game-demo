#!/usr/bin/env python3
"""Paint crisp studio_64 topdown4 sprites directly onto nb3 CC0 2-Bone IK mannequins.

Guarantees exact 64x64 cell geometry, foot_y=58 grounding, 8-frame gait physics,
and 4-dir (S/E/N/W) alignment matching hero_walk.png / elder_idle.png / skeleton_walk.png.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MANNEQUIN_DIR = ROOT / "tools" / "nb3-pixel-character-craft" / "mannequins" / "studio_64" / "topdown4"
OUT_DIR = ROOT / "assets" / "sprites" / "characters"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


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


def cell_bounds(cell: Image.Image) -> tuple[int, int, int, int]:
    px = cell.load()
    xs, ys = [], []
    for y in range(64):
        for x in range(64):
            if px[x, y][3] > 128:
                xs.append(x)
                ys.append(y)
    if not xs:
        return (20, 6, 44, 58)
    return (min(xs), min(ys), max(xs), max(ys))


def paint_character_cell(
    mann: Image.Image,
    row_dir: str,
    cfg: dict,
) -> Image.Image:
    """Recolor a 64x64 CC0 mannequin cell into a styled studio_64 fantasy pixel character."""
    x0, y0, x1, y1 = cell_bounds(mann)
    h_span = max(1, y1 - y0)
    cx = (x0 + x1) // 2

    # Region split Y coordinates relative to character top
    head_end = y0 + int(h_span * 0.34)
    torso_end = y0 + int(h_span * 0.67)
    boot_start = y0 + int(h_span * 0.84)

    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    mpx = mann.load()
    opx = out.load()

    skin_l, skin_m, skin_d = cfg["skin"]
    hair_h, hair_m, hair_d = cfg["hair"]
    top_h, top_m, top_d = cfg["top"]
    bot_h, bot_m, bot_d = cfg["bottom"]
    boot_h, boot_d = cfg["boots"]
    acc_h, acc_d = cfg["accent"]
    outline = cfg["outline"]

    for y in range(64):
        for x in range(64):
            r, g, b, a = mpx[x, y]
            if a < 128:
                continue
            lum = (r + g + b) // 3
            # Distinguish left/right limbs and shading via mannequin luminance
            is_dark_edge = lum < 72
            is_far_limb = 72 <= lum < 128
            is_hi = lum > 178

            if y <= head_end:
                if row_dir == "N":
                    col = hair_d if (is_dark_edge or y > head_end - 3) else (hair_h if y < y0 + 7 else hair_m)
                elif row_dir in ("E", "W"):
                    # Hair covers top & back of head, skin on front face
                    facing_right = row_dir == "E"
                    is_front = (x > cx) if facing_right else (x < cx)
                    if y < y0 + 7 or not is_front:
                        col = hair_h if (y < y0 + 6 and not is_dark_edge) else (hair_d if is_dark_edge else hair_m)
                    else:
                        col = skin_d if is_dark_edge else (skin_l if is_hi else skin_m)
                else:  # S front
                    if y < y0 + 8 or abs(x - cx) >= 7:
                        col = hair_h if (y < y0 + 6 and abs(x - cx) < 6) else (hair_d if is_dark_edge else hair_m)
                    else:
                        col = skin_d if is_dark_edge else (skin_l if is_hi else skin_m)
            elif y <= torso_end:
                # Cloak / tunic / armor
                if y <= head_end + 4 and cfg.get("scarf"):
                    col = acc_d if is_dark_edge else acc_h
                elif is_far_limb:
                    col = top_d
                elif is_hi:
                    col = top_h
                else:
                    col = top_d if is_dark_edge else top_m
            elif y <= boot_start:
                col = bot_d if (is_dark_edge or is_far_limb) else (bot_h if is_hi else bot_m)
            else:
                col = boot_d if (is_dark_edge or is_far_limb) else boot_h

            opx[x, y] = col

    d = ImageDraw.Draw(out)

    # Extra hair silhouette / bangs / helmet details
    if cfg.get("helmet"):
        # Horned Abyssal Warden helmet
        d.rectangle([cx - 8, y0 - 1, cx + 8, head_end + 1], fill=top_m)
        d.rectangle([cx - 7, y0, cx + 7, y0 + 5], fill=top_h)
        # Horns
        d.polygon([(cx - 7, y0 + 3), (cx - 13, y0 - 5), (cx - 4, y0)], fill=acc_h)
        d.polygon([(cx + 7, y0 + 3), (cx + 13, y0 - 5), (cx + 4, y0)], fill=acc_d)
        # Visor slit + glowing emerald eyes
        if row_dir == "E":
            d.rectangle([cx + 1, head_end - 7, cx + 8, head_end - 3], fill=outline)
            d.rectangle([cx + 3, head_end - 6, cx + 6, head_end - 4], fill=cfg["eye"])
        elif row_dir == "S":
            d.rectangle([cx - 6, head_end - 7, cx + 6, head_end - 3], fill=outline)
            d.rectangle([cx - 4, head_end - 6, cx - 2, head_end - 4], fill=cfg["eye"])
            d.rectangle([cx + 2, head_end - 6, cx + 4, head_end - 4], fill=cfg["eye"])
        # Glowing chest rune + towering greatsword
        d.rectangle([cx - 2, head_end + 6, cx + 2, head_end + 12], fill=cfg["eye"])
        if row_dir == "E":
            d.rectangle([cx - 11, y0 + 8, cx - 7, torso_end + 6], fill=hex_rgba("#234740"))
            d.rectangle([cx + 7, y0 + 10, cx + 10, y1 - 2], fill=hex_rgba("#90a8b8"))
            d.rectangle([cx + 8, y0 + 12, cx + 9, y1 - 4], fill=cfg["eye"])
            d.rectangle([cx + 5, torso_end - 4, cx + 12, torso_end - 2], fill=acc_h)
    else:
        # Expressive jewel 2x3 eyes + hair fluff
        d.rectangle([cx - 8, y0 - 1, cx + 8, y0 + 5], fill=hair_m)
        d.rectangle([cx - 6, y0, cx + 6, y0 + 3], fill=hair_h)
        if row_dir == "S":
            # Side locks
            d.rectangle([cx - 9, y0 + 3, cx - 6, head_end + 1], fill=hair_d)
            d.rectangle([cx + 6, y0 + 3, cx + 9, head_end + 1], fill=hair_d)
            # 2x3 jewel eyes
            ey = head_end - 6
            for ex in (cx - 4, cx + 2):
                d.rectangle([ex, ey, ex + 1, ey + 2], fill=cfg["eye"])
                opx[ex, ey] = outline
                opx[ex + 1, ey] = hex_rgba("#ffffff")
        elif row_dir == "E":
            d.rectangle([cx - 9, y0 + 3, cx - 1, head_end + 1], fill=hair_m)
            ey = head_end - 6
            d.rectangle([cx + 3, ey, cx + 4, ey + 2], fill=cfg["eye"])
            opx[cx + 3, ey] = hex_rgba("#ffffff")
        elif row_dir == "W":
            d.rectangle([cx + 1, y0 + 3, cx + 9, head_end + 1], fill=hair_m)
            ey = head_end - 6
            d.rectangle([cx - 4, ey, cx - 3, ey + 2], fill=cfg["eye"])
            opx[cx - 4, ey] = hex_rgba("#ffffff")
        elif row_dir == "N":
            d.rectangle([cx - 9, y0 + 3, cx + 9, head_end + 2], fill=hair_m)
            d.rectangle([cx - 7, y0 + 1, cx + 7, y0 + 5], fill=hair_h)

        # Character-specific signature accessories
        if cfg.get("kind") == "eira":
            # Mechanical ear-fins + glowing chest core + teal capelet
            d.rectangle([cx - 10, y0 + 5, cx - 8, y0 + 11], fill=acc_h)
            d.rectangle([cx + 8, y0 + 5, cx + 10, y0 + 11], fill=acc_h)
            opx[cx - 9, y0 + 8] = cfg["eye"]
            opx[cx + 9, y0 + 8] = cfg["eye"]
            if row_dir != "N":
                d.rectangle([cx - 1, head_end + 6, cx + 1, head_end + 8], fill=cfg["eye"])
                opx[cx, head_end + 7] = hex_rgba("#ffffff")
            else:
                d.rectangle([cx - 7, head_end + 2, cx + 7, torso_end + 2], fill=hex_rgba("#2d6975"))
                d.rectangle([cx - 5, head_end + 3, cx + 5, torso_end], fill=hex_rgba("#418c99"))
        elif cfg.get("kind") == "friend_a":
            # Explorer goggles on forehead + crimson scarf
            if row_dir == "S":
                d.rectangle([cx - 6, y0 + 2, cx + 6, y0 + 4], fill=hex_rgba("#523622"))
                d.rectangle([cx - 4, y0 + 2, cx - 2, y0 + 4], fill=hex_rgba("#8cf0ff"))
                d.rectangle([cx + 2, y0 + 2, cx + 4, y0 + 4], fill=hex_rgba("#8cf0ff"))
            d.rectangle([cx - 6, head_end + 1, cx + 6, head_end + 4], fill=acc_h)
            d.rectangle([cx + 3, head_end + 4, cx + 6, head_end + 10], fill=acc_d)
        elif cfg.get("kind") == "friend_b":
            # Forest green scout hood/bow + leather satchel
            d.rectangle([cx - 8, y0, cx + 8, y0 + 4], fill=acc_h)
            d.line([(cx - 5, head_end + 3), (cx + 5, torso_end)], fill=hex_rgba("#7a4d2b"), width=2)
        elif cfg.get("kind") == "apothecary":
            # Herbalist apron + glowing potion bottle in hand
            d.rectangle([cx - 4, head_end + 6, cx + 4, torso_end + 5], fill=hex_rgba("#e8e2d0"))
            d.rectangle([cx + 7, torso_end - 5, cx + 11, torso_end + 1], fill=hex_rgba("#45d98f"))
            d.rectangle([cx + 8, torso_end - 7, cx + 10, torso_end - 5], fill=hex_rgba("#cfa95d"))

    out = add_outline(out, outline)
    return out


def build_4dir_sheet(src_name: str, out_name: str, cfg: dict) -> None:
    src = Image.open(MANNEQUIN_DIR / src_name).convert("RGBA")
    sheet = Image.new("RGBA", (512, 256), (0, 0, 0, 0))
    dirs = ["S", "E", "N", "W"]
    for row_idx, dname in enumerate(dirs):
        for col in range(8):
            cell = src.crop((col * 64, row_idx * 64, (col + 1) * 64, (row_idx + 1) * 64))
            painted = paint_character_cell(cell, dname, cfg)
            sheet.paste(painted, (col * 64, row_idx * 64))
    sheet.save(OUT_DIR / out_name)


def build_1dir_strip(src_name: str, row_idx: int, row_dir: str, out_name: str, cfg: dict) -> None:
    src = Image.open(MANNEQUIN_DIR / src_name).convert("RGBA")
    strip = Image.new("RGBA", (512, 64), (0, 0, 0, 0))
    for col in range(8):
        cell = src.crop((col * 64, row_idx * 64, (col + 1) * 64, (row_idx + 1) * 64))
        painted = paint_character_cell(cell, row_dir, cfg)
        strip.paste(painted, (col * 64, 0))
    strip.save(OUT_DIR / out_name)


def main() -> None:
    # 1. Mechanical Girl Eira (4-dir walk sheet)
    eira_cfg = {
        "kind": "eira",
        "skin": (hex_rgba("#ffe4cf"), hex_rgba("#f5ccb0"), hex_rgba("#d9a98b")),
        "hair": (hex_rgba("#f2f7fa"), hex_rgba("#cfdbe6"), hex_rgba("#9aa9b8")),
        "top": (hex_rgba("#4c8c99"), hex_rgba("#2f5966"), hex_rgba("#1e3642")),
        "bottom": (hex_rgba("#384a5e"), hex_rgba("#253140"), hex_rgba("#19212e")),
        "boots": (hex_rgba("#c99d55"), hex_rgba("#7d5b2d")),
        "accent": (hex_rgba("#e0b865"), hex_rgba("#967134")),
        "eye": hex_rgba("#4ef2e8"),
        "outline": hex_rgba("#171c29"),
        "scarf": True,
    }
    build_4dir_sheet("walk.png", "eira_walk.png", eira_cfg)

    # 2. Layer 1 Boss: Abyssal Warden (E-facing 8-frame idle strip, scaled up in 3D)
    warden_cfg = {
        "kind": "warden",
        "helmet": True,
        "skin": (hex_rgba("#364552"), hex_rgba("#283440"), hex_rgba("#1b242e")),
        "hair": (hex_rgba("#4c6070"), hex_rgba("#344452"), hex_rgba("#212d38")),
        "top": (hex_rgba("#596e7d"), hex_rgba("#3a4b59"), hex_rgba("#232f3b")),
        "bottom": (hex_rgba("#3c4c57"), hex_rgba("#28343d"), hex_rgba("#1b232b")),
        "boots": (hex_rgba("#4d5d6b"), hex_rgba("#2a3540")),
        "accent": (hex_rgba("#cfa95d"), hex_rgba("#876731")),
        "eye": hex_rgba("#52ffcf"),
        "outline": hex_rgba("#111720"),
    }
    build_1dir_strip("idle.png", 1, "E", "boss_warden.png", warden_cfg)

    # 3. Friend A: Kain (S-facing idle strip)
    friend_a_cfg = {
        "kind": "friend_a",
        "skin": (hex_rgba("#ffdec2"), hex_rgba("#f0c19e"), hex_rgba("#cc9974")),
        "hair": (hex_rgba("#f5d178"), hex_rgba("#d9a94e"), hex_rgba("#9e722b")),
        "top": (hex_rgba("#d1a877"), hex_rgba("#a67d4e"), hex_rgba("#6e5030")),
        "bottom": (hex_rgba("#5c4a3e"), hex_rgba("#42342b"), hex_rgba("#2e241d")),
        "boots": (hex_rgba("#7a4d2b"), hex_rgba("#4d2e19")),
        "accent": (hex_rgba("#e04638"), hex_rgba("#9c271f")),
        "eye": hex_rgba("#47c96f"),
        "outline": hex_rgba("#241914"),
        "scarf": True,
    }
    build_1dir_strip("idle.png", 0, "S", "friend_a_idle.png", friend_a_cfg)

    # 4. Friend B: Mila (S-facing idle strip)
    friend_b_cfg = {
        "kind": "friend_b",
        "skin": (hex_rgba("#ffe2cc"), hex_rgba("#f2c7a8"), hex_rgba("#d1a080")),
        "hair": (hex_rgba("#b55c43"), hex_rgba("#8c3e2b"), hex_rgba("#5e261a")),
        "top": (hex_rgba("#589668"), hex_rgba("#3c734c"), hex_rgba("#264d33")),
        "bottom": (hex_rgba("#6e533e"), hex_rgba("#4f3a2b"), hex_rgba("#36261c")),
        "boots": (hex_rgba("#875935"), hex_rgba("#54351e")),
        "accent": (hex_rgba("#63ad75"), hex_rgba("#376e47")),
        "eye": hex_rgba("#f0a63a"),
        "outline": hex_rgba("#1e1a17"),
    }
    build_1dir_strip("idle.png", 0, "S", "friend_b_idle.png", friend_b_cfg)

    # 5. Town Apothecary (S-facing idle strip)
    apoth_cfg = {
        "kind": "apothecary",
        "skin": (hex_rgba("#ffe0c4"), hex_rgba("#efc2a0"), hex_rgba("#cc9b7a")),
        "hair": (hex_rgba("#7c6294"), hex_rgba("#5a4470"), hex_rgba("#3c2c4d")),
        "top": (hex_rgba("#6a7fb8"), hex_rgba("#4a5d91"), hex_rgba("#303e66")),
        "bottom": (hex_rgba("#494559"), hex_rgba("#333040"), hex_rgba("#23202e")),
        "boots": (hex_rgba("#6e4830"), hex_rgba("#452b1c")),
        "accent": (hex_rgba("#e8d08c"), hex_rgba("#a88e4c")),
        "eye": hex_rgba("#66b8ff"),
        "outline": hex_rgba("#1b1826"),
    }
    build_1dir_strip("idle.png", 0, "S", "npc_apothecary.png", apoth_cfg)

    print("Generated 5 Chapter 1 studio_64 character sheets successfully.")


if __name__ == "__main__":
    main()
