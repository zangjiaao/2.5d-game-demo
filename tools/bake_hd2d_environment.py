#!/usr/bin/env python3
"""Bake TapNow HD-2D environment tiles into seamless 256x256 pixel textures + PBR Normal/Roughness maps, and cleanly chroma-key all world props."""
from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW_ENV = ROOT / "tools" / "nb3_work" / "tapnow_env"
TEX_DIR = ROOT / "assets" / "textures"
PROP_DIR = ROOT / "assets" / "sprites" / "props"


def make_seamless_tile(img: Image.Image, size: int = 256, blend_frac: float = 0.14) -> Image.Image:
    """Create a 100% seamless tile via toroidal half-shift feathered crossfade while preserving crisp detail."""
    base = img.convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32)

    # Half-shifted version wraps the original outer edges into the center where we smoothly blend them away
    shifted = np.roll(np.roll(arr, size // 2, axis=0), size // 2, axis=1)

    # Smooth diamond/radial mask that is 1.0 in center and 0.0 near borders of the shifted tile
    y = np.linspace(-1.0, 1.0, size, dtype=np.float32)[:, None]
    x = np.linspace(-1.0, 1.0, size, dtype=np.float32)[None, :]
    edge_dist = np.maximum(np.abs(x), np.abs(y))
    # Transition band near the outer border (1 - blend_frac .. 1.0)
    t = np.clip((edge_dist - (1.0 - blend_frac * 2.0)) / max(1e-4, blend_frac * 2.0), 0.0, 1.0)
    # Smoothstep
    w_shifted = t * t * (3.0 - 2.0 * t)
    blended = arr * (1.0 - w_shifted[:, :, None]) + shifted * w_shifted[:, :, None]
    return Image.fromarray(np.clip(blended, 0, 255).astype(np.uint8), "RGB")


def bake_normal_and_roughness(rgb_img: Image.Image, normal_strength: float = 2.4, base_rough: float = 0.86, is_water: bool = False) -> tuple[Image.Image, Image.Image]:
    """Generate tangent-space PBR Normal Map (OpenGL +Y up for Godot 4) and micro-detail Roughness Map."""
    arr = np.asarray(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    # Height estimate from luminance
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]

    # Periodic wrap Sobel gradients so normal map is ALSO 100% seamless!
    p = np.pad(lum, 1, mode="wrap")
    gx = (
        -p[:-2, :-2] + p[:-2, 2:]
        - 2.0 * p[1:-1, :-2] + 2.0 * p[1:-1, 2:]
        - p[2:, :-2] + p[2:, 2:]
    ) * 0.25
    gy = (
        -p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:]
        + p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:]
    ) * 0.25

    nx = -gx * normal_strength
    ny = -gy * normal_strength
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= norm
    ny /= norm
    nz /= norm

    nmap = np.stack([(nx * 0.5 + 0.5) * 255.0, (ny * 0.5 + 0.5) * 255.0, (nz * 0.5 + 0.5) * 255.0], axis=-1)
    normal_img = Image.fromarray(np.clip(nmap, 0, 255).astype(np.uint8), "RGB")

    # Roughness: dark cracks/crevices rougher, raised highlights slightly smoother; water glossy
    if is_water:
        rough = np.clip(0.28 - (lum - 0.5) * 0.16, 0.12, 0.45)
    else:
        rough = np.clip(base_rough - (lum - 0.5) * 0.22, 0.52, 0.98)
    rough_img = Image.fromarray(np.clip(rough * 255.0, 0, 255).astype(np.uint8), "L")
    return normal_img, rough_img


def remove_magenta_prop(img: Image.Image) -> Image.Image:
    """Clean chroma-key removal for solid #FF00FF magenta backgrounds + magenta edge defringing."""
    arr = np.array(img.convert("RGBA"), dtype=np.int16)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    mag_score = np.minimum(r, b) - g
    bg_mask = (mag_score > 65) & (r > 125) & (b > 125)
    arr[bg_mask, 3] = 0
    soft_mag = (~bg_mask) & (mag_score > 34) & (r > 115) & (b > 115) & (g < 115)
    arr[soft_mag, 3] = 0
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def save_clean_prop(src: Image.Image, out_path: Path, out_w: int, out_h: int, foot_margin: int = 4, top_align: bool = False) -> None:
    clean = remove_magenta_prop(src)
    # Strip any 2px outer border noise
    arr = np.array(clean)
    arr[:3, :, 3] = 0
    arr[-3:, :, 3] = 0
    arr[:, :3, 3] = 0
    arr[:, -3:, 3] = 0
    clean = Image.fromarray(arr, "RGBA")
    bbox = clean.getbbox()
    if bbox is None:
        return
    crop = clean.crop(bbox)
    scale = min((out_w - 6) / float(max(1, crop.width)), (out_h - foot_margin - 4) / float(max(1, crop.height)))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
    px = (out_w - nw) // 2
    py = 2 if top_align else max(0, out_h - foot_margin - nh)
    canvas.paste(resized, (px, py), resized)
    canvas.save(out_path, format="PNG")
    print(f"  Baked prop: {out_path.relative_to(ROOT)} ({out_w}x{out_h})")


def main() -> None:
    print("=== Baking Commercial HD-2D Seamless Textures + PBR Normal/Roughness Maps ===")
    tile_specs = [
        ("sunlit_grass", 2.0, 0.90, False),
        ("canyon_cliff", 3.2, 0.88, False),
        ("waterfall_water", 1.8, 0.25, True),
        ("stone_floor", 3.0, 0.85, False),
        ("stone_wall", 3.2, 0.86, False),
        ("wood_planks", 2.8, 0.82, False),
        ("cobble_town", 3.0, 0.84, False),
        ("roof_tile", 3.0, 0.80, False),
        ("inverted_moss", 2.2, 0.90, False),
        ("inverted_bark", 3.4, 0.88, False),
    ]
    for name, n_str, rough_v, is_water in tile_specs:
        raw_p = RAW_ENV / f"{name}.png"
        if not raw_p.exists():
            print(f"  [SKIP] missing {raw_p}")
            continue
        tile = make_seamless_tile(Image.open(raw_p), size=256, blend_frac=0.14)
        # Mildly restain sunlit grass brightness so characters always pop!
        if name == "sunlit_grass":
            arr = np.asarray(tile, dtype=np.float32) * 0.88
            tile = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
        tile.save(TEX_DIR / f"{name}.png", format="PNG")
        nmap, rmap = bake_normal_and_roughness(tile, normal_strength=n_str, base_rough=rough_v, is_water=is_water)
        nmap.save(TEX_DIR / f"{name}_normal.png", format="PNG")
        rmap.save(TEX_DIR / f"{name}_roughness.png", format="PNG")
        print(f"  Baked PBR tile: {name}.png + _normal.png + _roughness.png (256x256)")

    print("=== Baking HD-2D World Props & Storytelling Clusters ===")
    single_props = [
        ("giant_mushroom.png", PROP_DIR / "giant_mushroom.png", 96, 112, 4, False),
        ("hanging_foliage.png", PROP_DIR / "hanging_foliage.png", 112, 112, 4, True),
        ("pine_tree.png", PROP_DIR / "pine_tree.png", 112, 128, 4, False),
        ("bush.png", PROP_DIR / "bush.png", 64, 56, 4, False),
        ("windmill_prop.png", PROP_DIR / "windmill_prop.png", 128, 144, 4, False),
    ]
    for rname, out_p, ow, oh, fm, ta in single_props:
        rp = RAW_ENV / rname
        if rp.exists():
            save_clean_prop(Image.open(rp), out_p, ow, oh, foot_margin=fm, top_align=ta)

    # Slice 2x2 Storytelling Prop Atlas into 4 crisp standalone props!
    atlas_p = RAW_ENV / "props_cluster_atlas.png"
    if atlas_p.exists():
        atlas = Image.open(atlas_p).convert("RGBA")
        w, h = atlas.size
        hw, hh = w // 2, h // 2
        quads = [
            ((0, 0, hw, hh), PROP_DIR / "prop_boulders.png", 72, 56),
            ((hw, 0, w, hh), PROP_DIR / "prop_crates.png", 72, 64),
            ((0, hh, hw, h), PROP_DIR / "prop_cairn.png", 64, 80),
            ((hw, hh, w, h), PROP_DIR / "prop_flowers.png", 64, 48),
        ]
        for box, out_p, ow, oh in quads:
            save_clean_prop(atlas.crop(box), out_p, ow, oh, foot_margin=3, top_align=False)
    print("=== All HD-2D Environment Assets Baked ===")


if __name__ == "__main__":
    main()
