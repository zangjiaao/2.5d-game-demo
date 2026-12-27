#!/usr/bin/env python3
"""Slice, chroma-key, and foot-align Milestone B Chibi HD-2D cast sprite sheets for Godot 4.8."""
from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "tools" / "nb3_work" / "tapnow_m9"
CHAR_DIR = ROOT / "assets" / "sprites" / "characters"
PROP_DIR = ROOT / "assets" / "sprites" / "props"
PORTRAIT_DIR = ROOT / "assets" / "art" / "portraits"
CONCEPT_DIR = ROOT / "docs" / "design" / "concepts"


def chroma_key_magenta(img: Image.Image) -> Image.Image:
    """Cleanly remove solid #FF00FF magenta backgrounds + soft magenta fringe."""
    arr = np.array(img.convert("RGBA"), dtype=np.int16)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    mag = np.minimum(r, b) - g
    hard = (mag > 65) & (r > 125) & (b > 125)
    arr[hard, 3] = 0
    soft = (~hard) & (mag > 32) & (r > 115) & (b > 115) & (g < 120)
    arr[soft, 3] = 0
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def fit_frame(cell: Image.Image, target_w: int = 64, target_h: int = 64, foot_margin: int = 6, max_h_frac: float = 0.86) -> Image.Image:
    clean = chroma_key_magenta(cell)
    arr = np.array(clean)
    arr[:2, :, 3] = 0
    arr[-2:, :, 3] = 0
    arr[:, :2, 3] = 0
    arr[:, -2:, 3] = 0
    clean = Image.fromarray(arr, "RGBA")
    bbox = clean.getbbox()
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    if bbox is None:
        return canvas
    crop = clean.crop(bbox)
    max_w = target_w - 6
    max_h = int(target_h * max_h_frac) - foot_margin
    scale = min(max_w / float(max(1, crop.width)), max_h / float(max(1, crop.height)))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.NEAREST)
    px = (target_w - nw) // 2
    py = max(0, target_h - foot_margin - nh)
    canvas.paste(resized, (px, py), resized)
    return canvas


def bake_4x4_to_8x4_walk(src_path: Path, out_path: Path, mirror_east_to_west: bool = True) -> None:
    src = Image.open(src_path).convert("RGBA")
    cw = src.width // 4
    ch = src.height // 4
    sheet = Image.new("RGBA", (64 * 8, 64 * 4), (0, 0, 0, 0))
    rows: list[list[Image.Image]] = []
    for r in range(4):
        row_frames: list[Image.Image] = []
        for c in range(4):
            cell = src.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            row_frames.append(fit_frame(cell, 64, 64, foot_margin=6, max_h_frac=0.90))
        rows.append(row_frames)
    if mirror_east_to_west:
        # Row 1 = East (Right), mirror horizontally -> clean Row 3 = West (Left)
        rows[3] = [fr.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for fr in rows[1]]
    for r in range(4):
        for c8 in range(8):
            fr = rows[r][c8 // 2]
            sheet.paste(fr, (c8 * 64, r * 64), fr)
    sheet.save(out_path, format="PNG")
    print(f"  Baked 8x4 walk sheet: {out_path.relative_to(ROOT)} ({sheet.size[0]}x{sheet.size[1]})")


def bake_1x4_to_8x1_idle(src_path: Path, out_path: Path, max_h_frac: float = 0.88) -> None:
    src = Image.open(src_path).convert("RGBA")
    cw = src.width // 4
    sheet = Image.new("RGBA", (64 * 8, 64), (0, 0, 0, 0))
    frames = [fit_frame(src.crop((c * cw, 0, (c + 1) * cw, src.height)), 64, 64, foot_margin=6, max_h_frac=max_h_frac) for c in range(4)]
    # Smooth gentle breathing ping-pong across 8 frames
    order = [0, 0, 1, 2, 3, 2, 1, 0]
    for i, idx in enumerate(order):
        sheet.paste(frames[idx], (i * 64, 0), frames[idx])
    sheet.save(out_path, format="PNG")
    print(f"  Baked 8x1 idle sheet: {out_path.relative_to(ROOT)} ({sheet.size[0]}x{sheet.size[1]})")


def bake_single_sprite(src_path: Path, out_path: Path, size: int = 64, foot_margin: int = 6) -> None:
    src = Image.open(src_path).convert("RGBA")
    out = fit_frame(src, size, size, foot_margin=foot_margin, max_h_frac=0.86)
    out.save(out_path, format="PNG")
    print(f"  Baked single sprite: {out_path.relative_to(ROOT)} ({size}x{size})")


def main() -> None:
    print("=== Baking Milestone B Chibi HD-2D Cast Sprites & Updated Portraits ===")
    # 1. Refresh Lino warm amber-gold eyes portrait & sync legacy fallback portrait keys
    lino_raw = CONCEPT_DIR / "portrait_lino_raw.png"
    if lino_raw.exists():
        img = Image.open(lino_raw).convert("RGBA").resize((256, 256), Image.Resampling.LANCZOS)
        img.save(PORTRAIT_DIR / "portrait_lino.png", format="PNG")
        img.save(PORTRAIT_DIR / "portrait_hero.png", format="PNG")
        print("  Updated portrait_lino.png & portrait_hero.png (warm amber-gold eyes!)")
    noa_raw = CONCEPT_DIR / "portrait_noa_raw.png"
    if noa_raw.exists():
        img = Image.open(noa_raw).convert("RGBA").resize((256, 256), Image.Resampling.LANCZOS)
        img.save(PORTRAIT_DIR / "portrait_noa.png", format="PNG")
        img.save(PORTRAIT_DIR / "portrait_eira.png", format="PNG")
        print("  Synced portrait_noa.png & portrait_eira.png")

    # 2. Protagonist 4-direction Chibi Walk Sheets
    bake_4x4_to_8x4_walk(RAW_DIR / "lino_walk_4x4.png", CHAR_DIR / "hero_walk.png", mirror_east_to_west=True)
    bake_4x4_to_8x4_walk(RAW_DIR / "noa_walk_4x4.png", CHAR_DIR / "eira_walk.png", mirror_east_to_west=True)

    # 3. Orphanage & Town Cast Chibi Idle Sheets
    bake_1x4_to_8x1_idle(RAW_DIR / "toby_idle_1x4.png", CHAR_DIR / "friend_a_idle.png", max_h_frac=0.88)
    bake_1x4_to_8x1_idle(RAW_DIR / "mila_idle_1x4.png", CHAR_DIR / "friend_b_idle.png", max_h_frac=0.88)
    bake_1x4_to_8x1_idle(RAW_DIR / "edwin_idle_1x4.png", CHAR_DIR / "elder_idle.png", max_h_frac=0.92)
    bake_1x4_to_8x1_idle(RAW_DIR / "bark_idle_1x4.png", CHAR_DIR / "npc_bark.png", max_h_frac=0.94)

    # 4. Unconscious Sleeping Noa (recharging in Orphanage/Workshop)
    bake_single_sprite(RAW_DIR / "noa_sleeping.png", PROP_DIR / "eira_sleeping.png", size=64, foot_margin=8)
    print("=== All Milestone B Chibi Sprites Baked Successfully ===")


if __name__ == "__main__":
    main()
