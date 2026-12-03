"""招募页聚义厅背景：在前排两条红纸上写对联，字直接画进图里（不再在游戏里叠文字）。

    python tools/recruit_couplets.py [--hant] [--preview 输出.png]

底图 art/source/ui/recruit_hall.jpg（空白对联，2560×1440），输出 art/ui/recruit_hall.jpg。
字用游戏里的毛笔字马善政（art/fonts/MaShanZheng.ttf），竖写；墨色用正片叠底压在红纸上，纸纹透出来。
--hant 出繁体版（「同聚義」「共結盟」，字用文楷 TC，和繁体界面的毛笔字一样），输出 art/ui/recruit_hall_hant.jpg。
--preview 时只把两条对联并排放大存一张图，不写 art/ui。
需要 Pillow、numpy。
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "ui" / "recruit_hall.jpg"
OUT = ROOT / "art" / "ui" / "recruit_hall.jpg"
FONT = ROOT / "art" / "fonts" / "MaShanZheng.ttf"
## 繁体版：马善政没有繁体字，换文楷 TC
HANT = "--hant" in sys.argv
if HANT:
    sys.argv.remove("--hant")
    OUT = ROOT / "art" / "ui" / "recruit_hall_hant.jpg"
    FONT = ROOT / "art" / "fonts" / "LXGWWenKaiTC.ttf"

## 对联：(字, 红纸中线的横坐标)，按 2560×1440 底图的像素；左边「四海…」、右边「八方…」，沿用原来的摆法
COUPLETS = [("四海英雄同聚义", 285), ("八方豪杰共结盟", 2287)]
if HANT:
    COUPLETS = [("四海英雄同聚義", 285), ("八方豪傑共結盟", 2287)]
## 第一个字的字顶、字号、相邻两个字的字顶间隔
TOP = 215
SIZE = 70
STEP = 100
## 墨色和浓淡（0~1）
INK = np.array([30, 18, 12], np.float32)
STRENGTH = 0.9


def ink_mask(size: tuple[int, int]) -> Image.Image:
    """画出字的灰度蒙版（白是有墨的地方），和底图一样大。"""
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    font = ImageFont.truetype(str(FONT), SIZE)
    for text, cx in COUPLETS:
        for i, ch in enumerate(text):
            draw.text((cx, TOP + i * STEP), ch, font=font, fill=255, anchor="mt")
    # 墨落在纸上稍微洇开一点
    return mask.filter(ImageFilter.GaussianBlur(0.8))


def compose() -> Image.Image:
    base = Image.open(SRC).convert("RGB")
    a = np.asarray(ink_mask(base.size), np.float32)[..., None] / 255.0 * STRENGTH
    rgb = np.asarray(base, np.float32)
    # 正片叠底：底色 × 墨色，纸纹跟着透出来
    out = rgb * (1 - a) + rgb * (INK / 255.0) * a
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def main() -> None:
    img = compose()
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        left = img.crop((180, 120, 390, 980))
        right = img.crop((2182, 120, 2392, 980))
        sheet = Image.new("RGB", (left.width * 2 + 20, left.height), (40, 30, 24))
        sheet.paste(left, (0, 0))
        sheet.paste(right, (left.width + 20, 0))
        sheet.save(sys.argv[2])
        return
    img.save(OUT, quality=92)
    print("写入", OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
