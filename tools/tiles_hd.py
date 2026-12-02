"""地面高清原图：用 art/source/tiles 里的材质拼出 tools/tiles_src/xiangguosi_hd.png，再交给 tile_variants.py 调色。

    python3 tools/tiles_hd.py && python3 tools/tile_variants.py     # 在项目根目录跑

材质是用 Cursor 的出图工具画的（照旧像素地面的颜色）：草地、土路、水、石面是能平铺的纹理，
菜苗是白底的一株，墙是一段能左右接的院墙正面。这里：
  - 草地、土路、水：缩成一个图块大小，再把四边和中间错开半块融一遍，平铺时看不出接缝；
  - 石板：石面上按 16 像素一格（高清下 96 像素）刻出石板缝，每块明暗略有不同；
  - 菜地：土路材质压暗做底，每格一垄、一垄四株菜苗；
  - 墙：一段墙缩成图块宽、半块高，上下摆两段（和旧图一样，每 32 像素一道瓦檐）。
图集一行 12 个图块，顺序同 SceneData.TERRAIN 的 tile 序号；每块是旧图的 K 倍（64 → 384）。需要 Pillow、numpy。
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

import art_pipeline

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "tiles"
## 每个图块的边长是旧像素图的几倍（旧图 64）
K = 6
TILE = 64 * K
CELL = 16 * K
ORDER = ["grass", "dirt", "water", "wall", "grass", "grass", "farm", "dirt", "stone", "grass", "grass", "stone"]


def seamless(img: Image.Image) -> Image.Image:
    """把一张纹理做成四方连续：错开半块的那张在四边占满、中间渐变回原图。"""
    a = np.asarray(img.convert("RGB").resize((TILE, TILE), Image.LANCZOS)).astype(np.float32)
    rolled = np.roll(a, (TILE // 2, TILE // 2), axis=(0, 1))
    t = np.linspace(0, 1, TILE)
    edge = np.minimum(t, 1 - t) * 2  # 0 在边上，1 在中间
    w = np.clip(np.minimum.outer(edge, edge) * 1.6, 0, 1)[..., None]
    return Image.fromarray((a * w + rolled * (1 - w)).astype(np.uint8))


def stone(rng: np.random.Generator) -> Image.Image:
    a = np.asarray(seamless(Image.open(SRC / "stone.jpg"))).astype(np.float32)
    n = TILE // CELL
    for gy in range(n):
        for gx in range(n):
            a[gy * CELL:(gy + 1) * CELL, gx * CELL:(gx + 1) * CELL] *= rng.uniform(0.92, 1.06)
    line = max(2, K // 2)
    for g in range(n):
        p = g * CELL
        # 石板缝：一道深色，缝的下边、右边是石板边上的一线亮
        for sl, k in ((slice(p, p + line), 0.55), (slice(p + line, p + line + 1), 1.12)):
            a[sl, :] *= k
            a[:, sl] *= k
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def farm(rng: np.random.Generator) -> Image.Image:
    soil = np.asarray(seamless(Image.open(SRC / "dirt.jpg"))).astype(np.float32) * (0.55, 0.5, 0.42)
    y = np.arange(TILE) % CELL
    # 每垄中间隆起亮一点、垄沟暗一点
    soil *= (0.8 + 0.35 * np.sin(np.pi * y / CELL))[:, None, None]
    out = Image.fromarray(np.clip(soil, 0, 255).astype(np.uint8)).convert("RGBA")
    sprout = art_pipeline.remove_background(Image.open(SRC / "sprout.jpg"))
    s = round(CELL * 0.62)
    sprout = sprout.resize((s, round(sprout.height * s / sprout.width)), Image.LANCZOS)
    n = TILE // CELL
    for gy in range(n):
        for gx in range(n):
            plant = sprout.rotate(float(rng.uniform(-25, 25)), resample=Image.BICUBIC, expand=True)
            x = gx * CELL + CELL // 2 - plant.width // 2 + int(rng.integers(-K, K + 1))
            yy = gy * CELL + CELL // 2 - plant.height // 2 + int(rng.integers(-K, K + 1))
            out.alpha_composite(plant, (max(0, x), max(0, yy)))
    return out.convert("RGB")


def wall() -> Image.Image:
    img = Image.open(SRC / "wall.jpg").convert("RGB")
    # 截一段宽:高 = 2:1（再多截一点留给接缝渐变），不然瓦檐被压扁
    img = img.crop((0, 0, min(img.width, round(img.height * 2 * 8 / 7)), img.height))
    # 左右接得上：左右两头各取一截交叉渐变
    a = np.asarray(img).astype(np.float32)
    w = a.shape[1]
    o = w // 8
    ramp = np.linspace(0, 1, o)[None, :, None]
    a[:, :o] = a[:, :o] * ramp + a[:, w - o:] * (1 - ramp)
    a = a[:, : w - o]
    half = Image.fromarray(a.astype(np.uint8)).resize((TILE, TILE // 2), Image.LANCZOS)
    out = Image.new("RGB", (TILE, TILE))
    out.paste(half, (0, 0))
    out.paste(half, (0, TILE // 2))
    return out


def main() -> None:
    rng = np.random.default_rng(7)
    made = {
        "grass": seamless(Image.open(SRC / "grass.jpg")),
        "dirt": seamless(Image.open(SRC / "dirt.jpg")),
        "water": seamless(Image.open(SRC / "water.jpg")),
        "stone": stone(rng),
        "farm": farm(rng),
        "wall": wall(),
    }
    atlas = Image.new("RGBA", (TILE * len(ORDER), TILE))
    for i, name in enumerate(ORDER):
        atlas.paste(made[name], (i * TILE, 0))
    atlas.save(ROOT / "tools" / "tiles_src" / "xiangguosi_hd.png")
    print("tools/tiles_src/xiangguosi_hd.png", atlas.size)


if __name__ == "__main__":
    main()
