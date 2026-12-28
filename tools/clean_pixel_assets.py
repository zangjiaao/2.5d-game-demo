"""Automated HD-2D Pixel Art Cleanup & Alpha-Bleed Pipeline (Blender 5.3 + NumPy).

Implements the full production post-processing chain:
  1. Connected-component despeckling (removes floating stray pixels per sprite frame or foliage cutout)
  2. White-matte & magenta fringe decontamination on silhouette edges
  3. Selective subtle dark-outline recovery on washed-out foliage rims (preserving warm blossoms!)
  4. 100% full-image BFS Voronoi color bleed into ALL transparent pixels (0 white RGB left anywhere!)
  5. Hard binary alpha snap (eliminates semi-transparent halo pixels)
  6. Godot .import lossless enforcement (compress/mode=0, proper mipmap/alpha-coverage settings)

Run headless:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/clean_pixel_assets.py
"""

import os
import re
import glob
from collections import deque
import bpy
import numpy as np

ROOT = "/Volumes/T3/Games/demo/2.5d-game-demo"
FOLIAGE_DIR = os.path.join(ROOT, "assets/textures/hd2d_foliage")
CHAR_DIR = os.path.join(ROOT, "assets/sprites/characters")


def load_rgba_topdown(path: str) -> np.ndarray:
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape((h, w, 4))[::-1].copy()


def save_rgba_topdown(arr: np.ndarray, path: str):
    h, w, _ = arr.shape
    bu = np.clip(arr[::-1], 0.0, 1.0)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=True, float_buffer=False)
    img.pixels.foreach_set(bu.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def get_border_mask(opaque: np.ndarray) -> np.ndarray:
    trans = ~opaque
    adj = np.zeros_like(opaque)
    adj[1:, :] |= trans[:-1, :]
    adj[:-1, :] |= trans[1:, :]
    adj[:, 1:] |= trans[:, :-1]
    adj[:, :-1] |= trans[:, 1:]
    return opaque & adj


def despeckle_region(opaque: np.ndarray, min_pixels: int = 12, keep_ratio: float = 0.04) -> np.ndarray:
    """Remove tiny detached floating stray pixel clusters inside a single sprite cell or cutout."""
    h, w = opaque.shape
    visited = np.zeros((h, w), dtype=bool)
    comps = []
    for y in range(h):
        for x in range(w):
            if opaque[y, x] and not visited[y, x]:
                q = deque([(y, x)])
                visited[y, x] = True
                pts = []
                while q:
                    cy, cx = q.popleft()
                    pts.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and opaque[ny, nx] and not visited[ny, nx]:
                                visited[ny, nx] = True
                                q.append((ny, nx))
                comps.append(pts)
    if not comps:
        return opaque
    max_sz = max(len(c) for c in comps)
    thresh = max(min_pixels, int(max_sz * keep_ratio))
    cleaned = np.zeros_like(opaque)
    for c in comps:
        if len(c) >= thresh:
            for cy, cx in c:
                cleaned[cy, cx] = True
    return cleaned


def full_voronoi_rgb_bleed(rgb: np.ndarray, opaque: np.ndarray) -> np.ndarray:
    """100% full-image BFS color bleed: every transparent pixel gets the exact RGB of its nearest opaque pixel.
    Mathematically guarantees ZERO white-RGB bleeding during mipmap generation or texture filtering!
    """
    h, w, _ = rgb.shape
    out = rgb.copy()
    filled = opaque.copy()
    q = deque()

    # Seed BFS with all opaque border pixels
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


def clean_foliage_texture(path: str) -> dict:
    """Deeply strip white-background halo fringe from foliage cutouts + full Voronoi bleed."""
    arr = load_rgba_topdown(path)
    rgb = arr[:, :, :3].copy()
    opaque = arr[:, :, 3] >= 0.50

    before_px = int(opaque.sum())
    # 1. Remove detached floating stray clusters (keep main clusters >= 18 px, ratio 0.008 for hanging ivy leaves)
    opaque = despeckle_region(opaque, min_pixels=14, keep_ratio=0.006)

    # 2. Multi-pass white-matte fringe stripping (2 passes eat the 1-2px anti-aliased white rim!)
    #    Be careful to preserve genuine warm cream/yellow flowers (sat > 0.14 and warm R > B + 0.08)!
    stripped = 0
    for _pass in range(2):
        border = get_border_mask(opaque)
        max_c = rgb.max(axis=2)
        min_c = rgb.min(axis=2)
        lum = rgb.mean(axis=2)
        sat = max_c - min_c
        is_warm_flower = (rgb[:, :, 0] - rgb[:, :, 2] > 0.12) & (rgb[:, :, 0] > 0.72) & (rgb[:, :, 1] > 0.62)
        # Neutral bright white/light-gray anti-aliased background fringe
        is_white_fringe = border & (~is_warm_flower) & (
            ((min_c > 0.60) & (sat < 0.24)) |
            ((lum > 0.74) & (sat < 0.20)) |
            (min_c > 0.76)
        )
        cnt = int(is_white_fringe.sum())
        stripped += cnt
        opaque[is_white_fringe] = False

    # 3. Decontaminate remaining slightly washed-out outer 1px leaf rim toward crisp dark forest outline!
    border = get_border_mask(opaque)
    max_c = rgb.max(axis=2)
    min_c = rgb.min(axis=2)
    lum = rgb.mean(axis=2)
    sat = max_c - min_c
    is_warm_flower = (rgb[:, :, 0] - rgb[:, :, 2] > 0.12) & (rgb[:, :, 0] > 0.72)
    washed_rim = border & (~is_warm_flower) & (lum > 0.50) & (min_c > 0.36)
    # Darken washed-out leaf edge pixels gently (multiply by 0.62 -> crisp selective dark pixel outline!)
    rgb[washed_rim] = rgb[washed_rim] * np.array([0.58, 0.66, 0.56], dtype=np.float32)

    # 4. 100% full-image Voronoi RGB bleed into ALL transparent pixels (0 white RGB left!)
    rgb = full_voronoi_rgb_bleed(rgb, opaque)

    # 5. Binary hard alpha (0.0 or 1.0)
    out = np.dstack([rgb, opaque.astype(np.float32)])
    save_rgba_topdown(out, path)

    # Audit post-clean metrics
    b_after = get_border_mask(opaque)
    lum_after = rgb.mean(axis=2)
    trans_bright = int(((~opaque) & (lum_after > 0.65)).sum())
    border_white = int((b_after & (lum_after > 0.75)).sum())
    return {
        "file": os.path.basename(path),
        "stripped_fringe": stripped,
        "px_delta": int(opaque.sum()) - before_px,
        "post_white_border": border_white,
        "post_trans_bright": trans_bright,
    }


def clean_character_sheet(path: str) -> dict:
    """Clean character sprite sheet per-cell (64x64 cells): despeckle stray floaters, strip white/magenta fringe, full RGB bleed."""
    arr = load_rgba_topdown(path)
    h, w, _ = arr.shape
    rgb = arr[:, :, :3].copy()
    opaque = arr[:, :, 3] >= 0.50

    # Determine logical grid cell size (64x64 for standard sheets like 512x256, 512x64, etc.)
    cell = 64 if (w % 64 == 0 and h % 64 == 0) else min(w, h)
    rows, cols = h // cell, w // cell
    despeckled_px = 0
    for r in range(rows):
        for c in range(cols):
            y0, y1 = r * cell, (r + 1) * cell
            x0, x1 = c * cell, (c + 1) * cell
            sub = opaque[y0:y1, x0:x1]
            if sub.sum() == 0:
                continue
            cleaned_sub = despeckle_region(sub, min_pixels=18, keep_ratio=0.04)
            despeckled_px += int(sub.sum()) - int(cleaned_sub.sum())
            opaque[y0:y1, x0:x1] = cleaned_sub

    # Strip any white-matte or magenta-key residue on outer 1px silhouette border
    border = get_border_mask(opaque)
    max_c = rgb.max(axis=2)
    min_c = rgb.min(axis=2)
    lum = rgb.mean(axis=2)
    sat = max_c - min_c
    is_magenta = (rgb[:, :, 0] > 0.62) & (rgb[:, :, 2] > 0.62) & (rgb[:, :, 1] < 0.48)
    is_white_halo = (min_c > 0.76) & (sat < 0.14)
    fringe = border & (is_magenta | is_white_halo)
    fringe_cnt = int(fringe.sum())
    opaque[fringe] = False

    # Gently pull any slightly bright neutral 1px border (white anti-alias residual) toward warm dark brown outline
    border2 = get_border_mask(opaque)
    min_c2 = rgb.min(axis=2)
    sat2 = rgb.max(axis=2) - min_c2
    bright_neutral_rim = border2 & (min_c2 > 0.68) & (sat2 < 0.15)
    rgb[bright_neutral_rim] = rgb[bright_neutral_rim] * np.array([0.62, 0.54, 0.48], dtype=np.float32)

    # Full Voronoi RGB bleed into all transparent pixels (keeps every edge pixel color-safe!)
    rgb = full_voronoi_rgb_bleed(rgb, opaque)

    out = np.dstack([rgb, opaque.astype(np.float32)])
    save_rgba_topdown(out, path)

    b_after = get_border_mask(opaque)
    lum_after = rgb.mean(axis=2)
    return {
        "file": os.path.basename(path),
        "despeckled_px": despeckled_px,
        "stripped_fringe": fringe_cnt,
        "post_white_border": int((b_after & (lum_after > 0.80)).sum()),
        "post_trans_bright": int(((~opaque) & (lum_after > 0.75)).sum()),
    }


def patch_import_file(imp_path: str, lossless: bool = True, mipmaps: bool = False, preserve_alpha_cov: bool = False):
    if not os.path.exists(imp_path):
        return False
    with open(imp_path, "r", encoding="utf-8") as f:
        txt = f.read()

    def set_param(text: str, key: str, val: str) -> str:
        pat = rf"^{re.escape(key)}=.*$"
        if re.search(pat, text, flags=re.MULTILINE):
            return re.sub(pat, f"{key}={val}", text, flags=re.MULTILINE)
        return text

    if lossless:
        txt = set_param(txt, "compress/mode", "0")
        txt = set_param(txt, "detect_3d/compress_to", "0")
    txt = set_param(txt, "mipmaps/generate", "true" if mipmaps else "false")
    txt = set_param(txt, "mipmaps/preserve_alpha_test_coverage", "true" if preserve_alpha_cov else "false")
    txt = set_param(txt, "process/fix_alpha_border", "false")

    with open(imp_path, "w", encoding="utf-8") as f:
        f.write(txt)
    return True


if __name__ == "__main__":
    print("=== 1. Cleaning HD-2D Foliage Cutouts ===")
    for p in sorted(glob.glob(os.path.join(FOLIAGE_DIR, "*.png"))):
        print(" ", clean_foliage_texture(p))
        patch_import_file(p + ".import", lossless=True, mipmaps=True, preserve_alpha_cov=True)

    print("=== 2. Cleaning Character Sprite Sheets ===")
    for p in sorted(glob.glob(os.path.join(CHAR_DIR, "*.png"))):
        print(" ", clean_character_sheet(p))
        patch_import_file(p + ".import", lossless=True, mipmaps=False, preserve_alpha_cov=False)

    print("=== 3. Enforcing Lossless Imports on Shared Foliage Kit Textures ===")
    for p in sorted(glob.glob(os.path.join(ROOT, "assets/models/kits/shared/*foliage*.png.import"))):
        patch_import_file(p, lossless=True, mipmaps=True, preserve_alpha_cov=True)
        print("  Patched:", os.path.basename(p))
