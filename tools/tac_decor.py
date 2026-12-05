"""战棋背景装点：Cursor 画的白底水墨原图 → art/tactics/decor/<种类>.png（白底、裁到物件）。

    python3 tools/tac_decor.py              # 在项目根目录跑，全部
    python3 tools/tac_decor.py bush fence   # 只出几张

原图用 tools/gen_scene.sh tac_deco_<种类> 1:1 出到 art/inbox/（提示词在 art/prompts/tac_deco_<种类>.txt）。
游戏里用「相乘」贴到背景上（TacDecor），所以不抠图：白的地方乘上去就是透明，墨色跟着地面颜色走。
这里只做三件事：裁掉四周的空白；接近白的地方渐变成纯白（不然乘出来有一圈方框）；整体淡一点（STRENGTH），
再缩到最长边 MAX_SIDE。需要 Pillow、numpy。
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
INBOX = ROOT / "art/inbox"
OUT = ROOT / "art/tactics/decor"
## 比这个亮（三个通道里最暗的那个）就算白底
WHITE = 238
## 从这么亮开始往白里渐变（一直到 WHITE 变成纯白），边缘才是虚的
FADE_FROM = 205
## 墨色留几成（1 是原样，小了更淡）
STRENGTH = 0.88
## 最长边多少像素：游戏里一件最大画到二三百像素宽，留一倍给平板
MAX_SIDE = 512
## 裁边时四周留多少空白
PAD = 6


def kinds() -> list[str]:
    return sorted(p.stem.removeprefix("tac_deco_") for p in INBOX.glob("tac_deco_*.*"))


def process(kind: str) -> Image.Image | None:
    src = next(iter(sorted(INBOX.glob(f"tac_deco_{kind}.*"))), None)
    if src is None:
        print(f"没有原图：tac_deco_{kind}")
        return None
    a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    low = a.min(axis=2)
    ys, xs = np.where(low < WHITE)
    if len(xs) == 0:
        print(f"整张是白的：{kind}")
        return None
    h, w = low.shape
    a = a[max(ys.min() - PAD, 0):min(ys.max() + PAD + 1, h), max(xs.min() - PAD, 0):min(xs.max() + PAD + 1, w)]
    low = a.min(axis=2)
    # 接近白的渐变成纯白；再整体往白里收一点
    t = np.clip((low - FADE_FROM) / (WHITE - FADE_FROM), 0.0, 1.0)[..., None]
    a = a * (1 - t) + 255.0 * t
    a = 255.0 - (255.0 - a) * STRENGTH
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    if max(img.size) > MAX_SIDE:
        k = MAX_SIDE / max(img.size)
        img = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS)
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for kind in sys.argv[1:] or kinds():
        img = process(kind)
        if img is not None:
            img.save(OUT / f"{kind}.png", optimize=True)
            print(f"{kind}: {img.size}")


if __name__ == "__main__":
    main()
