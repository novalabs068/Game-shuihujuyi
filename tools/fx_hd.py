"""战斗特效（art/fx 的动画图，pixelfx 导出的像素序列帧）放大成 2 倍高清。

    REALESRGAN=<realesrgan-ncnn-vulkan 所在目录> python3 tools/fx_hd.py [名字...]   # 在项目根目录跑

原来的像素图留在 art/source/fx。特效几十帧一套，逐帧重画对不上前后帧，所以用 Real-ESRGAN 放大：
特效是半透明的光、烟、火，不能垫白底，颜色和透明度分开放：
  - 颜色：透明处先用邻近不透明像素的颜色填满（放大后边缘不会混进黑边、白边），再放大；
  - 透明度：当灰度图单独放大。
只放 2 倍：特效一闪而过、本身是光和烟，2 倍够清楚；大图集（爆炸 3600 宽）放 4 倍会超过手机贴图的尺寸上限、
显存也太大。图集每格大小、锚点都按旧像素算（FxSheets），游戏里 FxSprite 按 HdArt.FX_SCALE 缩回去。需要 numpy、Pillow。
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from art_hd import esrgan_dir

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art" / "source" / "fx"
OUT = ROOT / "art" / "fx"
## 和 HdArt.FX_SCALE 一致（Real-ESRGAN 固定放 4 倍，再缩到这个倍数）
SCALE = 2
MODEL = "realesrgan-x4plus-anime"
## 由 tools/fx_paint.py 画的特效
PAINTED = {"explosion", "cursed", "step_dust"}


def bleed(img: Image.Image) -> Image.Image:
    """透明像素填上邻近不透明像素的颜色（一圈圈往外扩）。"""
    a = np.asarray(img).astype(np.float32)
    rgb, alpha = a[..., :3].copy(), a[..., 3] > 0
    for _ in range(12):
        if alpha.all():
            break
        w = alpha.astype(np.float32)
        acc = np.zeros_like(rgb)
        cnt = np.zeros(w.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                acc += np.roll(rgb * w[..., None], (dy, dx), (0, 1))
                cnt += np.roll(w, (dy, dx), (0, 1))
        grow = (~alpha) & (cnt > 0)
        rgb[grow] = acc[grow] / cnt[grow][:, None]
        alpha = alpha | grow
    return Image.fromarray(rgb.astype(np.uint8))


def esrgan(img: Image.Image, esr: Path) -> Image.Image:
    with tempfile.TemporaryDirectory() as d:
        src, dst = Path(d) / "in.png", Path(d) / "out.png"
        img.convert("RGB").save(src)
        subprocess.run([str(esr / "realesrgan-ncnn-vulkan"), "-i", str(src), "-o", str(dst), "-n", MODEL, "-s", "4"],
                       check=True, capture_output=True, cwd=esr)
        return Image.open(dst).convert("RGB")


def build(name: str, esr: Path) -> None:
    img = Image.open(SRC / f"{name}.png").convert("RGBA")
    big = (img.width * SCALE, img.height * SCALE)
    rgb = esrgan(bleed(img), esr).resize(big, Image.LANCZOS)
    alpha = esrgan(Image.merge("RGB", [img.getchannel("A")] * 3), esr).convert("L").resize(big, Image.LANCZOS)
    # 透明度放大后边缘发虚，压一点对比，轮廓清楚些
    alpha = alpha.point(lambda v: max(0, min(255, round((v - 10) * 1.06))))
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    out.save(OUT / f"{name}.png", optimize=True)
    print(f"art/fx/{name}.png: {img.size} → {out.size}")


def main() -> None:
    esr = esrgan_dir()
    if esr is None:
        sys.exit("先设 REALESRGAN 环境变量（realesrgan-ncnn-vulkan 所在目录）")
    # 爆炸、中咒、扬土已改由 tools/fx_paint.py 直接画 2 倍，不再从像素图放大（不写名字时跳过，免得盖掉）
    names = sys.argv[1:] or sorted(p.stem for p in SRC.glob("*.png") if p.stem not in PAINTED)
    for name in names:
        build(name, esr)


if __name__ == "__main__":
    main()
