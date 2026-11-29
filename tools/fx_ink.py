"""把战斗特效序列帧调成全游戏的四色：墨黑、朱红、赭黄、宣纸白（原来是西式奇幻的金光、紫气、白闪）。

    python3 tools/fx_ink.py

从 tools/fx_src/ 里的原图出，写到 art/fx/。明暗和透明度照原样，只换颜色；
发光的柔边（半透明的亮色）收淡，看着像墨溅、朱砂笔触，不像灯光。需要 Pillow、numpy。
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/fx_src"
OUT = ROOT / "art/fx"
INK, RED, OCHRE, PAPER = (26, 21, 18), (176, 42, 30), (206, 150, 62), (248, 236, 206)
JADE, TEAL, GREY = (72, 128, 104), (188, 216, 186), (96, 88, 80)
# 每种特效的色阶：[(明暗 0~1, 颜色), ...]
SLASH = [(0.0, INK), (0.35, INK), (0.55, RED), (0.8, RED), (1.0, PAPER)]
HIT = [(0.0, INK), (0.3, INK), (0.6, RED), (0.85, OCHRE), (1.0, PAPER)]
DUST = [(0.0, INK), (0.5, GREY), (1.0, (196, 184, 164))]
FIRE = [(0.0, INK), (0.3, (96, 24, 16)), (0.55, RED), (0.8, OCHRE), (1.0, PAPER)]
HEAL = [(0.0, (30, 58, 48)), (0.5, JADE), (1.0, TEAL)]
CURSE = [(0.0, INK), (0.55, (52, 44, 40)), (0.85, (120, 34, 26)), (1.0, RED)]
BLESS = [(0.0, (96, 62, 22)), (0.5, OCHRE), (1.0, PAPER)]
MAP = {
    "sword_slash": SLASH, "heavy_cleave": SLASH, "claw_swipe": SLASH, "thrust": SLASH,
    "crit_hit": HIT, "hit_spark": HIT, "blunt_hit": HIT, "ground_slam": DUST, "poof": DUST, "step_dust": DUST,
    "explosion": FIRE, "burning": FIRE, "heal": HEAL, "cursed": CURSE, "blessing": BLESS, "stunned": BLESS,
}


def recolor(img: Image.Image, ramp: list) -> Image.Image:
    a = np.asarray(img.convert("RGBA")).astype(np.float32)
    lum = (a[..., 0] * 0.35 + a[..., 1] * 0.5 + a[..., 2] * 0.15) / 255
    xs = [p[0] for p in ramp]
    out = np.zeros_like(a)
    for c in range(3):
        out[..., c] = np.interp(lum, xs, [p[1][c] for p in ramp])
    alpha = a[..., 3] / 255
    # 半透明的柔光收淡，实的部分更实：边缘像墨迹
    out[..., 3] = np.clip((alpha - 0.12) / 0.6, 0, 1) * 255
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def main() -> None:
    for name, ramp in MAP.items():
        recolor(Image.open(SRC / f"{name}.png"), ramp).save(OUT / f"{name}.png")
        print(name)


if __name__ == "__main__":
    main()
