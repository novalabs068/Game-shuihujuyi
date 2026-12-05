"""战棋专用地形摆件：Cursor 画的白底水墨原图 → art/tactics/props/<种类>.png（透明底，裁到物件）。

    python3 tools/tac_props.py            # 在项目根目录跑，全部
    python3 tools/tac_props.py rock tree  # 只出几张

原图用 tools/gen_scene.sh tac_prop_<种类> 1:1 出到 art/inbox/（提示词在 art/prompts/tac_prop_<种类>.txt，
水墨淡彩、约 40 度斜俯视、纯白底，和战棋的平地背景同一个画风）。
这里从四边漫水抠掉白底、只留最大的一块、裁掉空白，高度缩到 MAX_H。
雪和芦花本身是白的，KEEP_WHITE 里的不挖封闭的大块白（只抠和图边连着的白底）。
需要 Pillow、numpy。
"""

import sys
from pathlib import Path

from PIL import Image

import art_pipeline
from sprite_hd import largest_part

ROOT = Path(__file__).resolve().parent.parent
INBOX = ROOT / "art/inbox"
OUT = ROOT / "art/tactics/props"
KINDS = ["rock", "tree", "tree2", "hay", "jar", "cart", "table", "reed", "mound", "tree_snow", "hay_snow"]
KEEP_WHITE = {"reed", "tree_snow", "hay_snow"}
## 游戏里一格最宽不到 130 像素、摆件最多画一格半宽，512 高在平板上也够清楚
MAX_H = 512


def source(kind: str) -> Path | None:
    for ext in ("png", "jpg", "jpeg", "webp"):
        p = INBOX / f"tac_prop_{kind}.{ext}"
        if p.exists():
            return p
    return None


def cut(kind: str) -> Image.Image | None:
    src = source(kind)
    if src is None:
        print(f"没有原图：tac_prop_{kind}")
        return None
    keep = art_pipeline._clear_enclosed_white
    if kind in KEEP_WHITE:
        art_pipeline._clear_enclosed_white = lambda *a: None
    try:
        fig = art_pipeline.remove_background(Image.open(src))
    finally:
        art_pipeline._clear_enclosed_white = keep
    fig = largest_part(fig)
    fig = fig.crop(fig.getchannel("A").getbbox())
    if fig.height > MAX_H:
        fig = fig.resize((round(fig.width * MAX_H / fig.height), MAX_H), Image.LANCZOS)
    return fig


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for kind in sys.argv[1:] or KINDS:
        fig = cut(kind)
        if fig is not None:
            fig.save(OUT / f"{kind}.png")
            print(f"{kind}: {fig.size}")


if __name__ == "__main__":
    main()
