#!/usr/bin/env python3
"""把江湖大地图放大成高清：map_compose.py 拼好的 1 倍整图（art/inbox/jianghu_1x.png，6144×3072）
用 Real-ESRGAN（realesrgan-x4plus，适合水墨）放大到 2 倍，切成块写进 art/maps/jianghu/，并改 data/maps/ch1.tres 的分块参数。

    REALESRGAN=<realesrgan-ncnn-vulkan 所在目录> python3 tools/map_hd.py

Real-ESRGAN 命令行版从 https://github.com/xinntao/Real-ESRGAN/releases 下载（realesrgan-ncnn-vulkan-*-macos.zip，目录里要有 models/）。
游戏里地图大小不变（6144×3072），每块管 1024×512 的地方、图是 2048×1024 像素（TILE_SCALE 倍）：手机、平板放大 1.5～2 倍也清楚；
块切小了，屏幕附近载入的图总像素和原来差不多。整图按块放大时四周多带一圈（PAD），拼回去看不出接缝；宣纸纹按原图补回（art_hd.regrain）。需要 numpy、Pillow。
"""
import os
import re
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

import art_hd

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "art/inbox/jianghu_1x.png"
OUT = ROOT / "art/maps/jianghu"
MAP_TRES = ROOT / "data/maps/ch1.tres"
## 一块底图管多大的地方（地图坐标），和图比地图坐标放大几倍
TILE = (1024, 512)
TILE_SCALE = 2
## 看全图用的缩略图（全图浏览最大约 1200 宽，平板上 2 倍也够）
OVERVIEW = (3072, 1536)
## 每次送去放大的一块（1 倍像素）和四周多带的边
CHUNK = 768
PAD = 48


def upscale(src: Image.Image, esr: Path) -> Image.Image:
    w, h = src.size
    out = Image.new("RGB", (w * TILE_SCALE, h * TILE_SCALE))
    with tempfile.TemporaryDirectory() as tmp:
        for y in range(0, h, CHUNK):
            for x in range(0, w, CHUNK):
                box = (max(x - PAD, 0), max(y - PAD, 0), min(x + CHUNK + PAD, w), min(y + CHUNK + PAD, h))
                src.crop(box).save(f"{tmp}/in.png")
                subprocess.run([str(esr / "realesrgan-ncnn-vulkan"), "-i", f"{tmp}/in.png", "-o", f"{tmp}/out.png",
                                "-n", "realesrgan-x4plus", "-m", str(esr / "models")], check=True, capture_output=True)
                big = Image.open(f"{tmp}/out.png").convert("RGB")
                big = big.resize(((box[2] - box[0]) * TILE_SCALE, (box[3] - box[1]) * TILE_SCALE), Image.LANCZOS)
                # 放大会把宣纸的纤维纹抹平，按原图补回颗粒（见 art_hd.regrain）
                piece = src.crop(box)
                big = Image.fromarray(art_hd.regrain(np.asarray(big).astype(np.float32), art_hd.flat_std(piece), f"map{x},{y}", 1.0).astype(np.uint8))
                k = TILE_SCALE
                inner = ((x - box[0]) * k, (y - box[1]) * k, (min(x + CHUNK, w) - box[0]) * k, (min(y + CHUNK, h) - box[1]) * k)
                out.paste(big.crop(inner), (x * k, y * k))
                print(f"放大 {x},{y}")
    return out


def main() -> None:
    esr = Path(os.environ.get("REALESRGAN", ""))
    if not (esr / "realesrgan-ncnn-vulkan").exists():
        raise SystemExit("设 REALESRGAN 环境变量指向 realesrgan-ncnn-vulkan 所在目录")
    src = Image.open(SOURCE).convert("RGB")
    hd = upscale(src, esr)
    for f in OUT.glob("*.jpg"):
        f.unlink()
    tw, th = TILE[0] * TILE_SCALE, TILE[1] * TILE_SCALE
    for y in range(0, hd.height, th):
        for x in range(0, hd.width, tw):
            hd.crop((x, y, x + tw, y + th)).save(OUT / f"{y // th}_{x // tw}.jpg", quality=92, subsampling=0)
    hd.resize(OVERVIEW, Image.LANCZOS).save(OUT / "overview.jpg", quality=92)
    t = MAP_TRES.read_text()
    t = re.sub(r"(?m)^(tile_size|tile_scale) = .*\n", "", t)
    t = t.replace('tile_dir = "res://art/maps/jianghu/"\n', f'tile_dir = "res://art/maps/jianghu/"\ntile_size = Vector2i({TILE[0]}, {TILE[1]})\ntile_scale = {TILE_SCALE}\n')
    MAP_TRES.write_text(t)
    print("已输出", OUT)


if __name__ == "__main__":
    main()
