"""程序画的水墨序列帧特效：爆炸（轰天雷）、中咒、走路扬土。直接按 2 倍画，不是像素图放大。

    python3 tools/fx_paint.py [explosion cursed step_dust]   # 在项目根目录跑，不写名字就全出

原来这三套是 pixelfx 的像素特效放大来的（tools/fx_hd.py），红圆球、小方块，和高清插画放在一起显得粗糙。
这里用噪声画墨团：边缘被噪声啃得参差，像宣纸上洇开的墨；边上一圈更深（水墨干后墨积在边上）。
颜色只用全游戏的四色：墨黑、朱红、赭黄、宣纸白（扬土用土色）。
图集的格子大小、帧数、每行几帧、锚点都和旧图一样（按旧像素算，见 scripts/ui/fx_sheets.gd、map_actor.gd），
所以游戏代码不用改；画出来是 HdArt.FX_SCALE（2）倍大小。需要 numpy、Pillow。
"""

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "fx"
## 和 HdArt.FX_SCALE 一致
SCALE = 2

INK = np.array((26, 21, 18), np.float32)
RED = np.array((176, 42, 30), np.float32)
DEEP_RED = np.array((104, 22, 16), np.float32)
OCHRE = np.array((206, 150, 62), np.float32)
PAPER = np.array((248, 236, 206), np.float32)
SMOKE = np.array((70, 62, 56), np.float32)
EARTH = np.array((150, 128, 96), np.float32)
EARTH_DARK = np.array((96, 80, 60), np.float32)

## 噪声底图边长（可平铺）
NOISE_SIZE = 256


def make_noise(seed: int) -> np.ndarray:
    """可平铺的云状噪声，0~1：白噪声在频域里按 1/f 压掉高频。"""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((NOISE_SIZE, NOISE_SIZE))
    f = np.fft.fftfreq(NOISE_SIZE)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    spec = np.fft.fft2(white) / k ** 1.6
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    n = (n - n.min()) / (n.max() - n.min())
    return n.astype(np.float32)


NOISE = make_noise(7)
FINE = make_noise(11)


def sample(field: np.ndarray, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """双线性取噪声（坐标按噪声格子算，超出边界就平铺）。"""
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    fx = x - x0
    fy = y - y0
    s = NOISE_SIZE
    a = field[y0 % s, x0 % s]
    b = field[y0 % s, (x0 + 1) % s]
    c = field[(y0 + 1) % s, x0 % s]
    d = field[(y0 + 1) % s, (x0 + 1) % s]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


class Canvas:
    """一帧画布：颜色预乘透明度，按「盖上去」叠。"""

    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), np.float32)
        self.a = np.zeros((h, w), np.float32)

    def over(self, x0: int, y0: int, color: np.ndarray, alpha: np.ndarray) -> None:
        """在 (x0, y0) 起盖一块：color 是 (h, w, 3) 或单色，alpha 是 (h, w)。"""
        h, w = alpha.shape
        x1, y1 = min(self.w, x0 + w), min(self.h, y0 + h)
        sx, sy = max(0, -x0), max(0, -y0)
        x0, y0 = max(0, x0), max(0, y0)
        if x1 <= x0 or y1 <= y0:
            return
        al = alpha[sy:sy + y1 - y0, sx:sx + x1 - x0]
        col = color if color.ndim == 1 else color[sy:sy + y1 - y0, sx:sx + x1 - x0]
        dst_rgb = self.rgb[y0:y1, x0:x1]
        dst_a = self.a[y0:y1, x0:x1]
        dst_rgb[:] = col * al[..., None] + dst_rgb * (1 - al[..., None])
        dst_a[:] = al + dst_a * (1 - al)

    def image(self) -> Image.Image:
        a = np.clip(self.a, 0, 1)
        rgb = np.where(a[..., None] > 1e-4, self.rgb / np.maximum(a[..., None], 1e-4), 0)
        out = np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8)
        return Image.fromarray(out, "RGBA")


def blob(cv: Canvas, cx: float, cy: float, r: float, color, alpha: float, seed: float,
         rough: float = 0.45, rim: float = 0.35, squash: float = 1.0, grain: float = 0.25,
         heat=None) -> None:
    """一团洇开的墨：边缘被噪声啃得参差，边上一圈更深。
    rough 边缘参差多少，rim 边圈加深多少，squash 竖向压扁，grain 墨里的颗粒；
    heat 给了就是一个 (颜色序列) 函数：按到中心的远近取色（火团中间亮、外圈暗）。"""
    if r < 0.6 or alpha <= 0.003:
        return
    pad = r * (1 + rough) + 2
    x0, y0 = int(math.floor(cx - pad)), int(math.floor(cy - pad * squash))
    x1, y1 = int(math.ceil(cx + pad)) + 1, int(math.ceil(cy + pad * squash)) + 1
    ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    dx = (xs + 0.5 - cx) / r
    dy = (ys + 0.5 - cy) / (r * squash)
    d = np.sqrt(dx * dx + dy * dy)
    # 噪声跟着团的大小走：团越大纹理越舒展，但不会糊成一片
    f = 3.2
    ox, oy = seed * 37.1, seed * 91.7
    n = sample(NOISE, dx * f * 6 + ox, dy * f * 6 + oy) - 0.5
    d = d + n * rough * 2.2
    inside = 1 - smoothstep(1 - 0.12 - 1.5 / r, 1.0, d)
    if not inside.any():
        return
    ring = smoothstep(0.55, 0.95, d) * inside
    g = sample(FINE, xs * 0.9 + ox, ys * 0.9 + oy)
    a = inside * (1 - rim) + ring * rim * 2.0
    a = a * (1 - grain + grain * 2 * g)
    a = np.clip(a * alpha, 0, 1)
    if heat is not None:
        col = heat(np.clip(d, 0, 1))
    else:
        col = np.asarray(color, np.float32)
    cv.over(x0, y0, col, a)


def ramp(stops: list):
    """按 0~1 取色的色阶函数。"""
    xs = [s[0] for s in stops]

    def f(t: np.ndarray) -> np.ndarray:
        return np.dstack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)]).astype(np.float32)

    return f


def stroke(cv: Canvas, x0: float, y0: float, x1: float, y1: float, w0: float, w1: float, color, alpha: float,
           seed: float) -> None:
    """一笔两头粗细不同的墨线（墨星、爆开的笔触），边缘带一点飞白。"""
    lx, hx = int(min(x0, x1) - max(w0, w1) - 2), int(max(x0, x1) + max(w0, w1) + 3)
    ly, hy = int(min(y0, y1) - max(w0, w1) - 2), int(max(y0, y1) + max(w0, w1) + 3)
    ys, xs = np.mgrid[ly:hy, lx:hx].astype(np.float32) + 0.5
    vx, vy = x1 - x0, y1 - y0
    ln2 = max(vx * vx + vy * vy, 1e-4)
    t = np.clip(((xs - x0) * vx + (ys - y0) * vy) / ln2, 0, 1)
    px, py = x0 + vx * t, y0 + vy * t
    dist = np.sqrt((xs - px) ** 2 + (ys - py) ** 2)
    width = (w0 + (w1 - w0) * t) * 0.5
    a = 1 - smoothstep(width - 0.8, width + 0.6, dist)
    dry = sample(FINE, t * 40 + seed * 13, dist * 0.6 + seed * 7)
    a = a * np.clip(0.55 + dry * 0.9 - t * 0.35, 0, 1) * alpha
    cv.over(lx, ly, np.asarray(color, np.float32), a)


def sheet(frames: list, cols: int) -> Image.Image:
    w, h = frames[0].size
    rows = math.ceil(len(frames) / cols)
    out = Image.new("RGBA", (w * cols, h * rows), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        out.paste(fr, ((i % cols) * w, (i // cols) * h))
    return out


# ======== 爆炸（凌振「轰天雷」、火攻全体） ========
## 和 FxSheets 一致：每帧 300×240（旧像素），每行 12 帧，66 帧，30 帧/秒，锚点（地面）(150, 196)
EXP_FRAME = (300, 240)
EXP_COLS = 12
EXP_COUNT = 66
EXP_ANCHOR = (150, 196)

FIRE = ramp([(0.0, PAPER), (0.25, OCHRE), (0.55, RED), (0.85, DEEP_RED), (1.0, INK)])
EMBER = ramp([(0.0, OCHRE), (0.4, RED), (0.8, DEEP_RED), (1.0, INK)])


def explosion() -> Image.Image:
    s = SCALE
    W, H = EXP_FRAME[0] * s, EXP_FRAME[1] * s
    gx, gy = EXP_ANCHOR[0] * s, EXP_ANCHOR[1] * s
    rng = np.random.default_rng(3)
    # 火团：从炸点往外、往上冲，越往后越冷（颜色从白黄转红转墨）
    fire = []
    for i in range(26):
        ang = rng.uniform(-math.pi * 0.95, -math.pi * 0.05)
        sp = rng.uniform(40, 170) * s
        fire.append(dict(a=ang, sp=sp, r0=rng.uniform(8, 14) * s, r1=rng.uniform(18, 32) * s,
                         life=rng.uniform(0.35, 0.6), seed=rng.uniform(0, 100), delay=rng.uniform(0, 0.05)))
    # 墨烟：火团冷下去后翻上来的烟，烟柱往上、顶上摊开
    smoke = []
    for i in range(22):
        top = i < 12
        ang = rng.uniform(-math.pi * 0.85, -math.pi * 0.15)
        smoke.append(dict(a=ang, sp=rng.uniform(30, 90) * s, rise=rng.uniform(55, 95) * s if top else rng.uniform(10, 35) * s,
                          spread=rng.uniform(-45, 45) * s if top else rng.uniform(-80, 80) * s,
                          r0=rng.uniform(12, 18) * s, r1=rng.uniform(24, 36) * s if top else rng.uniform(18, 28) * s,
                          birth=rng.uniform(0.06, 0.3), seed=rng.uniform(0, 100), dark=rng.uniform(0.55, 0.9)))
    # 土块：抛物线飞出去落地
    debris = []
    for i in range(18):
        ang = rng.uniform(-math.pi * 0.92, -math.pi * 0.08)
        debris.append(dict(vx=math.cos(ang) * rng.uniform(140, 330) * s, vy=math.sin(ang) * rng.uniform(220, 420) * s,
                           r=rng.uniform(2.2, 5.5) * s, seed=rng.uniform(0, 100)))
    # 墨星：开头一下往外射的笔触
    rays = []
    for i in range(18):
        ang = -math.pi * (i + rng.uniform(-0.3, 0.3)) / 17
        rays.append(dict(a=ang, ln=rng.uniform(70, 135) * s, w=rng.uniform(4, 9) * s, seed=rng.uniform(0, 100)))
    # 火星：往上飘、一闪一闪
    embers = [dict(x=rng.uniform(-80, 80) * s, vy=rng.uniform(40, 110) * s, sway=rng.uniform(4, 14) * s,
                   birth=rng.uniform(0.1, 0.55), life=rng.uniform(0.25, 0.45), r=rng.uniform(1.2, 2.4) * s,
                   seed=rng.uniform(0, 100)) for _ in range(26)]

    cx, cy = gx, gy - 34 * s  # 炸点在地面上方一点
    frames = []
    for f in range(EXP_COUNT):
        t = f / 30.0
        u = f / (EXP_COUNT - 1)
        cv = Canvas(W, H)
        # 地上一圈扬土，扁的，往外推开
        if t < 1.5:
            k = min(1.0, t / 0.6)
            rr = (30 + 90 * (1 - (1 - k) ** 3)) * s
            fade = 1 - smoothstep(0.5, 1.5, np.float32(t))
            for j in range(22):
                ang = j / 22 * math.tau
                blob(cv, gx + math.cos(ang) * rr * 0.85, gy + math.sin(ang) * rr * 0.18, (22 + 12 * k) * s,
                     EARTH, 0.32 * float(fade), j * 3.1 + 5, rough=0.7, rim=0.1, squash=0.45, grain=0.4)
        # 墨烟（在火后面）
        for p in smoke:
            age = t - p["birth"]
            if age <= 0:
                continue
            k = 1 - math.exp(-age * 2.2)
            x = cx + math.cos(p["a"]) * p["sp"] * k + p["spread"] * k * k * 0.5
            y = cy + math.sin(p["a"]) * p["sp"] * k * 0.6 - p["rise"] * k
            r = p["r0"] + (p["r1"] - p["r0"]) * k
            a = min(1.0, age / 0.12) * (1 - smoothstep(0.55, 1.0, np.float32(u))) * p["dark"]
            col = SMOKE * (1 - k * 0.5) + INK * (k * 0.5) if k < 0.5 else SMOKE * 0.6 + np.array((150, 138, 124), np.float32) * 0.4 * (k - 0.5) * 2 + SMOKE * 0.4 * (1 - (k - 0.5) * 2)
            blob(cv, x, y, r, col, float(a) * 0.7, p["seed"], rough=0.6, rim=0.2, grain=0.35)
        # 火团
        for p in fire:
            age = t - p["delay"]
            if age <= 0 or age > p["life"] + 0.25:
                continue
            k = 1 - math.exp(-age * 7)
            x = cx + math.cos(p["a"]) * p["sp"] * k * 0.55
            y = cy + math.sin(p["a"]) * p["sp"] * k * 0.5 - 30 * s * age
            r = p["r0"] + (p["r1"] - p["r0"]) * k
            cool = min(1.0, age / p["life"])
            a = 1 - smoothstep(0.85, 1.25, np.float32(age / p["life"]))
            shift = cool * 0.75

            def heat(d, shift=shift):
                return FIRE(np.clip(d * 0.4 + shift * 0.8, 0, 0.92))

            blob(cv, x, y, r * (1 - 0.25 * cool), None, float(a), p["seed"], rough=0.7, rim=0.08, grain=0.25, heat=heat)
        # 白光：头几帧
        if t < 0.2:
            k = t / 0.2
            blob(cv, cx, cy, (34 + 70 * k) * s, PAPER, float(1 - k) ** 1.5, 9.0, rough=0.25, rim=0.0, grain=0.05)
            blob(cv, cx, cy, (16 + 30 * k) * s, np.array((255, 252, 240), np.float32), float(1 - k), 4.0, rough=0.2, rim=0.0, grain=0.0)
        # 墨星笔触
        if t < 0.42:
            grow = min(1.0, t / 0.1)
            shrink = smoothstep(0.12, 0.42, np.float32(t))
            for p in rays:
                start = (26 + 70 * float(shrink)) * s
                end = start + p["ln"] * grow * (1 - 0.7 * float(shrink))
                ca, sa = math.cos(p["a"]), math.sin(p["a"]) * 0.8
                stroke(cv, cx + ca * start, cy + sa * start, cx + ca * end, cy + sa * end,
                       p["w"] * (1 - 0.6 * float(shrink)), 0.6 * s, INK, 0.95 * (1 - float(shrink) * 0.6), p["seed"])
        # 土块
        g = 900 * s
        for p in debris:
            if t > 1.4:
                continue
            x = cx + p["vx"] * t
            y = cy + p["vy"] * t + 0.5 * g * t * t
            if y > gy + 6 * s:
                continue
            a = 1 - smoothstep(1.0, 1.4, np.float32(t))
            blob(cv, x, y, p["r"], INK, float(a), p["seed"], rough=0.35, rim=0.0, grain=0.1)
        # 火星
        for p in embers:
            age = t - p["birth"]
            if age <= 0 or age > p["life"]:
                continue
            q = age / p["life"]
            x = cx + p["x"] * (0.4 + q) + math.sin(age * 14 + p["seed"]) * p["sway"]
            y = cy - 20 * s - p["vy"] * age * 2
            flick = 0.6 + 0.4 * math.sin(age * 40 + p["seed"])
            blob(cv, x, y, p["r"], None, float((1 - q) * flick), p["seed"], rough=0.15, rim=0.0, grain=0.0,
                 heat=lambda d, q=q: EMBER(np.clip(d * 0.4 + q * 0.6, 0, 1)))
        frames.append(cv.image())
    return sheet(frames, EXP_COLS)


# ======== 中咒（攻、速被压低时罩在身上，循环） ========
## 和 FxSheets 一致：每帧 64×84，每行 10 帧，72 帧，30 帧/秒循环，锚点（脚底）(32, 76)
CUR_FRAME = (64, 84)
CUR_COLS = 10
CUR_COUNT = 72
CUR_ANCHOR = (32, 76)


def cursed() -> Image.Image:
    s = SCALE
    W, H = CUR_FRAME[0] * s, CUR_FRAME[1] * s
    fx, fy = CUR_ANCHOR[0] * s, CUR_ANCHOR[1] * s
    rng = np.random.default_rng(5)
    # 三缕墨烟绕着身子往上缠
    wisps = [dict(ph=i / 3 + rng.uniform(-0.08, 0.08), amp=rng.uniform(12, 19) * s, turns=(0.7, 1.0, 1.3)[i], w=rng.uniform(4, 6.5) * s,
                  seed=rng.uniform(0, 100)) for i in range(3)]
    # 朱砂火星往上飘（每个在循环里固定时刻冒出来，循环接得上）
    sparks = [dict(ph=rng.uniform(0, 1), x=rng.uniform(-20, 20) * s, r=rng.uniform(1.0, 1.8) * s,
                   seed=rng.uniform(0, 100)) for _ in range(9)]
    height = 64 * s
    frames = []
    for f in range(CUR_COUNT):
        t = f / CUR_COUNT
        cv = Canvas(W, H)
        # 脚下一滩墨，边上透一圈朱红，轻轻一胀一缩
        pulse = 1 + 0.06 * math.sin(t * math.tau * 2)
        blob(cv, fx, fy, 24 * s * pulse, INK, 0.6, 3.0, rough=0.45, rim=0.25, squash=0.26, grain=0.35)
        blob(cv, fx, fy - 0.5 * s, 18 * s * pulse, DEEP_RED, 0.35, 8.0, rough=0.4, rim=0.6, squash=0.24, grain=0.4)
        # 墨烟：沿螺旋往上点一串墨点，越往上越细越淡；整条沿螺旋往上流，过一圈正好接回开头
        for w in wisps:
            n = 110
            for j in range(n):
                h = j / (n - 1)
                ph = (h * w["turns"] + w["ph"] - t) * math.tau
                depth = math.cos(ph)  # >0 在身前，<0 绕到身后（淡一些）
                # 缠得不匀：幅度忽大忽小，整缕还左右飘（都按整圈的 t 变，循环接得上）
                wob = 0.65 + 0.45 * math.sin(h * 5.3 + w["seed"] + t * math.tau)
                drift = math.sin(h * 2.6 + w["seed"] * 1.7 - t * math.tau) * 6 * s * h
                x = fx + math.sin(ph) * w["amp"] * wob * (1 - 0.35 * h) + drift
                y = fy - 4 * s - h * height
                fade = smoothstep(0.0, 0.12, np.float32(h)) * (1 - smoothstep(0.55, 1.0, np.float32(h)))
                # 墨里有浓有淡，浓淡也跟着往上流（循环接得上）
                flow = 0.55 + 0.45 * math.sin((h * 3 - t * 3) * math.tau + w["seed"])
                a = float(fade) * (0.5 + 0.2 * depth) * (0.55 + 0.45 * flow)
                r = w["w"] * (1 - 0.6 * h) * (0.85 + 0.15 * depth)
                blob(cv, x, y, r, INK, a * 0.22, w["seed"] + j * 0.37 + t * 3, rough=0.45, rim=0.0, grain=0.35)
        # 朱砂火星
        for p in sparks:
            q = (t + p["ph"]) % 1.0
            x = fx + p["x"] * (1 - 0.4 * q) + math.sin((q * 2 + p["ph"]) * math.tau) * 4 * s
            y = fy - 6 * s - q * height * 0.95
            a = smoothstep(0.0, 0.1, np.float32(q)) * (1 - smoothstep(0.6, 1.0, np.float32(q)))
            blob(cv, x, y, p["r"], RED, float(a), p["seed"], rough=0.15, rim=0.0, grain=0.0)
        frames.append(cv.image())
    return sheet(frames, CUR_COLS)


# ======== 走路扬土（场景里落脚时） ========
## 和 map_actor.gd 一致：每帧 32×16，每行 3 帧，图里 13 帧（游戏用前 12 帧），24 帧/秒，脚底在 (22, 13)
DUST_FRAME = (32, 16)
DUST_COLS = 3
DUST_COUNT = 13
DUST_PIVOT = (22, 13)


def step_dust() -> Image.Image:
    s = SCALE
    W, H = DUST_FRAME[0] * s, DUST_FRAME[1] * s
    px, py = DUST_PIVOT[0] * s, DUST_PIVOT[1] * s
    # 土往身后（左边）扬：两三小团土雾 + 几粒土渣
    puffs = [dict(vx=-15, vy=-3, r0=2.0, r1=5.0, delay=0.0, seed=1.0),
             dict(vx=-8, vy=-5, r0=1.6, r1=4.2, delay=0.04, seed=2.3),
             dict(vx=-20, vy=-1, r0=1.4, r1=3.6, delay=0.08, seed=4.1)]
    bits = [dict(vx=-30, vy=-34, r=0.9, seed=5.0), dict(vx=-18, vy=-42, r=0.7, seed=6.0),
            dict(vx=-40, vy=-22, r=0.7, seed=7.0)]
    life = DUST_COUNT / 24.0
    frames = []
    for f in range(DUST_COUNT):
        t = f / 24.0
        cv = Canvas(W, H)
        for p in puffs:
            age = t - p["delay"]
            if age <= 0:
                continue
            k = 1 - math.exp(-age * 6)
            x = px + p["vx"] * s * k
            y = py + p["vy"] * s * k
            r = (p["r0"] + (p["r1"] - p["r0"]) * k) * s
            a = min(1.0, age / 0.05) * (1 - smoothstep(0.35, 1.0, np.float32(age / life)))
            blob(cv, x, y, r, EARTH_DARK, float(a) * 0.85, p["seed"], rough=0.45, rim=0.25, squash=0.75, grain=0.3)
        for p in bits:
            x = px + p["vx"] * s * t
            y = py - 1 * s + p["vy"] * s * t + 0.5 * 260 * s * t * t
            if y > py + 1 * s:
                continue
            blob(cv, x, y, p["r"] * s * 1.4, INK, 0.85, p["seed"], rough=0.25, rim=0.0, grain=0.0)
        frames.append(cv.image())
    return sheet(frames, DUST_COLS)


EFFECTS = {"explosion": explosion, "cursed": cursed, "step_dust": step_dust}


def main() -> None:
    names = sys.argv[1:] or list(EFFECTS)
    out_dir = Path(OUT)
    for name in names:
        img = EFFECTS[name]()
        img.save(out_dir / f"{name}.png", optimize=True)
        print(name, img.size)


if __name__ == "__main__":
    main()
