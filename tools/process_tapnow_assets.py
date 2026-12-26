#!/usr/bin/env python3
"""Extract & assemble TapNow HD-2D pixel sprite sheets (clean magenta chroma-key + frame centering)."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path
from PIL import Image
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "tools" / "nb3_work" / "tapnow_raw"
NB3_TOOLS = ROOT / "tools" / "nb3-pixel-character-craft" / "tools"
CHAR_DIR = ROOT / "assets" / "sprites" / "characters"
MON_DIR = ROOT / "assets" / "sprites" / "monsters"
PROP_DIR = ROOT / "assets" / "sprites" / "props"


def remove_magenta(img: Image.Image) -> Image.Image:
    """Clean chroma-key removal for solid #FF00FF magenta backgrounds + edge defringing."""
    arr = np.array(img.convert("RGBA"), dtype=np.int16)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    # Primary magenta background mask (high R, high B, low G)
    mag_score = np.minimum(r, b) - g
    bg_mask = (mag_score > 70) & (r > 130) & (b > 130)
    # Also strip pure black 1px grid divider lines near cell borders if present
    arr[bg_mask, 3] = 0
    # Soft defringe pixels adjacent to magenta (reduce purple tint on semi-magenta boundary pixels)
    soft_mag = (~bg_mask) & (mag_score > 38) & (r > 120) & (b > 120) & (g < 110)
    arr[soft_mag, 3] = 0
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def extract_grid_cells(
    src_path: Path,
    cols: int,
    rows: int,
    cell_w: int,
    cell_h: int,
    foot_margin: int = 4,
    strip_border_px: int = 4,
    center_vertical: bool = False,
) -> list[Image.Image]:
    """Slice a cols x rows sprite sheet, remove magenta, crop each sprite cleanly, and place into cell_w x cell_h."""
    img = Image.open(src_path).convert("RGBA")
    w, h = img.size
    cw = w / float(cols)
    ch = h / float(rows)

    frames: list[Image.Image] = []
    # First pass: crop each cell cleanly & measure median height so scale is 100% consistent across all frames!
    raw_crops: list[Image.Image] = []
    for r in range(rows):
        for c in range(cols):
            x0 = int(round(c * cw)) + strip_border_px
            y0 = int(round(r * ch)) + strip_border_px
            x1 = int(round((c + 1) * cw)) - strip_border_px
            y1 = int(round((r + 1) * ch)) - strip_border_px
            sub = remove_magenta(img.crop((x0, y0, x1, y1)))
            # Strip stray 1px grid border lines if any remain on edges
            arr = np.array(sub)
            arr[:2, :, 3] = 0
            arr[-2:, :, 3] = 0
            arr[:, :2, 3] = 0
            arr[:, -2:, 3] = 0
            sub = Image.fromarray(arr, "RGBA")
            bbox = sub.getbbox()
            if bbox is None:
                raw_crops.append(Image.new("RGBA", (1, 1), (0, 0, 0, 0)))
            else:
                raw_crops.append(sub.crop(bbox))

    max_h = max(c.height for c in raw_crops)
    max_w = max(c.width for c in raw_crops)
    target_h = cell_h - foot_margin - 4
    target_w = cell_w - 4
    scale = min(target_h / float(max(1, max_h)), target_w / float(max(1, max_w)))

    for crop in raw_crops:
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        resized = crop.resize((nw, nh), Image.Resampling.NEAREST)
        canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        px = (cell_w - nw) // 2
        if center_vertical:
            py = (cell_h - nh) // 2
        else:
            py = cell_h - foot_margin - nh
        canvas.paste(resized, (px, max(0, py)), resized)
        frames.append(canvas)
    return frames


def save_strip(frames: list[Image.Image], out_path: Path) -> None:
    cw, ch = frames[0].size
    sheet = Image.new("RGBA", (cw * len(frames), ch), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * cw, 0), fr)
    sheet.save(out_path, format="PNG")
    print(f"  Saved strip: {out_path.relative_to(ROOT)} ({sheet.size[0]}x{sheet.size[1]})")


def build_eira_walk() -> None:
    s_frames = extract_grid_cells(RAW / "eira_S_2x4.png", 4, 2, 64, 64, foot_margin=5, strip_border_px=6)
    e_frames = extract_grid_cells(RAW / "eira_E_2x4.png", 4, 2, 64, 64, foot_margin=5, strip_border_px=6)
    n_frames = extract_grid_cells(RAW / "eira_N_2x4.png", 4, 2, 64, 64, foot_margin=5, strip_border_px=6)
    w_frames = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in e_frames]

    # Row order matches PlayerController / CompanionFollower: 0=S, 1=E, 2=N, 3=W!
    sheet = Image.new("RGBA", (64 * 8, 64 * 4), (0, 0, 0, 0))
    for row_idx, row_frames in enumerate([s_frames, e_frames, n_frames, w_frames]):
        for col_idx, fr in enumerate(row_frames):
            sheet.paste(fr, (col_idx * 64, row_idx * 64), fr)
    out = CHAR_DIR / "eira_walk.png"
    sheet.save(out, format="PNG")
    print(f"  Saved 4-dir sheet: {out.relative_to(ROOT)} ({sheet.size[0]}x{sheet.size[1]})")


def build_boss_warden() -> None:
    frames = extract_grid_cells(RAW / "boss_warden_2x4.png", 4, 2, 64, 64, foot_margin=4, strip_border_px=6)
    save_strip(frames, CHAR_DIR / "boss_warden.png")


def build_watcher_npc() -> None:
    frames = extract_grid_cells(RAW / "watcher_S_2x4.png", 4, 2, 64, 64, foot_margin=5, strip_border_px=8)
    save_strip(frames, CHAR_DIR / "npc_watcher.png")


def build_boss_sovereign() -> None:
    frames = extract_grid_cells(RAW / "boss_sovereign_1x4.png", 4, 1, 96, 96, foot_margin=4, strip_border_px=4, center_vertical=True)
    save_strip(frames, MON_DIR / "boss_corpse_sovereign.png")


def build_all_town_npcs() -> None:
    npc_jobs = [
        ("npc_blacksmith_2x4.png", CHAR_DIR / "npc_blacksmith.png"),
        ("npc_apothecary_2x4.png", CHAR_DIR / "npc_apothecary.png"),
        ("npc_guild_2x4.png", CHAR_DIR / "npc_guild.png"),
        ("npc_villager_2x4.png", CHAR_DIR / "npc_villager.png"),
        ("friend_a_2x4.png", CHAR_DIR / "friend_a_idle.png"),
        ("friend_b_2x4.png", CHAR_DIR / "friend_b_idle.png"),
    ]
    for raw_name, out_path in npc_jobs:
        raw_p = RAW / raw_name
        if raw_p.exists():
            frames = extract_grid_cells(raw_p, 4, 2, 64, 64, foot_margin=5, strip_border_px=8)
            save_strip(frames, out_path)

    # Sleeping Eira (single crisp 64x64 prop sprite)
    sleep_raw = RAW / "eira_sleeping_1x1.png"
    if sleep_raw.exists():
        frames = extract_grid_cells(sleep_raw, 1, 1, 64, 64, foot_margin=6, strip_border_px=8, center_vertical=True)
        frames[0].save(PROP_DIR / "eira_sleeping.png", format="PNG")
        print(f"  Saved prop: {(PROP_DIR / 'eira_sleeping.png').relative_to(ROOT)} (64x64)")


def build_all_monsters() -> None:
    mon_jobs = [
        ("mon_slime_1x4.png", MON_DIR / "slime_sheet.png", 4, 1, 64, 64, False),
        ("mon_abyss_beast_1x4.png", MON_DIR / "abyss_beast_sheet.png", 4, 2, 96, 96, False),
        ("mon_silkfang_1x4.png", MON_DIR / "silkfang_sheet.png", 4, 1, 64, 64, False),
        ("mon_hammerbeak_1x4.png", MON_DIR / "hammerbeak_sheet.png", 4, 1, 64, 64, False),
        ("mon_corpse_weeper_1x4.png", MON_DIR / "corpse_weeper_sheet.png", 4, 1, 64, 64, True),
        ("mon_inbyo_1x4.png", MON_DIR / "inbyo_sheet.png", 4, 1, 64, 64, False),
    ]
    for raw_name, out_path, cols, rows, cw, ch, cvert in mon_jobs:
        raw_p = RAW / raw_name
        if raw_p.exists():
            frames = extract_grid_cells(raw_p, cols, rows, cw, ch, foot_margin=4, strip_border_px=4, center_vertical=cvert)
            save_strip(frames[:4], out_path)


def main() -> None:
    print("=== Processing TapNow HD-2D Pixel Sprite Sheets ===")
    build_eira_walk()
    build_boss_warden()
    build_watcher_npc()
    build_boss_sovereign()
    build_all_town_npcs()
    build_all_monsters()
    print("=== Done ===")


if __name__ == "__main__":
    main()
