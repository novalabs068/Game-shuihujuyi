"""从地面原图（tools/tiles_src/xiangguosi.png）调色出各季节、地貌的地面图集和过渡边。

    python tools/tile_variants.py

原图的草绿、土橙太艳，和全游戏的宣纸、水墨不搭，所以先按 TONE 压低饱和度再用。
输出：
    art/tiles/xiangguosi.png 平原（草绿压暗成灰绿、土路压成赭黄）
    art/tiles/snow.png    雪地：草地变雪、土路变踩实的雪路、水结冰、菜地和石板落一层雪
    art/tiles/loess.png   黄土山地：草地变成干枯的黄草
    art/tiles/edges_<名字>.png  过渡边：草（土）从格子边上参差地探进路、石板、水里，见 edges()
图集是一行 12 个 64×64 的图块，顺序同 SceneData.TERRAIN 的 tile 序号。需要 Pillow、numpy。
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
TILE = 64
GRASS = [0, 4, 5, 9, 10]
DIRT = [1, 7]
WATER = [2]
FARM = [6]
STONE = [8, 11]


def luminance(a: np.ndarray) -> np.ndarray:
    return (a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11) / 255


def recolor(tile: np.ndarray, base: tuple, contrast: float) -> np.ndarray:
    """按原图的明暗，把图块换成以 base 为主色的颜色（保留纹理）。"""
    lum = luminance(tile)
    k = 1 + (lum - lum.mean()) * contrast
    out = tile.copy()
    for c in range(3):
        out[..., c] = np.clip(base[c] * k, 0, 255)
    return out


def mix(tile: np.ndarray, color: tuple, amount: float) -> np.ndarray:
    out = tile.copy()
    for c in range(3):
        out[..., c] = tile[..., c] * (1 - amount) + color[c] * amount
    return out


def variant(atlas: np.ndarray, rules: dict) -> np.ndarray:
    out = atlas.copy()
    for index, fn in rules.items():
        x = index * TILE
        out[:, x:x + TILE] = fn(atlas[:, x:x + TILE])
    return out


# 原图调色：图块序号 → (主色, 明暗对比)。对比越小，草地越平静、小人越突出
TONE = {
    **{i: ((112, 132, 72), 0.75) for i in GRASS},
    **{i: ((170, 138, 96), 0.8) for i in DIRT},
    2: ((74, 112, 128), 0.9),
    **{i: ((150, 146, 136), 0.85) for i in STONE},
}
CELL = 16
EDGE_VARIANTS = 4


def ragged(rng: np.random.Generator, depth: tuple, n: int = CELL) -> np.ndarray:
    """一条参差的边：每列探进去几像素，相邻两列最多差 1；两头都收在中间值，左右格接得上。"""
    mid = (depth[0] + depth[1]) // 2
    out = np.full(n, mid)
    for i in range(1, n - 1):
        out[i] = np.clip(out[i - 1] + rng.integers(-1, 2), depth[0], depth[1])
    for k in range(1, depth[1] - depth[0] + 1):
        out[n - 1 - k] = np.clip(out[n - 1 - k], mid - k, mid + k)
    return out


def edges(atlas: np.ndarray, seed: int) -> np.ndarray:
    """过渡边图集：一行 EDGE_VARIANTS 个变化，每格 16×16。
    三组（草→路、草→水、土→石板），每组 8 行：上、右、下、左四条边，再是左上、右上、右下、左下四个角。"""
    rng = np.random.default_rng(seed)
    groups = [(0, (2, 5), False), (0, (2, 5), True), (1, (1, 3), False)]
    out = np.zeros((CELL * 8 * len(groups), CELL * EDGE_VARIANTS, 4), np.float32)
    for g, (tile, depth, bank) in enumerate(groups):
        src = atlas[:, tile * TILE:(tile + 1) * TILE]
        mean = src[..., :3].mean(axis=(0, 1))
        for v in range(EDGE_VARIANTS):
            ox, oy = rng.integers(0, TILE - CELL, 2)
            tex = src[oy:oy + CELL, ox:ox + CELL].copy()
            for row in range(8):
                cell = np.zeros((CELL, CELL, 4), np.float32)
                if row < 4:
                    d = ragged(rng, depth)
                    for x in range(CELL):
                        cell[:d[x], x] = tex[:d[x], x]
                        # 草的外沿压一道深色，像有厚度；水边再多一道泥岸和一线浅浪
                        cell[d[x], x, :3] = mean * 0.62
                        cell[d[x], x, 3] = 255 if bank else 150
                        if bank:
                            cell[d[x] + 1, x] = (104, 84, 60, 255)
                            cell[d[x] + 2, x] = (196, 212, 208, 120)
                    cell = np.rot90(cell, -row)
                else:
                    r = (depth[0] + depth[1]) / 2
                    for y in range(CELL):
                        for x in range(CELL):
                            q = (x + 0.5) ** 2 + (y + 0.5) ** 2
                            if q <= r * r:
                                cell[y, x] = tex[y, x]
                            elif q <= (r + 1) ** 2:
                                cell[y, x, :3] = mean * 0.62
                                cell[y, x, 3] = 255 if bank else 150
                            elif bank and q <= (r + 2) ** 2:
                                cell[y, x] = (104, 84, 60, 255)
                    cell = np.rot90(cell, -(row - 4))
                yy = (g * 8 + row) * CELL
                out[yy:yy + CELL, v * CELL:(v + 1) * CELL] = cell
    return out


def main() -> None:
    raw = np.asarray(Image.open(ROOT / "tools/tiles_src/xiangguosi.png").convert("RGBA")).astype(np.float32)
    atlas = variant(raw, {i: (lambda t, s=s: recolor(t, s[0], s[1])) for i, s in TONE.items()})
    Image.fromarray(atlas.astype(np.uint8), "RGBA").save(ROOT / "art/tiles/xiangguosi.png")
    edge_sets = {"xiangguosi": atlas}
    snow = {i: (lambda t: recolor(t, (224, 228, 232), 0.6)) for i in GRASS}
    snow.update({i: (lambda t: recolor(t, (176, 166, 158), 0.8)) for i in DIRT})
    snow.update({i: (lambda t: recolor(t, (176, 206, 226), 0.6)) for i in WATER})
    snow.update({i: (lambda t: mix(t, (232, 236, 242), 0.6)) for i in FARM})
    snow.update({i: (lambda t: mix(t, (230, 234, 240), 0.4)) for i in STONE})
    loess = {i: (lambda t: recolor(t, (178, 154, 106), 0.8)) for i in GRASS}
    loess.update({i: (lambda t: recolor(t, (152, 120, 82), 0.8)) for i in DIRT})
    loess.update({i: (lambda t: mix(t, (120, 96, 70), 0.25)) for i in FARM})
    for name, rules in [("snow", snow), ("loess", loess)]:
        out = variant(atlas, rules).astype(np.uint8)
        Image.fromarray(out, "RGBA").save(ROOT / f"art/tiles/{name}.png")
        edge_sets[name] = out.astype(np.float32)
        print(f"art/tiles/{name}.png")
    for i, (name, a) in enumerate(edge_sets.items()):
        Image.fromarray(edges(a, 11 + i).astype(np.uint8), "RGBA").save(ROOT / f"art/tiles/edges_{name}.png")
        print(f"art/tiles/edges_{name}.png")


if __name__ == "__main__":
    main()
