"""场景里的建筑（酒店、客栈、城门……）和摆件（树、井、摊子……）：从 art/source 的高清原图出游戏用的图。

    python3 tools/building_hd.py [id ...]     # 在项目根目录跑，默认全部；id 在 buildings、props 两边找

原图是用 Cursor 的出图工具照着旧像素建筑重画的高清插画（白底 JPG，约 1150 宽），
提示词要求「同样的构图、门窗台阶位置不变，只是画清楚」，所以占地、门口和旧图对得上。
每个抠掉白底、裁掉空白，缩到 widths.json 里的显示宽度 × SCALE，存成 art/<buildings|props>/<id>.png。
场景按 PropData.HD_SCALE 倍缩回显示宽度（平板约 2 倍屏上刚好一比一，手机上缩小显示）。
widths.json 是旧像素图的宽度，也就是在场景里（放大 PIXEL_SCALE 倍之前）占的宽。
开着的宝箱、雪地草垛是拿关着的宝箱、普通草垛的高清图当第二张参考画的，两张对得上。
篱笆也在这里（当普通摆件）；城墙正面、走道、矮墩、门洞暗影是一格格拼的，由 tools/city_wall_hd.py 按格子刻。
art/source 有 .gdignore，Godot 不导入、不进安装包。需要 Pillow。
"""

import json
import sys
from pathlib import Path

from PIL import Image

import art_pipeline

ROOT = Path(__file__).resolve().parent.parent
KINDS = ("buildings", "props")
## 和 PropData.HD_SCALE 一致
SCALE = 6


def build(src: Path, width: int) -> Image.Image:
    img = art_pipeline.remove_background(Image.open(src))
    w = width * SCALE
    return img.resize((w, round(img.height * w / img.width)), Image.LANCZOS)


def main() -> None:
    for kind in KINDS:
        src = ROOT / "art" / "source" / kind
        out = ROOT / "art" / kind
        widths = json.loads((src / "widths.json").read_text(encoding="utf-8"))
        ids = [i for i in sys.argv[1:] if i in widths] if sys.argv[1:] else sorted(widths)
        out.mkdir(exist_ok=True)
        for name in ids:
            img = build(src / f"{name}.jpg", widths[name])
            img.save(out / f"{name}.png", optimize=True)
            print(f"{kind}/{name}: {img.size}")


if __name__ == "__main__":
    main()
