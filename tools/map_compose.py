#!/usr/bin/env python3
"""把江湖大地图拼出来：空底图（tools/map_base.py）+ 69 处小景 → 切成 3×3 块，并算好路线写进 data/maps/ch1.tres。

    python3 tools/map_base.py && python3 tools/map_compose.py

地点的位置、大小、级别、开没开放都在 tools/map_places.json（改了就重跑这两个脚本）：
  x、y 是落脚点（红点）；size 小景边长；lift 小景中心比落脚点高 size×lift；open 开放了没有。
小景：art/inbox/map_lm_<地点>.png 或 .jpg（白纸中间一处景）。还没画的按种类拿现成的顶替（STAND_IN）。
开放的地点彩色，没开放的淡墨。做法：纸色校成纯白，正片叠底，边缘羽化融进底图。
输出：art/maps/jianghu/<行>_<列>.jpg、overview.jpg（看全图用）；ch1.tres 里的落脚点、路线、远处的地点。需要 numpy、Pillow。
"""
import heapq
import json
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
INBOX = ROOT / "art/inbox"
OUT = ROOT / "art/maps/jianghu"
MAP_TRES = ROOT / "data/maps/ch1.tres"
PAPER = np.array([.945, .922, .872], np.float32)
TILE = (2048, 1024)
OVERVIEW = (1536, 768)
FADED = .42
STAND_IN = {"京": "dongjing", "府": "yanggu", "州": "yanggu", "军": "yanggu", "县": "yanggu", "山寨": "erlongshan", "名山": "erlongshan",
            "镇寨": "kuaihuolin", "冈林": "huangnigang", "寺庙": "cangzhou", "村庄": "shizipo", "市店": "shizipo", "渡口": "shizipo"}
## 能走的路：a 在西、b 在东（路图左右两头）
ROADS = ["weizhou-shizipo", "weizhou-huazhou", "shaohua-huazhou", "huazhou-shijia", "shaohua-shijia", "shijia-dongjing",
         "shizipo-dongjing", "shizipo-kuaihuolin", "dongjing-huangnigang", "dongjing-yezhulin",
         "yezhulin-cangzhou", "dongjing-yanggu", "yanggu-cangzhou", "yanggu-jingyanggang", "huangnigang-yuncheng",
         "yuncheng-liangshan", "yuncheng-dongxi", "dongxi-shijie", "liangshan-shijie",
         "jingyanggang-liangshan", "jingyanggang-erlongshan", "liangshan-erlongshan"]
## 找路的网格
CELL = 24
PLACES = json.loads((ROOT / "tools/map_places.json").read_text())


def landmark(pid: str) -> Image.Image:
    for name in (pid, STAND_IN[PLACES[pid]["kind"]]):
        for ext in ("png", "jpg"):
            f = INBOX / f"map_lm_{name}.{ext}"
            if f.exists():
                return Image.open(f).convert("RGB")
    raise SystemExit(f"没有 {pid} 的小景")


def compose(base: np.ndarray) -> None:
    h, w = base.shape[:2]
    for pid, p in sorted(PLACES.items(), key=lambda t: t[1]["y"]):
        s = p["size"]
        lm = np.asarray(landmark(pid).resize((s, s), Image.LANCZOS), np.float32) / 255
        rim = np.concatenate([lm[:8].reshape(-1, 3), lm[-8:].reshape(-1, 3), lm[:, :8].reshape(-1, 3), lm[:, -8:].reshape(-1, 3)])
        lum = rim.mean(1)
        lm = np.clip(lm / rim[lum >= np.percentile(lum, 70)].mean(0), 0, 1)
        y, x = np.mgrid[0:s, 0:s]
        r = np.hypot(y - s / 2, x - s / 2) / s
        if not p["open"]:
            lm = 1 - FADED * (1 - (lm * .25 + lm.mean(2, keepdims=True) * .75))
        soft = np.clip((.5 - r) / .16, 0, 1)[..., None].astype(np.float32)
        lm = 1 - soft + soft * lm
        wash = (np.clip((.42 - r) / .24, 0, 1)[..., None] * .6).astype(np.float32)
        x0, y0 = p["x"] - s // 2, p["y"] - int(s * p.get("lift", .16)) - s // 2
        l, t, rr, b = max(0, -x0), max(0, -y0), s - max(0, x0 + s - w), s - max(0, y0 + s - h)
        g = base[y0 + t:y0 + b, x0 + l:x0 + rr]
        g[:] = (g * (1 - wash)[t:b, l:rr] + PAPER * wash[t:b, l:rr]) * lm[t:b, l:rr]


def road_costs(base: np.ndarray) -> np.ndarray:
    """每格走起来多费劲：海不能走，河费劲，小景绕着走（越靠中间越费劲）。"""
    h, w = base.shape[0] // CELL, base.shape[1] // CELL
    small = np.asarray(Image.fromarray((base * 255).astype("uint8")).resize((w, h), Image.BOX), float)
    cost = np.ones((h, w))
    cost[small[..., 2] - small[..., 0] > 8] = 60     # 青色的海和长江
    cost[(small[..., 0] - small[..., 2] > 45) & (np.mgrid[0:h, 0:w][1] * CELL > 1380)] = 5  # 黄河
    yy, xx = np.mgrid[0:h, 0:w] * CELL + CELL / 2
    for p in PLACES.values():
        s = p["size"]
        d = np.hypot((xx - p["x"]) / (s * .44), (yy - (p["y"] - s * p.get("lift", .16))) / (s * .40))
        cost += np.clip(1.05 - d, 0, 1) * 22
        # 地名牌子
        cost[(np.abs(xx - p["x"]) < 75) & (yy > p["y"] + 14) & (yy < p["y"] + 62)] += 14
    return cost


def find_road(cost: np.ndarray, a: dict, b: dict) -> list:
    h, w = cost.shape
    start, goal = ((p["y"] // CELL, p["x"] // CELL) for p in (a, b))
    dist, came, heap = {start: 0.0}, {}, [(0.0, start)]
    while heap:
        d, c = heapq.heappop(heap)
        if c == goal:
            break
        if d > dist[c]:
            continue
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                n = (c[0] + dy, c[1] + dx)
                if n == c or not (0 <= n[0] < h and 0 <= n[1] < w):
                    continue
                nd = d + cost[n] * math.hypot(dy, dx)
                if nd < dist.get(n, 1e18):
                    dist[n], came[n] = nd, c
                    heapq.heappush(heap, (nd, n))
    path, c = [goal], goal
    while c != start:
        c = came[c]
        path.insert(0, c)
    pts = np.array([(x * CELL + CELL / 2, y * CELL + CELL / 2) for y, x in path], float)
    pts[0], pts[-1] = (a["x"], a["y"]), (b["x"], b["y"])
    for _ in range(60):
        pts[1:-1] = (pts[:-2] + 2 * pts[1:-1] + pts[2:]) / 4
    n = max(12, int(len(pts) / 1.6))
    keep = np.unique(np.linspace(0, len(pts) - 1, n).round().astype(int))
    return [(round(float(x), 1), round(float(y), 1)) for x, y in pts[keep]]


def write_tres(roads: dict, size: tuple) -> None:
    t = MAP_TRES.read_text()
    for pid, p in PLACES.items():
        if p["open"]:
            t, n = re.subn(r'(id = &"%s"\n(?:(?!\[sub_resource).)*?map_position = )Vector2\([^)]*\)' % pid, r"\g<1>Vector2(%d, %d)" % (p["x"], p["y"]), t, count=1, flags=re.S)
            assert n == 1, pid
    t = re.sub(r"\nroad_to_next = PackedVector2Array\([^)]*\)", "", t)
    t = re.sub(r"\nlabel_position = Vector2\([^)]*\)", "", t)
    # 道路、远处地点整段重写
    t = re.sub(r'\[sub_resource type="Resource" id="[^"]+"\]\nscript = ExtResource\("(?:18_0brh0|30_far)"\)\n.*?\n\n', "", t, flags=re.S)
    t = re.sub(r'\[ext_resource [^\n]*(?:distant_place\.gd|art/maps/jianghu)[^\n]*\n', "", t)
    ext = ['[ext_resource type="Script" path="res://scripts/data/distant_place.gd" id="30_far"]',
           '[ext_resource type="Texture2D" path="res://art/maps/jianghu/overview.jpg" id="20_rc4vw"]']
    t = t.replace("\n[sub_resource", "\n".join(ext) + "\n\n[sub_resource", 1) if "\n\n[sub_resource" in t else t
    subs = []
    for q, pts in roads.items():
        a, b = q.split("-")
        flat = ", ".join(f"{v:g}" for pt in pts for v in pt)
        subs.append(f'[sub_resource type="Resource" id="road_{a}_{b}"]\nscript = ExtResource("18_0brh0")\na = &"{a}"\nb = &"{b}"\npoints = PackedVector2Array({flat})\n')
    far = [(k, p) for k, p in PLACES.items() if not p["open"]]
    for k, p in far:
        subs.append(f'[sub_resource type="Resource" id="far_{k}"]\nscript = ExtResource("30_far")\nid = &"{k}"\ndisplay_name = "{p["name"]}"\nlevel = {p["level"]}\nmap_position = Vector2({p["x"]}, {p["y"]})\n')
    head, tail = t.split("\n[resource]\n")
    tail = re.sub(r"(?m)^(size|roads|distant|tile_dir|tile_size) = .*\n", "", tail)
    ids = lambda kind, names: "Array[ExtResource(\"%s\")]([%s])" % (kind, ", ".join(f'SubResource("{n}")' for n in names))
    tail += (f"size = Vector2({size[0]}, {size[1]})\ntile_dir = \"res://art/maps/jianghu/\"\ntile_size = Vector2i({TILE[0]}, {TILE[1]})\n"
             f"roads = {ids('18_0brh0', ['road_' + q.replace('-', '_') for q in roads])}\n"
             f"distant = {ids('30_far', ['far_' + k for k, _ in far])}\n")
    MAP_TRES.write_text(head.rstrip("\n") + "\n\n" + "\n".join(subs) + "\n[resource]\n" + tail)


def main() -> None:
    base = np.asarray(Image.open(INBOX / "map_base.png").convert("RGB"), np.float32) / 255
    base = base.copy()
    cost = road_costs(base)
    compose(base)
    im = Image.fromarray((np.clip(base, 0, 1) * 255).astype("uint8"))
    OUT.mkdir(exist_ok=True)
    for y in range(0, im.height, TILE[1]):
        for x in range(0, im.width, TILE[0]):
            im.crop((x, y, x + TILE[0], y + TILE[1])).save(OUT / f"{y // TILE[1]}_{x // TILE[0]}.jpg", quality=90, subsampling=0)
    im.resize(OVERVIEW, Image.LANCZOS).save(OUT / "overview.jpg", quality=92)
    roads = {q: find_road(cost, *(PLACES[k] for k in q.split("-"))) for q in ROADS}
    write_tres(roads, im.size)
    for q, pts in roads.items():
        print(q, len(pts), int(sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))))


main()
