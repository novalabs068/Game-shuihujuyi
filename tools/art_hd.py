"""版画立绘的高清放大（tools/art_pipeline.py 调用，也可以单独对已经抠好底的立绘用）。

    REALESRGAN=<realesrgan-ncnn-vulkan 所在目录> python3 tools/art_hd.py 输入.png 输出.png [目标高度]

做法：垫白底用 Real-ESRGAN（realesrgan-x4plus-anime，平涂粗线条放大后最干净）放大颜色；透明度单独放大再收紧边缘，
扣掉边缘混进的白色（不留白边）；放大会把版画的木纹、印刷颗粒抹平，按原图平涂区的颗粒强度重新撒一层细颗粒（避开线条）。
Real-ESRGAN 命令行版从 https://github.com/xinntao/Real-ESRGAN/releases 下载（realesrgan-ncnn-vulkan-*-macos.zip）。
需要 numpy、Pillow。
"""
import os
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

## 补回的颗粒按原图强度的几成撒（放大后格子更细，全强度看着偏粗糙）
GRAIN_STRENGTH = 0.8


def esrgan_dir() -> Path | None:
    d = Path(os.environ.get("REALESRGAN", ""))
    return d if (d / "realesrgan-ncnn-vulkan").exists() else None


def flat_std(img: Image.Image) -> float:
    """平涂区（不在线条上、不太暗不太亮）的颗粒起伏有多大。"""
    gray = img.convert("L")
    a = np.asarray(gray).astype(np.float32)
    b = np.asarray(gray.filter(ImageFilter.GaussianBlur(2))).astype(np.float32)
    g = np.asarray(gray.filter(ImageFilter.FIND_EDGES)).astype(np.float32)
    m = (g < 12) & (a > 70) & (a < 245)
    return float((a - b)[m].std()) if m.sum() > 1000 else 0.0


def regrain(rgb: np.ndarray, target: float, seed: str, strength: float = GRAIN_STRENGTH) -> np.ndarray:
    """放大后的图（H×W×3，0～255）补回颗粒，让平涂区的起伏回到 target × strength；颗粒只撒在平涂区，避开线条。"""
    h, w = rgb.shape[:2]
    have = flat_std(Image.fromarray(rgb.astype(np.uint8)))
    amp = strength * max(0.0, target ** 2 - have ** 2) ** 0.5
    if amp <= 0:
        return rgb
    rng = np.random.default_rng(zlib.crc32(seed.encode()))
    n = rng.normal(0, 1, (h, w)).astype(np.float32)
    n = np.asarray(Image.fromarray(np.clip(n * 40 + 128, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))).astype(np.float32) - 128
    n /= n.std() + 1e-6
    lum = rgb.mean(axis=2)
    edges = np.asarray(Image.fromarray(lum.astype(np.uint8)).filter(ImageFilter.FIND_EDGES).filter(ImageFilter.MaxFilter(5))).astype(np.float32)
    mask = np.clip(1 - edges / 30, 0, 1) * np.clip((lum - 50) / 60, 0, 1) * np.clip((250 - lum) / 15, 0, 1)
    return np.clip(rgb + (n * amp * mask)[..., None], 0, 255)


def upscale(figure: Image.Image, height: int, esr: Path, model: str = "realesrgan-x4plus-anime", seed: str = "") -> Image.Image:
    """figure 是抠好底的 RGBA 立绘，返回高 height 的 RGBA。"""
    im = figure.convert("RGBA")
    white = Image.new("RGBA", im.size, (255, 255, 255, 255))
    white.alpha_composite(im)
    with tempfile.TemporaryDirectory() as tmp:
        white.convert("RGB").save(f"{tmp}/in.png")
        subprocess.run([str(esr / "realesrgan-ncnn-vulkan"), "-i", f"{tmp}/in.png", "-o", f"{tmp}/out.png",
                        "-n", model, "-m", str(esr / "models")], check=True, capture_output=True)
        up = Image.open(f"{tmp}/out.png").convert("RGB")
    w = round(im.width * height / im.height)
    up = up.resize((w, height), Image.LANCZOS)
    # 透明度：原图边缘羽化过 1 像素，放大后变宽，按放大倍数收紧
    k = height / im.height
    a = np.asarray(im.getchannel("A").resize((w, height), Image.BICUBIC)).astype(np.float32) / 255
    a = np.clip((a - 0.5) * (1.0 + 0.6 * k) + 0.5, 0, 1)
    # 扣白：边缘的颜色 = 真颜色 × a + 白 × (1 - a)
    rgb = np.asarray(up).astype(np.float32)
    aa = a[..., None]
    rgb = np.clip(np.where(aa > 0.02, (rgb - (1 - aa) * 255) / np.maximum(aa, 0.02), 0), 0, 255)
    rgb = regrain(rgb, flat_std(white.convert("RGB")), seed)
    out = Image.fromarray(rgb.astype(np.uint8)).convert("RGBA")
    out.putalpha(Image.fromarray((a * 255).astype(np.uint8)))
    return out


if __name__ == "__main__":
    esr = esrgan_dir()
    if esr is None:
        sys.exit("设 REALESRGAN 环境变量指向 realesrgan-ncnn-vulkan 所在目录")
    src, dst = sys.argv[1], sys.argv[2]
    h = int(sys.argv[3]) if len(sys.argv) > 3 else 1536
    upscale(Image.open(src), h, esr, seed=Path(src).stem).save(dst)
