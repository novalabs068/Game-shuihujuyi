"""开始界面背景：在梁山泊水墨的杏黄旗上写「替天行道」，字直接画进图里（不再在游戏里叠文字）。

    python tools/title_flag.py [--preview 输出.png]

底图 art/source/ui/title_bg.jpg（空白旗面，2560×1440），输出 art/ui/title_bg.jpg。
字用游戏里的毛笔字马善政（art/fonts/MaShanZheng.ttf）：右一行「替天」、左一行「行道」，
墨色用正片叠底压在旗面上，旗布的纹理和褶皱能透出来，像写在旗上。
--preview 时只把旗子附近放大存一张图，不写 art/ui。
需要 Pillow、numpy。
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "ui" / "title_bg.jpg"
OUT = ROOT / "art" / "ui" / "title_bg.jpg"
FONT = ROOT / "art" / "fonts" / "MaShanZheng.ttf"

## 两行字：(字, 这一行中线的横坐标)，按 2560×1440 底图的像素
COLUMNS = [("替天", 2426), ("行道", 2334)]
## 字顶的纵坐标、字号、上下两个字的间距（负数是挤紧一点）
TOP = 296
SIZE = 84
GAP = -6
## 旗面略往右下斜，字跟着转一点（度，逆时针为正），绕旗面中心转
TILT = -3.0
CENTER = (2380, 366)
## 墨色和浓淡（0~1）
INK = np.array([38, 24, 16], np.float32)
STRENGTH = 0.86


def ink_mask(size: tuple[int, int]) -> Image.Image:
    """画出字的灰度蒙版（白是有墨的地方），和底图一样大。"""
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    font = ImageFont.truetype(str(FONT), SIZE)
    for text, cx in COLUMNS:
        y = TOP
        for ch in text:
            draw.text((cx, y), ch, font=font, fill=255, anchor="mt")
            y += SIZE + GAP
    mask = mask.rotate(TILT, resample=Image.BICUBIC, center=CENTER)
    # 墨落在布上稍微洇开一点
    return mask.filter(ImageFilter.GaussianBlur(0.8))


def compose() -> Image.Image:
    base = Image.open(SRC).convert("RGB")
    a = np.asarray(ink_mask(base.size), np.float32)[..., None] / 255.0 * STRENGTH
    rgb = np.asarray(base, np.float32)
    # 正片叠底：底色 × 墨色，布纹跟着透出来
    inked = rgb * (INK / 255.0)
    out = rgb * (1 - a) + inked * a
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def main() -> None:
    img = compose()
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        img.crop((2200, 180, 2560, 560)).resize((720, 760), Image.LANCZOS).save(sys.argv[2])
        return
    img.save(OUT, quality=92)
    print("写入", OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
