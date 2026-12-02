"""人物小图（场景里走的、战斗里站的）和绝招里的物件图的高清图：Cursor 画的原图 → art/characters、art/battle、
art/skill 下的 PNG。

    python3 tools/sprite_hd.py                 # 在项目根目录跑，全部
    python3 tools/sprite_hd.py battle lin_chong   # 只出一张

原图 art/source/<characters|battle>/<id>.jpg 是用本机 Cursor 命令行（agent -p -f）调它的 GenerateImage 画的：
第一张参考图是旧像素小人（先模糊放大，免得照抄像素颗粒），第二张是这个人的版画立绘（定年纪、长相、衣着），
要求同样的姿势、朝向、全身，白底。打坐的样子（*_sit）拿这个人站着的高清图当第二张参考。
这里扣掉白底、裁到人，按旧像素小人的高度放大 SCALE 倍（宽度跟着比例走，兵器伸出去就宽一点），
底边中点对齐。旧小人的尺寸记在 art/source/<kind>/sizes.json。
绝招物件（art/skill：火炮、连环马、青龙、酒坛、柳树）同样做法，参考图只有旧像素图；柳树只留最大的一棵，
连环马是 HORSE_FRAMES 帧奔跑动画，新图画的一排四匹马切开各当一帧。游戏里由 HdArt.of 标回旧尺寸显示。
需要 Pillow、numpy。
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

import art_pipeline

ROOT = Path(__file__).resolve().parent.parent
KINDS = ("characters", "battle", "skill")
## 横排几帧的动画图：一张图上画了几个，切开各占一格
FRAMES = {"chain_horse": 4}
## 和 HdArt.SCALE 一致：场景里人物放大 2 倍、平板约 2 倍屏，一共 4 倍刚好一比一
SCALE = 4


def largest_part(fig: Image.Image) -> Image.Image:
    """只留不透明区域里最大的一块（去掉旁边多画的小东西）。遮罩先缩小再找连通块，快。"""
    k = max(1, max(fig.size) // 256)
    small = np.asarray(fig.getchannel("A").resize((fig.width // k, fig.height // k))) > 20
    h, w = small.shape
    label = np.zeros((h, w), np.int32)
    best, best_n, cur = 0, 0, 0
    for y0, x0 in zip(*np.nonzero(small)):
        if label[y0, x0]:
            continue
        cur += 1
        label[y0, x0] = cur
        stack, n = [(y0, x0)], 0
        while stack:
            y, x = stack.pop()
            n += 1
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and small[yy, xx] and not label[yy, xx]:
                        label[yy, xx] = cur
                        stack.append((yy, xx))
        if n > best_n:
            best, best_n = cur, n
    if cur <= 1:
        return fig
    # 主体旁边细碎的叶子、毛边也留着：最大块往外扩一圈内的都算
    keep = Image.fromarray(((label == best) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
    keep = keep.resize(fig.size)
    out = np.asarray(fig).copy()
    out[..., 3] = np.where(np.asarray(keep) > 0, out[..., 3], 0)
    return Image.fromarray(out)


def split_frames(fig: Image.Image, count: int) -> list[Image.Image]:
    """横排的几个东西按中间的空列切开，各自裁到自己。"""
    a = np.asarray(fig)[..., 3] > 20
    cols = a.sum(axis=0)
    w = fig.width
    cuts = [0]
    for i in range(1, count):
        guess = w * i // count
        lo, hi = guess - w // (count * 3), guess + w // (count * 3)
        cuts.append(lo + int(np.argmin(cols[lo:hi])))
    cuts.append(w)
    return [fig.crop((cuts[i], 0, cuts[i + 1], fig.height)).crop(fig.crop((cuts[i], 0, cuts[i + 1], fig.height)).getbbox()) for i in range(count)]


def fit(fig: Image.Image, old: tuple[int, int]) -> Image.Image:
    h = old[1] * SCALE
    w = round(fig.width * h / fig.height)
    fig = fig.resize((w, h), Image.LANCZOS)
    cw = max(old[0] * SCALE, -(-w // SCALE) * SCALE)
    out = Image.new("RGBA", (cw, h))
    out.alpha_composite(fig, ((cw - w) // 2, 0))
    return out


def build(src: Image.Image, old: tuple[int, int], name: str = "") -> Image.Image:
    fig = art_pipeline.remove_background(src)
    if name in FRAMES:
        n = FRAMES[name]
        parts = [p.crop(p.getbbox()) for p in (largest_part(q) for q in split_frames(fig, n))]
        cell = (old[0] // n, old[1])
        # 每帧一样高（取最高的那匹），宽按格子；比格子宽就缩一点
        top = max(p.height for p in parts)
        out = Image.new("RGBA", (cell[0] * SCALE * n, cell[1] * SCALE))
        k = cell[1] * SCALE / top
        for i, p in enumerate(parts):
            k2 = min(k, cell[0] * SCALE / p.width)
            p = p.resize((round(p.width * k2), round(p.height * k2)), Image.LANCZOS)
            out.alpha_composite(p, (i * cell[0] * SCALE + (cell[0] * SCALE - p.width) // 2, cell[1] * SCALE - p.height))
        return out
    fig = largest_part(fig)
    fig = fig.crop(fig.getbbox())
    # 画布宽取 SCALE 的整数倍，标回旧尺寸时不出小数
    return fit(fig, old)


def main() -> None:
    kinds = [sys.argv[1]] if len(sys.argv) > 1 else KINDS
    only = set(sys.argv[2:])
    for kind in kinds:
        sizes = json.loads((ROOT / "art" / "source" / kind / "sizes.json").read_text())
        (ROOT / "art" / kind).mkdir(exist_ok=True)
        for name, old in sizes.items():
            if only and name not in only:
                continue
            src = ROOT / "art" / "source" / kind / f"{name}.jpg"
            if not src.exists():
                print("缺原图", kind, name)
                continue
            out = build(Image.open(src), tuple(old), name)
            out.save(ROOT / "art" / kind / f"{name}.png", optimize=True)
            print(f"{kind}/{name}: {tuple(old)} → {out.size}")


if __name__ == "__main__":
    main()
