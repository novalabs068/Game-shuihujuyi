"""都城城墙的素材：正面城门楼、门洞暗影、城墙正面、城墙走道、便门敌楼、便门矮墩。

    python3 tools/city_gate.py    # 在项目根目录跑

原图 art/inbox/pixel_fix_citygate_a.jpg（取城楼）、_b.jpg（取城台）、pixel_fix_sidegate.jpg（敌楼）；
门洞、城墙、走道、矮墩是程序画的，砖色从城台上取。需要 Pillow、numpy。
城门楼和便门敌楼后来换成了高清图（tools/building_hd.py 出到 art/buildings），这里画的像素版
只存到 art/inbox 留作对照，不再覆盖游戏里的图。
"""
import sys
sys.path.insert(0,'tools')
from pixel_pipeline import *
import numpy as np
IN=Path('art/inbox')
BUILD=Path('art/inbox')
PROPS=Path('art/inbox')
def load(name):
    i=Image.open(IN/name).convert('RGBA');i.putalpha(background_mask(i));return i
a=load('pixel_fix_citygate_a.jpg');b=load('pixel_fix_citygate_b.jpg')
tower=a.crop((340,70,940,400));base=b.crop((225,400,1055,654))
W=208;k=W/830
tp=pixelize(tower,(round(600*k),round(330*k)),40,True,True)
bp=pixelize(base,(W,round(254*k)),32,True,True)
t=np.array(tp);t[(t[...,3]>0)&(t[...,:3].min(2)>185)]=(40,30,28,255);tp=Image.fromarray(t)
bh=bp.height;TH=tp.height
# 对称
def sym(i):
    n=np.array(i);w=n.shape[1];n[:,w-w//2:]=n[:,:w//2][:,::-1];return Image.fromarray(n)
bp=sym(bp);
g=Image.new("RGBA",(W,TH+bh-3));g.alpha_composite(tp,((W-tp.width)//2,0));g.alpha_composite(bp,(0,TH-3))
n=np.array(g);H=n.shape[0]
INK=(27,28,32,255);L=(150,146,138,255);D=(112,109,103,255)
cx=W/2-.5;R=22;sp=H-22  # 起拱处
for y in range(H-60,H):
    for x in range(W):
        dx=abs(x-cx);
        d=np.hypot(dx,sp-y) if y<sp else dx
        if d<R: n[y,x]=(0,0,0,0)
        elif d<R+1: n[y,x]=INK
        elif d<R+5:
            seg=int(np.degrees(np.arctan2(sp-y,x-cx))//15) if y<sp else (y//6)
            n[y,x]=L if d<R+4 else D
            edge=(np.degrees(np.arctan2(sp-y,x-cx))%15)<2.6 if y<sp else y%6==0
            if edge: n[y,x]=D
        elif d<R+6 : n[y,x]=INK
Image.fromarray(n).save(BUILD/'city_gate_pixel.png')
# 门洞里的暗影（画在地上、人脚底下），上深下浅
s=np.zeros((44,44,4),np.uint8)
for y in range(44):
    for x in range(44):
        dx=abs(x-21.5)
        if y<22 and np.hypot(dx,22-y)>22: continue
        q=(44-y)/44; al=0.35+0.6*q
        al=round(al*6)/6
        s[y,x]=(16,15,18,min(235,int(255*al)))
Image.fromarray(s).save(PROPS/'city_gate_dark.png')
# 城墙正面：16 宽循环两段 = 32，高 42（垛口 9 + 墙身 33）
pal=[(103,100,94),(110,107,101),(97,95,90),(106,103,97)];JOINT=(80,78,75)
rng=np.random.default_rng(7)
WH=42;w=np.zeros((WH,64,4),np.uint8)
for x in range(64):
    mx=x%16;mer=mx<10
    for y in range(9):
        if mer:
            c=(122,119,112) if y in(1,2) else (101,99,93)
            if y in(5,) : c=JOINT
            if y==0 or mx in(0,9): c=(44,45,48)
            w[y,x]=(*c,255)
    for y,c in((9,(84,82,79)),(10,(132,128,120)),(11,(108,105,99)),(12,(56,56,58))): w[y,x]=(*c,255)
for r,y0 in enumerate(range(13,WH,4)):
    off=4*(r%2);cols=[pal[rng.integers(4)] for _ in range(8)]
    for x in range(64):
        i=((x+off)//8)%8;px=(x+off)%8
        for y in range(y0,min(y0+4,WH)):
            c=cols[i]
            if px==0 or y==y0+3: c=JOINT
            elif y==y0: c=tuple(v+6 for v in c)
            w[y,x]=(*c,255)
w[WH-1,:]=(44,45,48,255)
Image.fromarray(w).save(PROPS/'city_wall.png')
# 竖城墙俯视：16 宽 × 16 高循环（两边垛口，中间走道）
v=np.zeros((16,16,4),np.uint8)
for y in range(16):
    for x in range(16):
        c=(126,122,114) if (x//1+y//8*3)%6 else (106,103,97)
        if y%8==0:c=(106,103,97)
        side=x<4 or x>11
        if side:
            mer=(y%16)<10
            c=(140,137,130) if mer else (88,86,84)
            if x in(0,15) or (mer and y%16 in(0,9)) or x in(3,12): c=(50,50,53) if x not in(0,15) else INK[:3]
        v[y,x]=(*c,255)
Image.fromarray(v).save(PROPS/'city_wall_top.png')

# 便门敌楼：只取原图的城楼，墩台用城墙同一套砖和垛口（58 = 3 个 16 + 一个垛口 10，两头都是垛口）
d=load('pixel_fix_sidegate.jpg');d=d.crop(d.getbbox());W2=58
d=d.crop((0,0,d.width,round(d.height*.56)))
e=sym(pixelize(d,(W2-2,round(d.height*(W2-2)/d.width)),40,True,True))
q=np.array(e);edge=[x for x in range(q.shape[1]) if x<6 or x>=q.shape[1]-6]
q[int(q.shape[0]*.82):,edge]=0;e=Image.fromarray(q)
pier=w[:,:W2].copy();pier[10:,0]=pier[10:,W2-1]=(44,45,48,255)
out=Image.new('RGBA',(W2,e.height+WH-5));out.paste(e,(1,0),e);pi=Image.fromarray(pier);out.paste(pi,(0,e.height-5),pi)
out.save(BUILD/'city_side_gate_pixel.png')
# 便门矮墩：俯视的台面 + 正面
PW=32;DECK=16;m=np.zeros((DECK+WH-9,PW,4),np.uint8)
m[DECK:]=w[9:,:PW];m[DECK:,0]=m[DECK:,PW-1]=(44,45,48,255)
for y in range(DECK):
    for x in range(PW):
        c=(106,103,97) if (y%8==0 or (x+y//8*4)%8==0) else (126,122,114)
        if x<4 or x>PW-5 or y<4 or y>DECK-5:
            t=(x if (y<4 or y>DECK-5) else y)%8<5
            c=(140,137,130) if t else (88,86,84)
            if x in(0,PW-1) or y==0 or x in(3,PW-4) and 3<y<DECK-4: c=(44,45,48)
        m[y,x]=(*c,255)
Image.fromarray(m).save(PROPS/'city_pier.png')
