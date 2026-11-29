"""把图标原图里的林冲拉高：肩以上和山神庙不动，肩以下慢慢拉长，腿拉得最多，再在左边补天和雪凑回正方形。

    python tools/icon_stretch.py    读 art/inbox/app_icon_linchong_red_raw.png，写 art/inbox/app_icon_linchong_red.png

之后跑 tools/make_icon.py 生成各尺寸图标。需要 Pillow、numpy。
"""

from pathlib import Path

import numpy as np
from PIL import Image

INBOX = Path(__file__).resolve().parent.parent / "art/inbox"
SIZE = 1024
# （原图的行, 那一行拉长几倍），中间平滑过渡；最后几行是靴子底下的雪，拉长当下边的余量
STRETCH = [(0, 1), (380, 1), (470, 1.08), (720, 1.1), (790, 1.3), (960, 1.25), (995, 1), (1004, 1), (1012, 3), (1023, 3)]


def horizon(pic: np.ndarray, x: int) -> int:
    """这一列从上往下第一处变成雪地的行（连续 25 行都偏米白，免得认成雪花）。"""
    col = pic[:, x:x + 6].mean(1)
    snow = (col[:, 0] > 150) & (col[:, 2] < 235) & (col[:, 0] > col[:, 2] - 10)
    return next(y for y in range(len(snow) - 25) if snow[y:y + 25].all())


def main() -> None:
    src = np.array(Image.open(INBOX / "app_icon_linchong_red_raw.png").convert("RGB")).astype(float)
    scale = np.interp(np.arange(SIZE), [s[0] for s in STRETCH], [s[1] for s in STRETCH])
    edges = np.concatenate([[0], np.cumsum(scale)])
    height = int(round(edges[-1]))
    pos = np.interp(np.arange(height) + 0.5, edges, np.arange(SIZE + 1)) - 0.5
    row = np.clip(np.floor(pos).astype(int), 0, SIZE - 2)
    mix = np.clip(pos - row, 0, 1)[:, None, None]
    tall = src[row] * (1 - mix) + src[row + 1] * mix

    # 左边补的部分：天直接镜像；雪坡镜像后再往下错，让坡线顺着接下去
    pad = height - SIZE
    start = horizon(tall, 0)
    slope = (start - horizon(tall, 100)) / 100
    sky = int(start - slope * pad - 12)
    left = np.zeros((height, pad, 3))
    for d in range(pad):
        rows = np.abs(np.arange(height) - int(round(2 * slope * (d + 0.5))))
        left[:, pad - 1 - d] = tall[rows, d]
        left[:sky, pad - 1 - d] = tall[:sky, d]
    out = np.concatenate([left, tall], 1).clip(0, 255).astype(np.uint8)
    Image.fromarray(out).resize((SIZE, SIZE), Image.LANCZOS).save(INBOX / "app_icon_linchong_red.png")


if __name__ == "__main__":
    main()
