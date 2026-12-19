"""Generates the procedural texture library for the living regions of Elder Sigil.

Run from the project root:  python tools/gen_world_textures.py
All textures are original, seamless-tiling PNGs written to assets/textures/world/.
"""
from __future__ import annotations
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join("assets", "textures", "world")
os.makedirs(OUT, exist_ok=True)
RNG = np.random.default_rng(7041)


def save(arr: np.ndarray, name: str) -> None:
    arr = np.clip(arr, 0.0, 1.0)
    img = Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8))
    img.save(os.path.join(OUT, name), optimize=True)


def value_noise(res: int, cells: int, rng: np.random.Generator) -> np.ndarray:
    grid = rng.random((cells, cells), dtype=np.float32)
    ys = (np.arange(res, dtype=np.float32) + 0.5) / res * cells
    xs = (np.arange(res, dtype=np.float32) + 0.5) / res * cells
    y0 = np.floor(ys).astype(int) % cells
    x0 = np.floor(xs).astype(int) % cells
    y1 = (y0 + 1) % cells
    x1 = (x0 + 1) % cells
    fy = (ys - np.floor(ys))[:, None]
    fx = (xs - np.floor(xs))[None, :]
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    a = grid[y0][:, x0]
    b = grid[y0][:, x1]
    c = grid[y1][:, x0]
    d = grid[y1][:, x1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(res: int, cells: int, octaves: int = 5, gain: float = 0.5, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(seed + 17)
    total = np.zeros((res, res), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    c = cells
    for _ in range(octaves):
        total += value_noise(res, c, rng) * amp
        norm += amp
        amp *= gain
        c = min(c * 2, res)
    return total / norm


def ridged(res: int, cells: int, octaves: int = 4, seed: int = 0) -> np.ndarray:
    n = fbm(res, cells, octaves, 0.5, seed)
    return 1.0 - np.abs(n * 2.0 - 1.0)


def mix_col(a, b, t):
    return np.array(a, dtype=np.float32) * (1.0 - t[..., None]) + np.array(b, dtype=np.float32) * t[..., None]


def colorize(h: np.ndarray, stops) -> np.ndarray:
    """Map a 0..1 height field through colour stops [(pos, (r,g,b)), ...]."""
    h = np.clip(h, 0.0, 1.0)
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        t = np.clip((h - p0) / max(p1 - p0, 1e-4), 0.0, 1.0)
        mask = (h >= p0) & (h <= p1) if i < len(stops) - 2 else (h >= p0)
        seg = mix_col(c0, c1, t)
        out = np.where(mask[..., None], seg, out)
    return out


def scatter_dots(img: np.ndarray, count: int, colors, size: int = 2, seed: int = 1) -> None:
    rng = np.random.default_rng(seed)
    res = img.shape[0]
    for _ in range(count):
        x = int(rng.integers(0, res))
        y = int(rng.integers(0, res))
        c = np.array(colors[int(rng.integers(0, len(colors)))], dtype=np.float32)
        s = size if rng.random() < 0.7 else max(1, size - 1)
        for dy in range(s):
            for dx in range(s):
                img[(y + dy) % res, (x + dx) % res] = img[(y + dy) % res, (x + dx) % res] * 0.25 + c * 0.75


# ---------------------------------------------------------------------------
# Terrain ground textures (512, world colours)
# ---------------------------------------------------------------------------
def gen_grounds() -> None:
    R = 512
    # Hearthmere — lush highland grass with clover and wildflowers.
    n = fbm(R, 6, 6, seed=11)
    fine = fbm(R, 48, 3, seed=12)
    h = np.clip(n * 0.68 + fine * 0.32, 0, 1)
    img = colorize(h, [(0.0, (0.16, 0.27, 0.14)), (0.45, (0.29, 0.46, 0.19)), (0.72, (0.43, 0.60, 0.25)), (1.0, (0.62, 0.72, 0.35))])
    img *= 0.9 + 0.2 * fbm(R, 16, 2, seed=13)[..., None]
    scatter_dots(img, 420, [(0.92, 0.86, 0.42), (0.96, 0.94, 0.84), (0.85, 0.7, 0.92)], 2, 14)
    save(img, "ground_hearthmere.png")

    # Furrows — tilled golden farmland with furrow lines and straw.
    n = fbm(R, 8, 5, seed=21)
    rows = np.sin((np.arange(R)[None, :] / R * math.tau * 14) + n * 3.2) * 0.5 + 0.5
    fine = fbm(R, 64, 2, seed=22)
    h = np.clip(rows * 0.45 + n * 0.35 + fine * 0.2, 0, 1)
    img = colorize(h, [(0.0, (0.30, 0.18, 0.09)), (0.38, (0.53, 0.35, 0.17)), (0.68, (0.72, 0.50, 0.24)), (1.0, (0.88, 0.68, 0.34))])
    scatter_dots(img, 520, [(0.92, 0.78, 0.42), (0.82, 0.66, 0.30)], 2, 23)
    save(img, "ground_furrows.png")

    # Tideglass — pale wet shore sand, pebbles and salt rime.
    n = fbm(R, 7, 5, seed=31)
    ripple = np.sin((np.arange(R)[:, None] / R * math.tau * 9) + n * 4.0) * 0.5 + 0.5
    h = np.clip(n * 0.55 + ripple * 0.25 + fbm(R, 40, 2, seed=32) * 0.2, 0, 1)
    img = colorize(h, [(0.0, (0.42, 0.46, 0.42)), (0.35, (0.62, 0.61, 0.48)), (0.7, (0.78, 0.73, 0.55)), (1.0, (0.9, 0.86, 0.70))])
    scatter_dots(img, 650, [(0.42, 0.47, 0.44), (0.86, 0.9, 0.88), (0.55, 0.6, 0.55), (0.72, 0.62, 0.44)], 3, 33)
    save(img, "ground_tideglass.png")

    # Whisperwood — dark mossy forest floor, leaf litter, teal lichen.
    n = fbm(R, 6, 6, seed=41)
    fine = fbm(R, 56, 3, seed=42)
    patch = np.clip(n * 0.6 + fine * 0.4, 0, 1)
    img = colorize(patch, [(0.0, (0.07, 0.16, 0.10)), (0.42, (0.13, 0.28, 0.16)), (0.72, (0.22, 0.40, 0.23)), (1.0, (0.36, 0.52, 0.30))])
    scatter_dots(img, 520, [(0.24, 0.34, 0.15), (0.33, 0.24, 0.12), (0.16, 0.42, 0.36), (0.36, 0.56, 0.32)], 3, 43)
    scatter_dots(img, 70, [(0.35, 0.85, 0.68), (0.55, 0.92, 0.78)], 2, 44)
    save(img, "ground_whisperwood.png")

    # Greyspire — worn slate causeway cobbles and dirt.
    n = fbm(R, 8, 5, seed=51)
    cells = 10
    ys = np.arange(R)[:, None] / R * cells
    xs = np.arange(R)[None, :] / R * cells
    jx = fbm(R, 16, 2, seed=52) * 0.35
    jy = fbm(R, 16, 2, seed=53) * 0.35
    fy = (ys + jy) % 1.0
    fx = (xs + jx + 0.5 * (np.floor(ys + jy)[0:1, :] % 2 if False else 0)) % 1.0
    edge = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    stone = np.clip(edge * 9.0, 0, 1)
    cell_id = (np.floor(ys + jy) * 7.0 + np.floor(xs + jx) * 13.0)
    cell_var = (np.sin(cell_id * 12.9898) * 43758.5453) % 1.0
    h = np.clip(stone * (0.55 + cell_var * 0.3) + n * 0.25, 0, 1)
    img = colorize(h, [(0.0, (0.16, 0.18, 0.19)), (0.35, (0.29, 0.32, 0.36)), (0.7, (0.42, 0.46, 0.5)), (1.0, (0.58, 0.62, 0.66))])
    scatter_dots(img, 300, [(0.22, 0.34, 0.24), (0.28, 0.3, 0.26)], 2, 54)
    save(img, "ground_greyspire.png")

    # Cinder — black basalt plates split by glowing ember fissures.
    n = fbm(R, 7, 6, seed=61)
    crack = ridged(R, 6, 4, seed=62)
    crack2 = ridged(R, 14, 3, seed=63)
    fissure = np.clip((crack - 0.89) * 9.0, 0, 1)
    fissure2 = np.clip((crack2 - 0.93) * 10.0, 0, 1)
    h = np.clip(n * 0.6 + fbm(R, 44, 2, seed=64) * 0.4, 0, 1)
    img = colorize(h, [(0.0, (0.07, 0.055, 0.05)), (0.45, (0.14, 0.11, 0.10)), (0.75, (0.24, 0.19, 0.17)), (1.0, (0.36, 0.30, 0.27))])
    glow = np.clip(fissure + fissure2 * 0.7, 0, 1)[..., None]
    img = img * (1 - glow) + np.array([1.0, 0.42, 0.12], dtype=np.float32) * glow * (0.65 + 0.35 * n[..., None])
    scatter_dots(img, 240, [(0.3, 0.28, 0.27), (0.2, 0.18, 0.17)], 2, 65)
    save(img, "ground_cinder.png")

    # Vault — moss-carpeted ancient flagstones.
    n = fbm(R, 6, 5, seed=71)
    cells = 6
    ys = np.arange(R)[:, None] / R * cells
    xs = np.arange(R)[None, :] / R * cells
    row = np.floor(ys)
    fx = (xs + 0.5 * (row % 2)) % 1.0
    fy = ys % 1.0
    edge = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    slab = np.clip(edge * 14.0, 0, 1)
    moss = np.clip((n - 0.42) * 3.2, 0, 1) * (0.65 + 0.35 * fbm(R, 30, 3, seed=72))
    h = np.clip(slab * 0.6 + n * 0.2 + 0.2, 0, 1)
    stone = colorize(h, [(0.0, (0.11, 0.14, 0.13)), (0.45, (0.27, 0.33, 0.31)), (0.8, (0.43, 0.5, 0.46)), (1.0, (0.56, 0.63, 0.56))])
    moss_col = np.array([0.16, 0.36, 0.22], dtype=np.float32) * (0.7 + 0.5 * fbm(R, 40, 2, seed=73)[..., None])
    img = stone * (1 - moss[..., None] * 0.8) + moss_col * (moss[..., None] * 0.8)
    save(img, "ground_vault.png")

    # Barrows — ashen moor grass and cold peat.
    n = fbm(R, 7, 6, seed=81)
    fine = fbm(R, 46, 3, seed=82)
    grass = np.clip(n * 0.55 + fine * 0.45, 0, 1)
    img = colorize(grass, [(0.0, (0.10, 0.13, 0.14)), (0.4, (0.2, 0.25, 0.25)), (0.72, (0.3, 0.37, 0.35)), (1.0, (0.46, 0.52, 0.48))])
    mist = fbm(R, 5, 4, seed=83)
    img = img * 0.82 + np.array([0.42, 0.5, 0.58], dtype=np.float32) * (mist[..., None] * 0.3)
    scatter_dots(img, 900, [(0.36, 0.42, 0.38), (0.3, 0.34, 0.3), (0.52, 0.56, 0.5)], 2, 84)
    scatter_dots(img, 180, [(0.42, 0.66, 0.82), (0.64, 0.82, 0.94), (0.82, 0.9, 0.94)], 2, 85)
    save(img, "ground_barrows.png")

    # Frostspine — wind-combed snow, ice patches and bare rock.
    n = fbm(R, 6, 5, seed=91)
    ripple = np.sin((np.arange(R)[:, None] / R * math.tau * 11) + fbm(R, 10, 3, seed=92) * 5.0) * 0.5 + 0.5
    h = np.clip(n * 0.5 + ripple * 0.25 + fbm(R, 38, 2, seed=93) * 0.25, 0, 1)
    img = colorize(h, [(0.0, (0.48, 0.6, 0.7)), (0.3, (0.66, 0.78, 0.87)), (0.62, (0.82, 0.89, 0.94)), (1.0, (0.95, 0.98, 1.0))])
    rock = np.clip((fbm(R, 11, 4, seed=94) - 0.62) * 5.0, 0, 1)[..., None]
    img = img * (1 - rock * 0.75) + np.array([0.36, 0.42, 0.48], dtype=np.float32) * rock * 0.75
    scatter_dots(img, 240, [(0.78, 0.92, 1.0), (1.0, 1.0, 1.0)], 2, 95)
    save(img, "ground_frostspine.png")

    # Sunscar — rippled red-gold dune sand with glass glints.
    n = fbm(R, 6, 5, seed=101)
    warp = fbm(R, 12, 3, seed=102)
    wave = np.sin((np.arange(R)[:, None] / R * math.tau * 8) + (np.arange(R)[None, :] / R * math.tau * 1) + warp * 5.5) * 0.5 + 0.5
    h = np.clip(n * 0.42 + wave * 0.38 + fbm(R, 52, 2, seed=103) * 0.2, 0, 1)
    img = colorize(h, [(0.0, (0.48, 0.27, 0.12)), (0.35, (0.68, 0.42, 0.2)), (0.68, (0.83, 0.56, 0.28)), (1.0, (0.96, 0.73, 0.42))])
    scatter_dots(img, 150, [(1.0, 0.86, 0.55), (0.35, 0.86, 0.9)], 2, 104)
    save(img, "ground_sunscar.png")

    # Skyhold — cloudstone with wind streaks and pale aether lichen.
    n = fbm(R, 7, 5, seed=111)
    streak = np.sin((np.arange(R)[:, None] / R * math.tau * 5) + fbm(R, 9, 3, seed=112) * 4.0) * 0.5 + 0.5
    h = np.clip(n * 0.5 + streak * 0.25 + fbm(R, 40, 2, seed=113) * 0.25, 0, 1)
    img = colorize(h, [(0.0, (0.24, 0.34, 0.4)), (0.4, (0.42, 0.54, 0.6)), (0.72, (0.6, 0.72, 0.78)), (1.0, (0.8, 0.89, 0.94))])
    scatter_dots(img, 360, [(0.5, 0.78, 0.72), (0.68, 0.9, 0.86), (0.36, 0.56, 0.58)], 3, 114)
    save(img, "ground_skyhold.png")

    # Crown — blackglass with violet crystal veins.
    n = fbm(R, 6, 6, seed=121)
    vein = ridged(R, 7, 4, seed=122)
    vein2 = ridged(R, 15, 3, seed=123)
    veins = np.clip((vein - 0.9) * 9.0, 0, 1) + np.clip((vein2 - 0.93) * 10.0, 0, 1) * 0.6
    h = np.clip(n * 0.6 + fbm(R, 46, 2, seed=124) * 0.4, 0, 1)
    img = colorize(h, [(0.0, (0.045, 0.035, 0.08)), (0.4, (0.09, 0.07, 0.15)), (0.72, (0.16, 0.13, 0.25)), (1.0, (0.28, 0.23, 0.42))])
    glow = np.clip(veins, 0, 1)[..., None]
    img = img * (1 - glow) + np.array([0.68, 0.36, 1.0], dtype=np.float32) * glow * (0.6 + 0.4 * n[..., None])
    scatter_dots(img, 90, [(0.85, 0.72, 1.0), (0.62, 0.42, 0.92)], 2, 125)
    save(img, "ground_crown.png")


# ---------------------------------------------------------------------------
# Neutral detail textures for SurfaceKit (256, multiplied by albedo colour)
# ---------------------------------------------------------------------------
def neutral(h: np.ndarray, lo=0.38, hi=1.06, tint=(1.0, 1.0, 1.0)) -> np.ndarray:
    v = lo + (hi - lo) * np.clip(h, 0, 1)
    return np.stack([v * tint[0], v * tint[1], v * tint[2]], axis=-1).astype(np.float32)


def gen_details() -> None:
    R = 256
    yy, xx = np.mgrid[0:R, 0:R].astype(np.float32) / R

    # plain
    save(neutral(0.5 + (fbm(R, 32, 3, seed=1) - 0.5) * 0.9), "detail_plain.png")

    # masonry: staggered stone courses with mortar
    rows = 5
    cols = 3
    ry = yy * rows
    r_idx = np.floor(ry)
    fx = (xx * cols + 0.5 * (r_idx % 2)) % 1.0
    fy = ry % 1.0
    edge = np.minimum(np.minimum(fx, 1 - fx) * cols, np.minimum(fy, 1 - fy) * rows)
    block = np.clip(edge * 3.4, 0, 1)
    cell = (np.sin((r_idx * 3.1 + np.floor(xx * cols + 0.5 * (r_idx % 2)) * 7.7) * 12.3) * 43758.5) % 1.0
    n = fbm(R, 18, 4, seed=2)
    h = block * (0.5 + cell * 0.28 + n * 0.25)
    mortar = (1 - np.clip(edge * 5.0, 0, 1))
    h = h * (1 - mortar * 0.55) + mortar * 0.15
    img = neutral(np.clip(h, 0, 1), 0.34, 1.08, (1.0, 0.98, 0.95))
    mortar_col = np.array([0.32, 0.31, 0.3], dtype=np.float32)
    img = img * (1 - mortar[..., None] * 0.55) + mortar_col * mortar[..., None] * 0.55
    save(img, "detail_masonry.png")

    # brick
    rows = 12
    cols = 5
    ry = yy * rows
    r_idx = np.floor(ry)
    fx = (xx * cols + 0.5 * (r_idx % 2)) % 1.0
    fy = ry % 1.0
    edge = np.minimum(np.minimum(fx, 1 - fx) * cols, np.minimum(fy, 1 - fy) * rows)
    block = np.clip(edge * 3.8, 0, 1)
    cell = (np.sin((r_idx * 4.3 + np.floor(xx * cols + 0.5 * (r_idx % 2)) * 3.1) * 9.7) * 43758.5) % 1.0
    h = block * (0.55 + cell * 0.2 + fbm(R, 22, 3, seed=3) * 0.25)
    mortar = 1 - np.clip(edge * 5.2, 0, 1)
    img = neutral(np.clip(h, 0, 1), 0.42, 1.06, (1.0, 0.95, 0.9))
    img = img * (1 - mortar[..., None] * 0.6) + np.array([0.3, 0.29, 0.27], dtype=np.float32) * mortar[..., None] * 0.6
    save(img, "detail_brick.png")

    # planks: vertical boards, seams, long grain
    planks = 5
    px = (xx * planks) % 1.0
    plank_id = np.floor(xx * planks)
    seam = 1 - np.clip(np.minimum(px, 1 - px) * 18.0, 0, 1)
    grain = 0.5 + 0.5 * np.sin((yy * 26.0 + fbm(R, 8, 4, seed=4) * 8.0 + plank_id * 3.7) * 2.2)
    fine = fbm(R, 40, 2, seed=5)
    h = 0.5 + (grain - 0.5) * 0.38 + (fine - 0.5) * 0.25 + (0.5 - px) * 0.06
    h = h * (1 - seam * 0.7) + seam * 0.08
    img = neutral(np.clip(h, 0, 1), 0.38, 1.07, (1.0, 0.94, 0.84))
    img = img * (1 - seam[..., None] * 0.45)
    save(img, "detail_planks.png")

    # shingles: overlapping scalloped roof courses
    rows = 7
    cols = 6
    ry = yy * rows
    r_idx = np.floor(ry)
    fy = ry - r_idx
    fx = (xx * cols + 0.5 * (r_idx % 2)) % 1.0
    arc = np.sqrt((fx - 0.5) ** 2 * 3.2 + (fy - 0.1) ** 2 * 1.6)
    shingle = np.clip((0.62 - arc) * 6.0, 0, 1)
    cell = (np.sin((r_idx * 5.3 + np.floor(xx * cols + 0.5 * (r_idx % 2)) * 2.7) * 11.3) * 43758.5) % 1.0
    h = shingle * (0.55 + cell * 0.22 + fbm(R, 26, 3, seed=6) * 0.22) + fy * 0.1
    img = neutral(np.clip(h, 0, 1), 0.34, 1.06, (0.98, 0.93, 0.9))
    save(img, "detail_shingles.png")

    # cloth: woven threads
    weave = 0.5 + 0.25 * np.sin(xx * R * 0.9 + fbm(R, 12, 2, seed=7) * 2.0) + 0.25 * np.sin(yy * R * 0.9 + fbm(R, 12, 2, seed=8) * 2.0)
    h = np.clip(weave * 0.75 + fbm(R, 34, 3, seed=9) * 0.3, 0, 1)
    save(neutral(h, 0.42, 1.05, (1.0, 0.98, 0.94)), "detail_cloth.png")

    # fur: directional strands
    streak = fbm(R, 40, 3, seed=10)
    strand = np.sin(yy * 130.0 + fbm(R, 12, 3, seed=11) * 14.0) * 0.5 + 0.5
    h = np.clip(0.4 + strand * 0.35 + streak * 0.3, 0, 1)
    save(neutral(h, 0.32, 1.08, (0.98, 0.94, 0.9)), "detail_fur.png")

    # metal: brushed grain, scratches, rivet-ish patina
    brush = np.sin(yy * 180.0 + fbm(R, 10, 2, seed=12) * 6.0) * 0.5 + 0.5
    n = fbm(R, 14, 4, seed=13)
    scratch = np.clip((ridged(R, 18, 2, seed=14) - 0.9) * 8.0, 0, 1)
    h = np.clip(0.5 + (brush - 0.5) * 0.22 + (n - 0.5) * 0.4 + scratch * 0.3, 0, 1)
    save(neutral(h, 0.44, 1.08, (0.96, 0.97, 1.0)), "detail_metal.png")

    # rock
    n = fbm(R, 8, 5, seed=15)
    crack = ridged(R, 7, 4, seed=16)
    crev = np.clip((crack - 0.78) * 6.0, 0, 1)
    h = np.clip(n * 0.75 + fbm(R, 30, 3, seed=17) * 0.25 - crev * 0.35, 0, 1)
    img = neutral(h, 0.36, 1.08, (0.98, 0.97, 1.0))
    img *= (1 - crev[..., None] * 0.35)
    save(img, "detail_rock.png")

    # earth
    n = fbm(R, 10, 5, seed=18)
    fine = fbm(R, 42, 3, seed=19)
    crumb = np.clip((fbm(R, 26, 2, seed=20) - 0.55) * 6.0, 0, 1)
    h = np.clip(n * 0.55 + fine * 0.3 + crumb * 0.25, 0, 1)
    save(neutral(h, 0.4, 1.06, (0.98, 0.92, 0.85)), "detail_earth.png")

    # foliage: dense overlapping leaf clusters (RGB, tiled)
    img = Image.new("RGB", (R, R))
    pix = np.zeros((R, R, 3), dtype=np.float32)
    base = fbm(R, 12, 4, seed=21)
    pix[:] = (np.stack([0.16 + base * 0.14, 0.28 + base * 0.22, 0.13 + base * 0.1], axis=-1))
    img = Image.fromarray((np.clip(pix, 0, 1) * 255).astype(np.uint8))
    dr = ImageDraw.Draw(img)
    rng = np.random.default_rng(22)
    for _ in range(900):
        x = rng.integers(0, R)
        y = rng.integers(0, R)
        rx = int(rng.integers(3, 8))
        ry = int(rng.integers(2, 5))
        shade = rng.random()
        col = (int(40 + shade * 80), int(80 + shade * 100), int(32 + shade * 50))
        ang = rng.random() * 360
        for ox in (-R, 0, R):
            for oy in (-R, 0, R):
                if -10 < x + ox < R + 10 and -10 < y + oy < R + 10:
                    dr.ellipse((x + ox - rx, y + oy - ry, x + ox + rx, y + oy + ry), fill=col)
    arr = np.asarray(img).astype(np.float32) / 255.0
    # normalize around neutral brightness to multiply with albedo colour
    luma = arr.mean(axis=-1, keepdims=True)
    arr = arr * 1.35
    save(arr, "detail_foliage.png")

    # leather
    n = fbm(R, 16, 4, seed=23)
    pores = np.clip((fbm(R, 64, 2, seed=24) - 0.6) * 5.0, 0, 1)
    h = np.clip(0.55 + (n - 0.5) * 0.5 - pores * 0.2, 0, 1)
    save(neutral(h, 0.4, 1.06, (1.0, 0.92, 0.84)), "detail_leather.png")

    # skin
    pores = fbm(R, 56, 2, seed=25)
    h = np.clip(0.5 + (fbm(R, 14, 3, seed=26) - 0.5) * 0.35 + (pores - 0.5) * 0.2, 0, 1)
    save(neutral(h, 0.88, 1.04, (1.0, 0.96, 0.92)), "detail_skin.png")

    # crystal: angular facets
    rng = np.random.default_rng(27)
    facets = np.zeros((R, R), dtype=np.float32)
    pts = rng.random((34, 2)) * R
    yy2, xx2 = np.mgrid[0:R, 0:R].astype(np.float32)
    best = np.full((R, R), 1e9, dtype=np.float32)
    second = np.full((R, R), 1e9, dtype=np.float32)
    val = np.zeros((R, R), dtype=np.float32)
    for i in range(len(pts)):
        px, py = pts[i]
        dx = np.abs(xx2 - px); dx = np.minimum(dx, R - dx)
        dy = np.abs(yy2 - py); dy = np.minimum(dy, R - dy)
        d = dx * dx + dy * dy
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        val = np.where(closer, (i * 0.37) % 1.0, val)
        best = np.where(closer, d, best)
    edge = np.clip((np.sqrt(second) - np.sqrt(best)) / 6.0, 0, 1)
    h = np.clip(0.35 + val * 0.4 + edge * 0.35 + fbm(R, 20, 2, seed=28) * 0.12, 0, 1)
    save(neutral(h, 0.5, 1.14, (0.9, 0.94, 1.0)), "detail_crystal.png")

    # scales
    rows = 10
    cols = 8
    ry = yy * rows
    r_idx = np.floor(ry)
    fy = ry - r_idx
    fx = (xx * cols + 0.5 * (r_idx % 2)) % 1.0
    arc = np.sqrt((fx - 0.5) ** 2 * 3.0 + (fy - 0.05) ** 2)
    scale = np.clip((0.78 - arc) * 4.5, 0, 1)
    cell = (np.sin((r_idx * 3.3 + np.floor(xx * cols + 0.5 * (r_idx % 2)) * 2.1) * 7.1) * 43758.5) % 1.0
    h = scale * (0.45 + cell * 0.35 + fbm(R, 24, 2, seed=29) * 0.2) + fy * 0.18
    save(neutral(np.clip(h, 0, 1), 0.36, 1.08, (0.9, 1.0, 0.92)), "detail_scales.png")

    # hay / straw
    strands = np.sin(xx * 160.0 + np.sin(yy * 20.0) * 2.0 + fbm(R, 10, 3, seed=30) * 10.0) * 0.5 + 0.5
    n = fbm(R, 20, 4, seed=31)
    h = np.clip(strands * 0.5 + n * 0.5, 0, 1)
    save(neutral(h, 0.36, 1.1, (1.0, 0.92, 0.68)), "detail_hay.png")

    # water
    rip = fbm(R, 7, 4, seed=32)
    caust = ridged(R, 9, 3, seed=33)
    h = np.clip(rip * 0.6 + np.clip((caust - 0.7) * 4.0, 0, 1) * 0.4, 0, 1)
    save(neutral(h, 0.5, 1.12, (0.86, 0.96, 1.0)), "detail_water.png")

    # rune stone: stone with carved sigil bands
    base = fbm(R, 10, 4, seed=34)
    img = Image.new("RGB", (R, R))
    arr = np.asarray(img).astype(np.float32) / 255.0
    h = 0.5 + (base - 0.5) * 0.5
    # carve bands
    band = np.zeros((R, R), dtype=np.float32)
    for gy in range(2):
        for gx in range(4):
            cx = (gx + 0.5) * R / 4
            cy = (gy + 0.5) * R / 2
            mask = np.zeros((R, R), dtype=bool)
            # simple rune strokes
            for k in range(3):
                sx = cx + (k - 1) * 10
                mask |= (np.abs(np.arange(R)[None, :] - sx) < 2.2) & (np.abs(np.arange(R)[:, None] - cy) < 18)
            mask |= (np.abs(np.arange(R)[None, :] - cx) < 12) & (np.abs(np.arange(R)[:, None] - (cy + (gy - 0.5) * 12)) < 2.2)
            band = np.maximum(band, mask.astype(np.float32))
    h = np.clip(h - band * 0.32, 0, 1)
    img = neutral(h, 0.42, 1.08, (0.92, 1.0, 0.98))
    img = img * (1 - band[..., None] * 0.38) + np.array([0.55, 0.95, 0.82], dtype=np.float32) * band[..., None] * 0.25
    save(img, "detail_runestone.png")

    # bark
    ridge = np.sin(xx * 90.0 + np.sin(yy * 12.0) * 2.4 + fbm(R, 8, 4, seed=35) * 12.0) * 0.5 + 0.5
    n = fbm(R, 14, 4, seed=36)
    fissure = np.clip((ridged(R, 9, 3, seed=37) - 0.75) * 6.0, 0, 1)
    h = np.clip(ridge * 0.42 + n * 0.42 + 0.15 - fissure * 0.35, 0, 1)
    img = neutral(h, 0.32, 1.06, (0.95, 0.86, 0.76))
    img *= (1 - fissure[..., None] * 0.35)
    save(img, "detail_bark.png")


# ---------------------------------------------------------------------------
# Foliage / wheat cards and sky textures (RGBA / RGB)
# ---------------------------------------------------------------------------
def draw_blade(dr: ImageDraw.ImageDraw, x0: float, y0: float, height: float, lean: float, width: float, color, tip_color=None) -> None:
    pts_l, pts_r = [], []
    segs = 10
    for i in range(segs + 1):
        t = i / segs
        x = x0 + lean * t * t
        y = y0 - height * t
        w = width * (1.0 - t * 0.93) * 0.5 + 0.8
        pts_l.append((x - w, y))
        pts_r.append((x + w, y))
    poly = pts_l + pts_r[::-1]
    dr.polygon(poly, fill=color)
    if tip_color is not None:
        dr.polygon(pts_l[-4:] + pts_r[-4:][::-1], fill=tip_color)


def gen_cards() -> None:
    R = 512
    # grass blades: dense mixed-height tuft with darker base and soft pale tips
    img = Image.new("RGBA", (R, R), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    rng = np.random.default_rng(41)
    for i in range(150):
        x = rng.uniform(46, R - 46)
        h = rng.uniform(150, 440)
        lean = rng.uniform(-120, 120)
        shade = rng.random()
        width = rng.uniform(7, 15)
        base = (int(22 + shade * 38), int(66 + shade * 52), int(24 + shade * 24), 255)
        tip = (int(58 + shade * 54), int(104 + shade * 62), int(38 + shade * 28), 255)
        draw_blade(dr, x, R + 4, h, lean, width, base, tip)
    save_rgba(img, "grass_blades.png")

    # wheat stalks with heavy golden ears
    img = Image.new("RGBA", (R, R), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    rng = np.random.default_rng(42)
    for i in range(26):
        x = rng.uniform(44, R - 44)
        h = rng.uniform(340, 492)
        lean = rng.uniform(-64, 64)
        base_col = (int(188 + rng.integers(0, 36)), int(142 + rng.integers(0, 36)), int(50 + rng.integers(0, 28)), 255)
        stalk_pts = []
        for k in range(12):
            t = k / 11
            stalk_pts.append((x + lean * t * t, R - h * t))
        dr.line(stalk_pts, fill=(158, 126, 46, 255), width=6)
        top = stalk_pts[-1]
        for g in range(11):
            t = 0.60 + g * 0.038
            gx = x + lean * t * t + (9 if g % 2 == 0 else -9)
            gy = R - h * t
            dr.ellipse((gx - 10, gy - 18, gx + 10, gy + 18), fill=base_col)
            dr.ellipse((gx - 4, gy - 12, gx + 4, gy + 4), fill=(242, 208, 118, 255))
        dr.line([stalk_pts[3], (stalk_pts[3][0] + rng.uniform(-64, 64), stalk_pts[3][1] - rng.uniform(22, 78))], fill=(166, 154, 66, 255), width=8)
    save_rgba(img, "wheat_stalks.png")

    # wildflowers: mixed pastel blooms with stems and leaves
    img = Image.new("RGBA", (R, R), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    rng = np.random.default_rng(43)
    palettes = [((248, 244, 226), (244, 204, 68)), ((240, 132, 122), (250, 224, 144)), ((160, 174, 250), (250, 236, 156)), ((246, 210, 244), (252, 230, 124)), ((252, 190, 96), (156, 92, 36)), ((198, 150, 250), (250, 236, 150))]
    for i in range(8):
        x = rng.uniform(66, R - 66)
        h = rng.uniform(190, 390)
        lean = rng.uniform(-56, 56)
        top = (x + lean, R - h)
        dr.line([(x, R), ((x + top[0]) * 0.5 + rng.uniform(-16, 16), (R + top[1]) * 0.5), top], fill=(56, 114, 50, 255), width=7)
        dr.ellipse((x - 52, R - h * 0.45, x - 8, R - h * 0.45 + 24), fill=(62, 126, 54, 255))
        dr.ellipse((x + 8, R - h * 0.62, x + 56, R - h * 0.62 + 24), fill=(70, 138, 60, 255))
        petal, center = palettes[i % len(palettes)]
        pr = rng.uniform(26, 42)
        for p in range(6):
            a = p / 6 * math.tau + 0.2
            px = top[0] + math.cos(a) * pr * 0.74
            py = top[1] + math.sin(a) * pr * 0.74
            dr.ellipse((px - pr * 0.56, py - pr * 0.56, px + pr * 0.56, py + pr * 0.56), fill=petal + (255,))
        dr.ellipse((top[0] - pr * 0.34, top[1] - pr * 0.34, top[0] + pr * 0.34, top[1] + pr * 0.34), fill=center + (255,))
    save_rgba(img, "wildflower.png")

    # fern frond
    img = Image.new("RGBA", (R, R), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    for f in range(7):
        x0 = 76 + f * 60
        lean = -140 + f * 46
        pts = []
        for k in range(18):
            t = k / 17
            pts.append((x0 + lean * t * t, R - 440 * t + (0 if f < 4 else 26)))
        dr.line(pts, fill=(44, 100, 46, 255), width=8)
        for k in range(2, 17):
            t = k / 17
            px, py = pts[k]
            span = 68 * (1 - abs(t - 0.55) * 1.2)
            dr.line([(px, py), (px - span, py - 12)], fill=(50, 118, 52, 255), width=10)
            dr.line([(px, py), (px + span, py - 12)], fill=(60, 138, 60, 255), width=10)
    save_rgba(img, "fern_frond.png")

    # cloud puff sprite (soft white billows on transparent)
    W, H = 512, 256
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    alpha = np.zeros((H, W), dtype=np.float32)
    rng = np.random.default_rng(44)
    for _ in range(26):
        cx = rng.uniform(110, W - 110)
        cy = rng.uniform(105, 190)
        rx = rng.uniform(42, 86)
        ry = rng.uniform(26, 50)
        d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
        alpha = np.maximum(alpha, np.exp(-d * 2.1))
    noise = fbm(512, 8, 4, seed=45)[:H, :W] * 0.35 + 0.65
    alpha = np.clip(alpha * noise * 1.35 - 0.12, 0, 1)
    top = np.clip((190 - yy) / 160, 0, 1)
    rgb = np.stack([0.93 + 0.07 * top, 0.95 + 0.05 * top, np.ones_like(top)], axis=-1)
    rgba = np.concatenate([rgb, alpha[..., None] * 0.82], axis=-1)
    save(rgba, "cloud_puff.png")

    # tileable cloud noise map for the sky shader
    c = fbm(512, 5, 6, 0.55, seed=46)
    c2 = fbm(512, 13, 4, seed=47)
    cloud = np.clip((c * 0.72 + c2 * 0.28 - 0.32) * 1.9, 0, 1)
    skyc = np.stack([cloud, cloud * 0.98 + 0.02 * c2, np.clip(cloud * 1.05, 0, 1)], axis=-1)
    save(skyc, "sky_clouds.png")

    # star field (tileable)
    stars = np.zeros((512, 512, 3), dtype=np.float32)
    rng = np.random.default_rng(48)
    for _ in range(900):
        x = int(rng.integers(0, 512)); y = int(rng.integers(0, 512))
        b = rng.random() ** 2.2
        size = 1 if rng.random() < 0.86 else 2
        col = np.array([0.86 + 0.14 * rng.random(), 0.9 + 0.1 * rng.random(), 1.0], dtype=np.float32) * (0.35 + b * 0.95)
        for dy in range(size):
            for dx in range(size):
                stars[(y + dy) % 512, (x + dx) % 512] = np.maximum(stars[(y + dy) % 512, (x + dx) % 512], col)
    dust = np.stack([fbm(512, 4, 4, seed=49), fbm(512, 5, 4, seed=50), fbm(512, 6, 4, seed=51)], axis=-1)
    stars += np.clip((dust - 0.5) * 0.22, 0, 1) * np.array([0.3, 0.26, 0.5], dtype=np.float32)
    save(stars, "stars.png")

    # moon disc texture (RGBA with craters)
    W2 = 256
    yy, xx = np.mgrid[0:W2, 0:W2].astype(np.float32)
    dx = (xx - W2 / 2) / (W2 / 2)
    dy = (yy - W2 / 2) / (W2 / 2)
    r = np.sqrt(dx * dx + dy * dy)
    disc = np.clip((0.94 - r) * 30.0, 0, 1)
    crater = fbm(W2, 6, 4, seed=52)
    rgb = np.stack([0.86 + 0.12 * crater, 0.9 + 0.1 * crater, np.full_like(crater, 1.0)], axis=-1)
    for _ in range(14):
        cx = rng.uniform(-0.6, 0.6); cy = rng.uniform(-0.6, 0.6); cr = rng.uniform(0.04, 0.14)
        d2 = (dx - cx) ** 2 + (dy - cy) ** 2
        mark = np.clip(1.0 - d2 / (cr * cr), 0, 1) * 0.3
        rgb *= (1.0 - mark[..., None] * 0.55)
    rgba = np.concatenate([rgb, disc[..., None]], axis=-1)
    save(rgba, "moon.png")


def save_rgba(img: Image.Image, name: str) -> None:
    img.save(os.path.join(OUT, name), optimize=True)


def main() -> None:
    gen_grounds()
    gen_details()
    gen_cards()
    files = sorted(os.listdir(OUT))
    print(f"generated {len(files)} textures in {OUT}")
    for f in files:
        print(" ", f, os.path.getsize(os.path.join(OUT, f)) // 1024, "KB")


if __name__ == "__main__":
    main()
