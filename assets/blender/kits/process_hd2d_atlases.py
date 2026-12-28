"""Slice TapNow Tap Nano 3 2K HD-2D pixel-art atlases inside headless Blender (bpy + numpy):
  1. 8 transparent RGBA pixel-art foliage sprites (border flood-fill keying + RGB edge bleed, ZERO white halo!)
  2. 6 seamless 512x512 HD-2D PBR texture sets (Albedo + OpenGL +Y Normal + Roughness) for Blender & Godot!
"""

import os
import bpy
import numpy as np
from collections import deque

SHEET_DIR = "/Volumes/T3/Games/demo/2.5d-game-demo/docs/design/asset_sheets"
FOLIAGE_OUT = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/textures/hd2d_foliage"
PBR_OUT = "/Volumes/T3/Games/demo/2.5d-game-demo/assets/textures/hd2d_pbr"
os.makedirs(FOLIAGE_OUT, exist_ok=True)
os.makedirs(PBR_OUT, exist_ok=True)


def load_rgba_topdown(path: str) -> np.ndarray:
    """Load PNG via Blender and flip vertically to standard top-down (H, W, 4) float32 [0..1]."""
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    arr = px.reshape((h, w, 4))
    return arr[::-1].copy()  # flip bottom-up -> top-down


def save_rgba_topdown(arr: np.ndarray, path: str, is_non_color: bool = False):
    """Save top-down (H, W, 4) float32 [0..1] array to PNG via Blender."""
    h, w, c = arr.shape
    if c == 3:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = arr
    else:
        rgba = arr.astype(np.float32)
    bu = np.clip(rgba[::-1], 0.0, 1.0)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=(c == 4), float_buffer=False)
    if is_non_color:
        img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(bu.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def resize_area_np(arr: np.ndarray, out_h: int, out_w: int) -> np.ndarray:
    """Clean bilinear/nearest resize in pure numpy."""
    h, w, c = arr.shape
    ys = np.linspace(0, h - 1, out_h)
    xs = np.linspace(0, w - 1, out_w)
    y0 = np.floor(ys).astype(np.int32)
    x0 = np.floor(xs).astype(np.int32)
    y1 = np.minimum(y0 + 1, h - 1)
    x1 = np.minimum(x0 + 1, w - 1)
    wy = (ys - y0)[:, None, None].astype(np.float32)
    wx = (xs - x0)[None, :, None].astype(np.float32)
    top = arr[y0][:, x0] * (1.0 - wx) + arr[y0][:, x1] * wx
    bot = arr[y1][:, x0] * (1.0 - wx) + arr[y1][:, x1] * wx
    return top * (1.0 - wy) + bot * wy


def key_white_border_floodfill(cell_rgb: np.ndarray, thresh: float = 0.93, soft_thresh: float = 0.83) -> np.ndarray:
    """Remove exterior white background (preserving interior warm cream blossoms!) + RGB edge dilation."""
    h, w, _ = cell_rgb.shape
    is_bg_cand = (cell_rgb[:, :, 0] >= thresh) & (cell_rgb[:, :, 1] >= thresh) & (cell_rgb[:, :, 2] >= thresh)
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if is_bg_cand[0, x]:
            visited[0, x] = True; q.append((0, x))
        if is_bg_cand[h - 1, x]:
            visited[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True; q.append((y, 0))
        if is_bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True; q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    max_c = cell_rgb.max(axis=2)
    min_c = cell_rgb.min(axis=2)
    sat = max_c - min_c
    # Only punch pure neutral white enclosed holes (ivy/fern gaps); warm cream flowers have sat > 0.08!
    pure_white_hole = (min_c >= 0.955) & (sat <= 0.04)
    bg = visited | pure_white_hole

    alpha = np.where(bg, 0.0, 1.0).astype(np.float32)
    bg_dil = bg.copy()
    bg_dil[1:, :] |= bg[:-1, :]
    bg_dil[:-1, :] |= bg[1:, :]
    bg_dil[:, 1:] |= bg[:, :-1]
    bg_dil[:, :-1] |= bg[:, 1:]
    fringe = (~bg) & bg_dil & (min_c >= soft_thresh) & (sat <= 0.10)
    alpha[fringe] = 0.0

    # Dilate RGB outward into transparent pixels so edges NEVER bleed white!
    rgb = cell_rgb.copy()
    mask = alpha > 0.5
    for _ in range(5):
        new_rgb = rgb.copy()
        new_mask = mask.copy()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sy0, sy1 = max(0, -dy), h - max(0, dy)
            sx0, sx1 = max(0, -dx), w - max(0, dx)
            ty0, ty1 = max(0, dy), h - max(0, -dy)
            tx0, tx1 = max(0, dx), w - max(0, -dx)
            fill = (~new_mask[ty0:ty1, tx0:tx1]) & mask[sy0:sy1, sx0:sx1]
            new_rgb[ty0:ty1, tx0:tx1][fill] = rgb[sy0:sy1, sx0:sx1][fill]
            new_mask[ty0:ty1, tx0:tx1] |= fill
        rgb, mask = new_rgb, new_mask

    rgba = np.dstack([rgb, alpha])
    ys, xs = np.where(alpha > 0.5)
    if len(ys) > 0:
        rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return rgba


def slice_foliage_atlas():
    src = load_rgba_topdown(os.path.join(SHEET_DIR, "hd2d_foliage_atlas.png"))[:, :, :3]
    H, W, _ = src.shape
    cw, ch = W // 4, H // 2
    names = [
        ("foliage_pine",        0, 0, "bottom"),
        ("foliage_cypress",     1, 0, "bottom"),
        ("foliage_broadleaf",   2, 0, "bottom"),
        ("foliage_flowerbush",  3, 0, "bottom"),
        ("foliage_ivy_long",    0, 1, "top"),
        ("foliage_ivy_flowers", 1, 1, "top"),
        ("foliage_wall_grass",  2, 1, "bottom"),
        ("foliage_fern_rock",   3, 1, "bottom"),
    ]
    for name, gx, gy, anchor in names:
        cell = src[gy * ch:(gy + 1) * ch, gx * cw:(gx + 1) * cw]
        cropped = key_white_border_floodfill(cell)
        bh, bw, _ = cropped.shape
        scale = min(244.0 / max(1, bw), 244.0 / max(1, bh))
        nw, nh = max(1, int(round(bw * scale))), max(1, int(round(bh * scale)))
        resized = resize_area_np(cropped, nh, nw)
        resized[:, :, 3] = np.where(resized[:, :, 3] >= 0.45, 1.0, 0.0).astype(np.float32)

        canvas = np.zeros((256, 256, 4), dtype=np.float32)
        ox = (256 - nw) // 2
        oy = 4 if anchor == "top" else (256 - nh - 2)
        canvas[oy:oy + nh, ox:ox + nw] = resized
        # Dilate RGB on final 256 canvas too so Nearest/Mipmap border stays dark-green
        rgb = canvas[:, :, :3].copy()
        mask = canvas[:, :, 3] > 0.5
        for _ in range(3):
            nr, nm = rgb.copy(), mask.copy()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                sy0, sy1 = max(0, -dy), 256 - max(0, dy)
                sx0, sx1 = max(0, -dx), 256 - max(0, dx)
                ty0, ty1 = max(0, dy), 256 - max(0, -dy)
                tx0, tx1 = max(0, dx), 256 - max(0, -dx)
                fill = (~nm[ty0:ty1, tx0:tx1]) & mask[sy0:sy1, sx0:sx1]
                nr[ty0:ty1, tx0:tx1][fill] = rgb[sy0:sy1, sx0:sx1][fill]
                nm[ty0:ty1, tx0:tx1] |= fill
            rgb, mask = nr, nm
        canvas[:, :, :3] = rgb
        out_path = os.path.join(FOLIAGE_OUT, f"{name}.png")
        save_rgba_topdown(canvas, out_path, is_non_color=False)
        print(f"  Saved foliage sprite: {name}.png ({nw}x{nh}, anchor={anchor})")


def make_seamless_tile(crop: np.ndarray, size: int = 512, blend_frac: float = 0.10) -> np.ndarray:
    arr = resize_area_np(crop, size, size)
    b = max(8, int(size * blend_frac))
    rolled_x = np.roll(arr, size // 2, axis=1)
    edge_w_x = np.zeros((1, size, 1), dtype=np.float32)
    t = np.linspace(0.5, 0.0, b, dtype=np.float32)[None, :, None]
    edge_w_x[:, :b, :] = t
    edge_w_x[:, -b:, :] = t[:, ::-1, :]
    arr = arr * (1.0 - edge_w_x) + rolled_x * edge_w_x

    rolled_y = np.roll(arr, size // 2, axis=0)
    edge_w_y = np.zeros((size, 1, 1), dtype=np.float32)
    ty = np.linspace(0.5, 0.0, b, dtype=np.float32)[:, None, None]
    edge_w_y[:b, :, :] = ty
    edge_w_y[-b:, :, :] = ty[::-1, :, :]
    arr = arr * (1.0 - edge_w_y) + rolled_y * edge_w_y
    return np.clip(arr, 0.0, 1.0)


def generate_normal_and_roughness(albedo: np.ndarray, strength: float, base_rough: float, rough_var: float):
    lum = 0.299 * albedo[:, :, 0] + 0.587 * albedo[:, :, 1] + 0.114 * albedo[:, :, 2]
    dx = (np.roll(lum, -1, axis=1) - np.roll(lum, 1, axis=1)) * 0.5
    dy = (np.roll(lum, -1, axis=0) - np.roll(lum, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength  # OpenGL +Y up
    nz = np.ones_like(lum)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    normal = np.dstack([
        (nx / nlen) * 0.5 + 0.5,
        (ny / nlen) * 0.5 + 0.5,
        (nz / nlen) * 0.5 + 0.5,
    ])
    rough = np.clip(base_rough + (0.55 - lum) * rough_var, 0.72, 0.98)
    rough_rgb = np.dstack([rough, rough, rough])
    return np.clip(normal, 0.0, 1.0), rough_rgb


def slice_texture_atlas():
    src = load_rgba_topdown(os.path.join(SHEET_DIR, "hd2d_orth_textures_atlas.png"))[:, :, :3]
    H, W, _ = src.shape
    cw, ch = W / 3.0, H / 2.0
    pad = 18  # cleanly strip thin black dividing lines!
    specs = [
        ("hd2d_roof_tile",  0, 0, 3.6, 0.88, 0.14),
        ("hd2d_stone_wall", 1, 0, 3.8, 0.91, 0.12),
        ("hd2d_plaster",    2, 0, 1.6, 0.94, 0.08),
        ("hd2d_cobble",     0, 1, 3.8, 0.90, 0.14),
        ("hd2d_wood",       1, 1, 2.8, 0.89, 0.12),
        ("hd2d_cliff",      2, 1, 4.2, 0.93, 0.12),
    ]
    for name, gx, gy, n_str, r_base, r_var in specs:
        x0 = int(round(gx * cw)) + pad
        y0 = int(round(gy * ch)) + pad
        x1 = int(round((gx + 1) * cw)) - pad
        y1 = int(round((gy + 1) * ch)) - pad
        crop = src[y0:y1, x0:x1]
        sh, sw, _ = crop.shape
        smin = min(sw, sh)
        cx0 = (sw - smin) // 2
        cy0 = (sh - smin) // 2
        crop = crop[cy0:cy0 + smin, cx0:cx0 + smin]

        albedo = make_seamless_tile(crop, size=512, blend_frac=0.09)
        normal, rough = generate_normal_and_roughness(albedo, n_str, r_base, r_var)

        save_rgba_topdown(albedo, os.path.join(PBR_OUT, f"{name}_albedo.png"), is_non_color=False)
        save_rgba_topdown(normal, os.path.join(PBR_OUT, f"{name}_normal.png"), is_non_color=True)
        save_rgba_topdown(rough,  os.path.join(PBR_OUT, f"{name}_roughness.png"), is_non_color=True)
        print(f"  Saved PBR set: {name}_{{albedo,normal,roughness}}.png (512x512)")


if __name__ == "__main__":
    print("=== Slicing HD-2D Foliage Sprites ===")
    slice_foliage_atlas()
    print("=== Slicing HD-2D Architectural PBR Materials ===")
    slice_texture_atlas()
    print("HD2D_ATLAS_PROCESSING_DONE")
