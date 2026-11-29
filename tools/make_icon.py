"""把 art/inbox/app_icon_linchong_red.png（整幅的版画：林冲风雪山神庙的背影，红披风、亮蓝雪夜）做成游戏图标。

    python tools/make_icon.py [原图]

输出：
    icon.png                       512×512，Godot 项目图标（整幅画裁成圆角方块，细墨边）
    art/icon/android_192.png       安卓桌面图标
    art/icon/adaptive_bg_432.png   安卓自适应图标的背景层：整幅画缩在中间，四周用画边补满
    art/icon/adaptive_fg_432.png   安卓自适应图标的前景层：透明（画都在背景层里）
自适应图标会被手机裁成圆形或圆角方形，只保留中间约 2/3，所以要把整幅画缩进这个圈里，
不然枪尖、山神庙和脚会被裁掉。需要 Pillow。
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "art/inbox/app_icon_linchong_red.png"
INK = (30, 28, 26, 255)
ADAPTIVE = 432       # 自适应图标边长，手机只露出中间 288 的圆
ADAPTIVE_ART = 0.64  # 整幅画在自适应图标里占的比例：枪尖、靴子都刚好在圆里
ADAPTIVE_DOWN = 4    # 整幅画往下挪几个像素，枪尖离圆边远一点
# 缩小后的画四边各有多少像素只有天和雪（没有人、枪、庙），补边只用这些
EDGE_LEFT, EDGE_RIGHT, EDGE_TOP, EDGE_BOTTOM = 32, 5, 10, 9


def _bounce(i: int, n: int, lo: int, hi: int) -> int:
    """画外的坐标换成画边 lo（起头）或 hi（末尾）这么宽的一条里来回反弹的坐标，不会照到人。"""
    if i < 0:
        k = (-i - 1) % (2 * lo)
        return k if k < lo else 2 * lo - 1 - k
    if i >= n:
        k = (i - n) % (2 * hi)
        return n - 1 - (k if k < hi else 2 * hi - 1 - k)
    return i


def extend(art: Image.Image) -> Image.Image:
    """把整幅画缩到自适应图标中间，四周用画边的天和雪补满（平时看不到，滑动桌面时可能露一点）。"""
    n = round(ADAPTIVE * ADAPTIVE_ART)
    small = art.resize((n, n), Image.LANCZOS)
    left = (ADAPTIVE - n) // 2
    top = left + ADAPTIVE_DOWN
    out = Image.new("RGBA", (ADAPTIVE, ADAPTIVE))
    src, dst = small.load(), out.load()
    for y in range(ADAPTIVE):
        sy = _bounce(y - top, n, EDGE_TOP, EDGE_BOTTOM)
        for x in range(ADAPTIVE):
            dst[x, y] = src[_bounce(x - left, n, EDGE_LEFT, EDGE_RIGHT), sy]
    return out


def main() -> None:
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else SOURCE
    art = Image.open(src).convert("RGBA")
    side = min(art.size)
    art = art.crop(((art.width - side) // 2, (art.height - side) // 2, (art.width + side) // 2, (art.height + side) // 2))
    (ROOT / "art/icon").mkdir(exist_ok=True)

    size = 512
    pic = art.resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=96, fill=255)
    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    icon.paste(pic, (0, 0), mask)
    ImageDraw.Draw(icon).rounded_rectangle((3, 3, size - 4, size - 4), radius=94, outline=INK, width=8)
    icon.save(ROOT / "icon.png")
    icon.resize((192, 192), Image.LANCZOS).save(ROOT / "art/icon/android_192.png")

    extend(art).save(ROOT / "art/icon/adaptive_bg_432.png")
    Image.new("RGBA", (ADAPTIVE, ADAPTIVE), (0, 0, 0, 0)).save(ROOT / "art/icon/adaptive_fg_432.png")
    print("icon.png、art/icon/ 已生成")


if __name__ == "__main__":
    main()
