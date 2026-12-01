#!/usr/bin/env python3
"""拼大地图的空底图（6144×3072）：宣纸、黄河、长江、海、远山、疏林，不含地点小景。
  python3 tools/map_base.py            → art/inbox/map_base.png
素材是 art/inbox/map_bg_{hills,south,loess,plain}.jpg（每张是几件互不相连的点缀，提示词在 art/prompts/）。
地点位置读 tools/map_places.json，山和树自动避开地点、河和海。随机数种子固定，重跑结果一样。"""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
Image.MAX_IMAGE_PIXELS = None
ROOT = Path(__file__).resolve().parent.parent
INBOX = ROOT / 'art/inbox'
W, H = 6144, 3072
PAPER = np.array([.945, .922, .872])
rng = np.random.default_rng(11)
PLACES = json.loads((ROOT / 'tools/map_places.json').read_text())

COAST = [(4400,-60),(4330,180),(4480,420),(4420,620),(4700,740),(5060,760),(5330,790),(5560,680),(5800,600),(6030,690),(6080,900),(6030,1130),(5860,1330),(5790,1600),(5640,1860),(5500,2150),(5640,2400),(5800,2560),(5660,2740),(5720,2900),(5780,3140)]
YELLOW = [(-60,950),(200,900),(640,820),(700,480),(800,200),(1200,110),(1450,220),(1440,620),(1390,980),(1470,1240),(1720,1430),(2150,1450),(2480,1410),(2850,1310),(3080,1130),(3340,980),(3620,900),(3900,740),(4200,690),(4440,640)]
YANGTZE = [(-60,2760),(500,2700),(1100,2820),(1700,2600),(2250,2720),(2600,2560),(2950,2640),(3400,2680),(3800,2820),(4250,2780),(4550,2600),(4900,2540),(5200,2480),(5480,2430),(5720,2470)]


def noise(step, amp):
    n = Image.fromarray((rng.random((H // step + 3, W // step + 3)) * 255).astype('uint8'))
    return (np.asarray(n.resize((W, H), Image.BICUBIC), np.float32) / 255 - .5) * amp


def wander(pts, amp, wave):
    """过控制点的平滑曲线，再加几层不同波长的弯，看着像手画的。"""
    p = [np.array(a, float) for a in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    o = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for t in np.linspace(0, 1, max(8, int(np.hypot(*(c - b)) / 5)), endpoint=False):
            o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    o = np.array(o)
    tan = np.gradient(o, axis=0)
    nor = np.stack([-tan[:, 1], tan[:, 0]], 1) / (np.hypot(*tan.T)[:, None] + 1e-6)
    s = np.arange(len(o)) * 5.0
    off = sum(amp * k * np.sin(s / (wave * k) * 2 * math.pi + rng.random() * 7) for k in (1, .5, .2))
    # 弯的强弱沿河变化，免得像正弦波
    off *= .45 + .55 * np.abs(np.sin(s / (wave * 3.7) + rng.random() * 7))
    return o + nor * off[:, None], nor


def strokes(line, layers, color, width, gap):
    """断断续续、粗细不匀的墨线。先画在两倍大的遮罩上（同色一层），最后缩小叠上去，边才不毛。"""
    rgb, alpha = color[:3], color[3]
    if rgb not in layers:
        m = Image.new('L', (W * 2, H * 2))
        layers[rgb] = (m, ImageDraw.Draw(m))
    draw = layers[rgb][1]
    i = 0
    while i < len(line) - 8:
        n = int(rng.integers(40, 150))
        pts = [tuple(q * 2) for q in line[i:i + n + 1:4]]
        w = max(2, int(round(width * 2 * rng.uniform(.7, 1.2))))
        if len(pts) > 1:
            draw.line(pts, fill=int(alpha * rng.uniform(.7, 1)), width=w, joint='curve')
        i += n // 4 * 4 + (int(rng.integers(0, 10)) if rng.random() < gap else 0)


def soft(mask, r):
    s = 4
    m = mask.resize((W // s, H // s), Image.BILINEAR).filter(ImageFilter.GaussianBlur(r / s))
    return np.asarray(m.resize((W, H), Image.BICUBIC), np.float32)[..., None] / 255


def main():
    grain = (noise(500, .035) + noise(90, .016) + noise(9, .010) + noise(3, .012))[..., None]
    base = np.ones((H, W, 3), np.float32) * PAPER.astype(np.float32) + grain
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    tint = lambda m, c: base.__isub__(m[..., None] * np.array(c, np.float32))
    tint(np.clip((1700 - xx) / 1700, 0, 1) * np.clip((2300 - yy) / 900, 0, 1) * (1 + noise(260, .9)), [.005, .045, .115])
    tint(np.clip((yy - 2300) / 800, 0, 1) * np.clip((5900 - xx) / 600, 0, 1) * (1 + noise(260, .9)), [.07, .015, .035])
    tint(np.clip((600 - yy) / 700, 0, 1) * np.clip((xx - 1500) / 800, 0, 1) * (1 + noise(260, .9)), [.03, .02, .0])
    del xx, yy

    # 海：近岸浅、远处深，岸边两道淡水线
    coast, cn = wander(COAST, 9, 120)
    sea = Image.new('L', (W, H))
    ImageDraw.Draw(sea).polygon([tuple(q) for q in coast] + [(W + 99, 3200), (W + 99, -99)], fill=255)
    edge = np.asarray(sea.filter(ImageFilter.GaussianBlur(2)), np.float32)[..., None] / 255
    near, far = soft(sea, 60), soft(sea, 260)
    col = np.array([.80, .865, .865]) - np.clip(far - .5, 0, 1) * np.array([.22, .13, .10]) + np.clip(1 - near, 0, .5) * .10
    base[:] = base * (1 - edge * .95) + (col + grain * 1.3 + noise(300, .03)[..., None]) * edge * .95

    # 河：两岸淡墨、河心留亮
    rivers = []
    for pts, body, bank, w0, w1, amp, wave in (
            (YELLOW, (.86, .79, .655), (120, 92, 56), 17, 28, 11, 330),
            (YANGTZE, (.70, .815, .825), (70, 112, 128), 24, 42, 13, 400)):
        line, nor = wander(pts, amp, wave)
        k = np.linspace(0, 1, len(line))
        half = (w0 + (w1 - w0) * k) / 2 * (1 + .18 * np.sin(np.arange(len(line)) / 37) + .1 * np.sin(np.arange(len(line)) / 13))
        a, b = line + nor * half[:, None], line - nor * half[:, None]
        m = Image.new('L', (W, H))
        dm = ImageDraw.Draw(m)
        for i in range(len(line)):
            dm.ellipse([*(line[i] - half[i]), *(line[i] + half[i])], fill=255)
        e = np.asarray(m.filter(ImageFilter.GaussianBlur(1.5)), np.float32)[..., None] / 255
        inner = soft(m, 7)
        e *= (1 - np.clip(edge * 1.2 - .2, 0, 1))
        base[:] = base * (1 - e) + (np.array(body) + np.clip(inner - .55, 0, 1) * .22 + grain) * e
        wet = np.clip(soft(m, 16) - e, 0, 1) * .35 * (1 - edge)
        base -= wet * (np.array([1, 1, 1]) - np.array(body)) * .9
        rivers.append((m, a, b, line, nor, half, bank))
    im = Image.fromarray((np.clip(base, 0, 1) * 255).astype('uint8'))
    sea_px = sea.load()
    inside = lambda q: 0 <= q[0] < W and 0 <= q[1] < H and sea_px[int(q[0]), int(q[1])] > 0
    ink = {}
    for m, a, b, line, nor, half, bank in rivers:
        land = np.array([not inside(q) for q in line])
        a, b, line2, nor2, half2 = a[land], b[land], line[land], nor[land], half[land]
        strokes(a, ink, (*bank, 190), 3, .5)
        strokes(b, ink, (*bank, 190), 3, .5)
        for f in (-.45, .05, .5):
            q = line2 + nor2 * (half2 * f)[:, None]
            strokes(q[int(rng.integers(0, 60)):], ink, (*bank, 48), 1.6, 1)
    strokes(coast, ink, (74, 108, 124, 200), 3.6, .45)
    for off, al in ((-15, 85), (-34, 50), (-60, 26)):
        strokes(coast + cn * off, ink, (74, 108, 124, al), 2, .9)

    for rgb, (m, _) in ink.items():
        im.paste(Image.new('RGB', (W, H), rgb), (0, 0), m.resize((W, H), Image.LANCZOS))

    # 点缀：自动避开地点、河、海，和彼此
    B = np.asarray(im, np.float32) / 255
    water = Image.new('L', (W // 8, H // 8))
    for m in [sea] + [r[0] for r in rivers]:
        s = m.resize((W // 8, H // 8), Image.BOX).point(lambda v: 255 if v > 10 else 0).filter(ImageFilter.MaxFilter(5))
        water = Image.composite(Image.new('L', s.size, 255), water, s)
    wet = np.asarray(water) > 0

    def cells(name, rows, cols):
        src = Image.open(INBOX / f'map_bg_{name}.jpg').convert('RGB')
        g = np.asarray(src.convert('L'), float)
        out = []
        for r in range(rows):
            for c in range(cols):
                x0, x1, y0, y1 = src.width * c // cols, src.width * (c + 1) // cols, src.height * r // rows, src.height * (r + 1) // rows
                ink = g[y0:y1, x0:x1] < 246
                ys, xs = np.where(ink.sum(1) > 2)[0], np.where(ink.sum(0) > 2)[0]
                out.append(src.crop((x0 + max(0, xs[0] - 6), y0 + max(0, ys[0] - 6), x0 + min(x1 - x0, xs[-1] + 6), y0 + min(y1 - y0, ys[-1] + 6))))
        return out
    hills, south, loess, plain = cells('hills', 2, 3), cells('south', 2, 3), cells('loess', 2, 3), cells('plain', 3, 3)
    trees, reeds, clouds, waves = plain[:3], plain[3:5], plain[5:7], plain[7:9]
    boxes = [(p['x'], p['y'] - p['size'] * .12, p['size'] * .44, p['size'] * .40, False) for p in PLACES.values()]

    def free(x, y, rx, ry, pad, on_sea=False):
        X0, X1, Y0, Y1 = (int(v) // 8 for v in (x - rx * .9, x + rx * .9, y - ry * .9, y + ry * .9))
        part = wet[max(0, Y0):max(0, Y1), max(0, X0):max(0, X1)]
        if on_sea:
            if x + rx > W or not all(inside(q) for q in ((x - rx, y), (x + rx, y), (x, y - ry), (x, y + ry))):
                return False
        elif part.any():
            return False
        for bx, by, brx, bry, soft_box in boxes:
            k = pad if soft_box else 1.0
            if ((x - bx) / (rx + brx) / k) ** 2 + ((y - by) / (ry + bry) / k) ** 2 < 1:
                return False
        return True

    def put(src, x, y, w, alpha):
        s = src.resize((w, int(w * src.height / src.width)), Image.LANCZOS)
        if rng.random() < .5:
            s = s.transpose(Image.FLIP_LEFT_RIGHT)
        a = np.asarray(s, np.float32) / 255
        a = np.clip(a / .985, 0, 1)
        h, w = a.shape[:2]
        # 四边再化一道，免得素材切边露出来
        ex = np.minimum(np.arange(w), np.arange(w)[::-1]) / (w * .10)
        ey = np.minimum(np.arange(h), np.arange(h)[::-1]) / (h * .10)
        fade = (np.clip(ex, 0, 1)[None] * np.clip(ey, 0, 1)[:, None])[..., None] * alpha
        a = 1 - fade * (1 - a)
        X, Y = int(x - w / 2), int(y - h / 2)
        l, t, r, b = max(0, -X), max(0, -Y), w - max(0, X + w - W), h - max(0, Y + h - H)
        if r > l and b > t:
            B[Y + t:Y + b, X + l:X + r] *= a[t:b, l:r]

    def scatter(kinds, area, size, alpha, n, pad, on_sea=False):
        x0, y0, x1, y1 = area
        got = []
        for _ in range(n):
            x, y, w = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(*size)
            src = kinds[int(rng.integers(len(kinds)))]
            rx, ry = w * .46, w * .46 * src.height / src.width
            if free(x, y, rx, ry, pad, on_sea):
                boxes.append((x, y, rx, ry, True))
                got.append((y, src, x, int(w)))
        for y, src, x, w in sorted(got, key=lambda g: g[0]):
            put(src, x, y, w, alpha * rng.uniform(.85, 1.1))
        return len(got)
    # (哪种, 范围, 大小, 浓淡, 试几次, 彼此间隔：小于 1 就允许叠成山脉)
    print('黄土', scatter(loess[2:3], (-60, -20, 700, 800), (420, 560), .42, 60, .8),
          scatter(loess[:2] + loess[3:5], (-80, 900, 1300, 2000), (340, 520), .36, 400, .80),
          scatter(loess[:2] + loess[3:5], (760, 250, 1420, 1250), (320, 460), .42, 300, .75))
    print('太行', scatter(hills, (1480, 120, 2650, 1330), (300, 460), .40, 500, .70))
    print('燕山', scatter(hills, (2300, -30, 4350, 520), (300, 460), .38, 400, .75))
    print('秦岭', scatter(hills, (-80, 1900, 1900, 2330), (380, 560), .45, 500, .62))
    print('山东', scatter(hills, (4350, 800, 5950, 1900), (280, 400), .36, 500, .80))
    print('江南', scatter(south, (-80, 2780, 5650, 3120), (320, 520), .60, 900, .62))
    print('荆湖', scatter(south, (-80, 2330, 2500, 2700), (320, 480), .52, 500, .72))
    print('淮南', scatter(south, (2100, 2080, 2950, 2560), (280, 380), .42, 200, .95))
    print('疏林', scatter(trees, (1500, 1500, 5600, 2650), (190, 260), .50, 300, 1.35),
          scatter(trees, (2500, 560, 4300, 1400), (180, 240), .45, 200, 1.4))
    print('芦苇', scatter(reeds, (3700, 1750, 4450, 2500), (190, 240), .55, 80, 1.3))
    print('浪', scatter(waves, (4300, 0, 6144, 3072), (260, 380), .60, 400, 1.15, True))
    print('云', scatter(clouds, (200, 100, 5600, 3000), (240, 330), .55, 160, 1.7))
    Image.fromarray((np.clip(B, 0, 1) * 255).astype('uint8')).save(INBOX / 'map_base.png')


main()
