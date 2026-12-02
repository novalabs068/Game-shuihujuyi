"""都城城墙的高清拼接件：城墙正面、城墙顶走道、便门矮墩、门洞暗影（art/props/city_*.png）。

    python3 tools/city_wall_hd.py     # 在项目根目录跑

尺寸和旧像素版（tools/city_gate.py）一样，只是每边大 K 倍：城墙正面 64×42（垛口 9 + 檐 4 + 墙身 29，
每 16 一个垛口、垛口宽 10），左右能接着平铺；城墙顶 16×16 上下平铺；矮墩 32 宽（俯视台面 16 + 正面）。
砖面用 art/source/tiles/brick.jpg（Cursor 画的灰砖墙正面），垛口、檐线、描边由这里按格子刻。
场景按 PropData.HD_SCALE 倍缩回去，摆法见 LocationView._build_city_wall。需要 Pillow、numpy。
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "props"
## 和 PropData.HD_SCALE 一致
K = 6
INK = np.array([44, 45, 48], np.float32)
## 旧图一块砖 8 像素宽；生成图里一块砖大约这么宽（像素），按这个比例缩
BRICK_SRC = 150


def brick(width: int, height: int, tone: float = 1.0) -> np.ndarray:
    """一片砖面，宽 width（左右能接）、高 height，单位是高清像素。"""
    img = Image.open(ROOT / "art" / "source" / "tiles" / "brick.jpg").convert("RGB")
    k = 8 * K / BRICK_SRC
    w, h = round(width / k), round(height / k)
    # 从生成图中间截（四边常带一点暗角）；宽度在 w 附近找一个让右边正好接上左边的（砖缝对齐），
    # 截下来平铺就没有接缝，再缩到要的宽
    full = np.asarray(img).astype(np.float32)
    x0, y0 = max(0, (img.width - int(w * 1.15) - 12) // 2), max(0, (img.height - h) // 2)
    rows = full[y0:y0 + min(img.height, h)]
    probe = rows[:, x0:x0 + 12]
    widest = min(int(w * 1.15), img.width - x0 - 12)
    best = min(range(min(int(w * 0.85), widest - 1), widest), key=lambda s: np.abs(rows[:, x0 + s:x0 + s + 12] - probe).mean())
    a = rows[:, x0:x0 + best]
    out = np.asarray(Image.fromarray(a.astype(np.uint8)).resize((width, height), Image.LANCZOS)).astype(np.float32)
    return out * tone


def band(a: np.ndarray, y0: int, y1: int, color) -> None:
    """把 y0..y1 行按砖面的明暗染成 color（保留纹理）。"""
    lum = a[y0:y1, :, :3].mean(axis=2, keepdims=True) / 110
    a[y0:y1, :, :3] = np.clip(np.array(color, np.float32) * lum, 0, 255)


def front() -> np.ndarray:
    W, H = 64 * K, 42 * K
    a = np.zeros((H, W, 4), np.float32)
    a[:, :, :3] = brick(W, H)
    a[:, :, 3] = 255
    line = K // 2
    # 垛口：每 16 一个、宽 10；垛口之间透明
    for x0 in range(0, W, 16 * K):
        a[:9 * K, x0 + 10 * K:x0 + 16 * K, 3] = 0
        band(a, 0, 9 * K, (122, 119, 112))
        a[:9 * K, x0:x0 + line, :3] = INK
        a[:9 * K, x0 + 10 * K - line:x0 + 10 * K, :3] = INK
    a[:line, :, :3] = INK
    # 檐：深、亮、中、深四道
    for i, c in enumerate([(84, 82, 79), (132, 128, 120), (108, 105, 99), (56, 56, 58)]):
        band(a, (9 + i) * K, (10 + i) * K, c)
    a[H - line:, :, :3] = INK
    a[:, :, 3] = np.where(a[:, :, 3] > 0, 255, 0)
    return a


def top() -> np.ndarray:
    """竖墙的走道（俯视）：两边是垛口墙顶，中间铺石板；上下平铺，每 16 一个垛口。"""
    W = H = 16 * K
    a = np.zeros((H, W, 4), np.float32)
    a[:, :, :3] = brick(W, H, 1.15)
    a[:, :, 3] = 255
    line = K // 2
    for y in range(H):
        merlon = y < 10 * K
        for x0, x1 in ((0, 4 * K), (12 * K, W)):
            a[y, x0:x1, :3] *= 1.18 if merlon else 0.7
    a[:, :line, :3] = INK
    a[:, W - line:, :3] = INK
    for x in (4 * K - line, 12 * K):
        a[:, x:x + line, :3] = INK * 1.1
    a[:line, :4 * K, :3] = INK
    a[:line, 12 * K:, :3] = INK
    a[10 * K - line:10 * K, :4 * K, :3] = INK
    a[10 * K - line:10 * K, 12 * K:, :3] = INK
    return a


def pier(wall: np.ndarray) -> np.ndarray:
    """便门矮墩：上面 16 高的俯视台面，下面接城墙正面（去掉垛口）的前 32 宽。"""
    W, DECK = 32 * K, 16 * K
    body = wall[9 * K:, :W].copy()
    a = np.zeros((DECK + body.shape[0], W, 4), np.float32)
    a[DECK:] = body
    a[:DECK, :, :3] = brick(W, DECK, 1.15)
    a[:DECK, :, 3] = 255
    line = K // 2
    rim = 4 * K
    a[:rim, :, :3] *= 1.15
    a[DECK - rim:DECK, :, :3] *= 1.15
    a[:DECK, :rim, :3] *= 1.15
    a[:DECK, W - rim:, :3] *= 1.15
    for sl in (np.s_[:line, :], np.s_[:, :line], np.s_[:, W - line:]):
        a[sl][..., :3] = INK
    return a


def gate_dark() -> np.ndarray:
    """门洞里的暗影（画在地上、人脚底下）：上半是半圆，越往下越浅。"""
    n = 44 * K
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) + 0.5
    r = n / 2
    inside = np.where(y < r, np.clip(r - np.hypot(x - r, r - y) + 0.5, 0, 1), 1)
    q = (n - y) / n
    a = np.zeros((n, n, 4), np.float32)
    a[..., :3] = (16, 15, 18)
    a[..., 3] = np.minimum(235, 255 * (0.35 + 0.6 * q)) * inside
    return a


def save(a: np.ndarray, name: str) -> None:
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").save(OUT / name, optimize=True)
    print(f"art/props/{name}: {a.shape[1]}×{a.shape[0]}")


def main() -> None:
    wall = front()
    save(wall, "city_wall.png")
    save(top(), "city_wall_top.png")
    save(pier(wall), "city_pier.png")
    save(gate_dark(), "city_gate_dark.png")


if __name__ == "__main__":
    main()
