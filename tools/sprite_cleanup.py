# 注意：人物小图已改成高清插画（tools/sprite_hd.py 出到 art/characters、art/battle），art/pixel 下的像素小人已删除；
# 这个脚本只留作当初怎么切像素小人的记录，跑出来的图游戏不再用。
"""清理像素小人、建筑、摆件图里切图留下的毛病（直接改图，可以反复跑）。

    python3 tools/sprite_cleanup.py

1. 碎块：切图时带进来的隔壁物件残片——和主体不相连、又小又贴着图边的块删掉，再裁掉空白。
   本来就该分开的东西（火花、烟、法宝）写在 KEEP 里不删。
2. 白洞：弓弦和手臂之间等封闭处没抠掉的纯白底，挖成透明。白衣、雪、纸这些本来就是白的写在 WHITE_OK 里。
需要 Pillow、numpy。
"""

from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent / "art/pixel"
KEEP = {"ling_zhen", "yin_bing", "da_huai_shu", "hero_biaoshi_sit"}
WHITE_OK = {"wang_lun", "wang_dingliu", "zhu_gui", "song_shu_snow", "cao_duo_snow", "old_monk", "bai_sheng", "hero_daoshi_f",
    "hero_daoshi_f_sit", "gongsun_sheng", "jiang_men_shen", "cao_zheng", "shui_guo_tan", "lu_wei", "gao_shi_lan", "jiu_bao", "qiao_fu", "shi_en",
    "lei_tai", "cha_fang", "yao_pu", "bu_zhuang", "cai_lou", "zhai_yuan", "liang_pu", "da_dian", "hall", "dong_chao"}
# 战斗小人按 2 倍切，白洞大小也翻几倍
MIN_WHITE = {"characters": 5, "battle": 14, "buildings": 12, "props": 8}


def blobs(mask: np.ndarray, eight: bool) -> list[list[tuple[int, int]]]:
    h, w = mask.shape
    seen = np.zeros_like(mask)
    steps = [(0, 1), (1, 0), (0, -1), (-1, 0)] + ([(1, 1), (1, -1), (-1, 1), (-1, -1)] if eight else [])
    out = []
    for y0, x0 in zip(*np.nonzero(mask)):
        if seen[y0, x0]:
            continue
        seen[y0, x0] = True
        q, blob = deque([(y0, x0)]), []
        while q:
            y, x = q.popleft()
            blob.append((y, x))
            for dy, dx in steps:
                b, a = y + dy, x + dx
                if 0 <= b < h and 0 <= a < w and mask[b, a] and not seen[b, a]:
                    seen[b, a] = True
                    q.append((b, a))
        out.append(blob)
    return out


def clean(path: Path) -> str:
    img = np.array(Image.open(path).convert("RGBA"))
    name, folder = path.stem, path.parent.name
    notes = []
    if name not in KEEP:
        parts = sorted(blobs(img[..., 3] > 40, True), key=len)
        for blob in parts[:-1]:
            # 主体的一成半以上不算碎块（比如分开站的两件东西）
            if len(blob) < len(parts[-1]) * 0.15:
                for y, x in blob:
                    img[y, x] = 0
                notes.append(f"碎块{len(blob)}")
    if name not in WHITE_OK:
        white = (img[..., 3] > 40) & (img[..., :3].min(axis=2) >= 238)
        for blob in blobs(white, False):
            if len(blob) >= MIN_WHITE[folder]:
                # 连带挖掉洞边上一圈发灰的白（缩小时和描边混出来的）
                edge = set(blob)
                for y, x in blob:
                    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                        b, a = y + dy, x + dx
                        if 0 <= b < img.shape[0] and 0 <= a < img.shape[1] and img[b, a, :3].min() >= 190:
                            edge.add((b, a))
                for y, x in edge:
                    img[y, x] = 0
                notes.append(f"白洞{len(blob)}")
    if notes:
        out = Image.fromarray(img, "RGBA")
        out.crop(out.getbbox()).save(path)
    return f"{folder}/{name}: {' '.join(notes)}" if notes else ""


def main() -> None:
    for folder in MIN_WHITE:
        for path in sorted((ROOT / folder).glob("*.png")):
            line = clean(path)
            if line:
                print(line)


if __name__ == "__main__":
    main()
