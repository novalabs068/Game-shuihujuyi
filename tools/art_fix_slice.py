# 注意：人物小图已改成高清插画（tools/sprite_hd.py 出到 art/characters、art/battle），art/pixel 下的像素小人已删除；
# 这个脚本只留作当初怎么切像素小人的记录，跑出来的图游戏不再用。
"""美术效果修复那一批像素图的切图记录：小人、建筑、铺面、树、行囊图标（原图 art/inbox/pixel_fix_*、icons_items）。

    python3 tools/art_fix_slice.py    # 在项目根目录跑，跑完再跑 tools/sprite_cleanup.py

小人的高度沿用 art/pixel 里现有的。需要 Pillow、numpy。
"""
import sys,glob
sys.path.insert(0,'tools')
from pixel_pipeline import *
import numpy as np
from sprite_cleanup import blobs
P=Path('art/pixel')
old=lambda d,n:Image.open(P/d/f'{n}.png').size
def crops(sheet,hole=0,mn=400):
    f=glob.glob(f'art/inbox/{sheet}.*')[0]
    img=Image.open(f).convert('RGBA');mask=background_mask(img)
    img.putalpha(mask)
    bx=find_boxes(mask);print(sheet,len(bx))
    out=[]
    for b in bx:
        c=np.array(img.crop(b))
        # 只留这个框里最大的一块（和紧挨着的大块）
        m=c[...,3]>128
        parts=sorted(blobs(m,True),key=len)
        for p in parts[:-1]:
            if len(p)<len(parts[-1])*.06:
                for y,x in p:c[y,x]=0
        if hole:
            for p in blobs((c[...,3]>0)&(c[...,:3].min(2)>=hole),False):
                if len(p)>mn:
                    for y,x in p:c[y,x]=0
        i=Image.fromarray(c);out.append(i.crop(i.getbbox()))
    return out
def put(c,name,h,folder='characters',colors=32,outline=True):
    w=max(1,round(c.width*h/c.height))
    s=pixelize(c,(w,h),colors,True,True)
    if outline:s=add_outline(s)
    s.save(P/folder/f'{name}.png')
def person(c,name,k=1.0,sit=False):
    h=round((old('characters',name)[1]-2)*k)
    put(c,name,h)
    if not sit: put(c,name,h*2,'battle',48)
for c,n in zip(crops('pixel_fix_d',240,60),['sun_erniang','lin_zhong_qiang_ren','wang_dingliu','wu_song']): person(c,n)
a=crops('pixel_fix_a',250)
for c,n,k in zip(a,[None,None,None,'yang_zhi','li_kui'],[1,1,1,1,1]):
    if n: person(c,n,k)
# 史进重画过（束髻、持棍），单独一张原图
put(crops('pixel_shi_jin',250)[0],'shi_jin',44);put(crops('pixel_shi_jin',250)[0],'shi_jin',88,'battle',48)
for c,n in zip(crops('pixel_fix_b',250),['dong_chao','xue_ba','tai_wei_jia_ding','xi_men_qing',None]):
    if n: person(c,n)
for c,n in zip(crops('pixel_fix_c',250),['ma_zei','lu_qian',None]):
    if n: person(c,n)
F=['hero_daoshi_f','hero_youxia_f','hero_lieren_f','hero_langzhong_f']
A=crops('pixel_fix_f');B_=crops('pixel_fix_f',235,60);A[2]=B_[2];A[3]=B_[3]
for c,n in zip(A,F): person(c,n)
A=crops('pixel_fix_f_sit');B_=crops('pixel_fix_f_sit',235,60);A[2]=B_[2];A[3]=B_[3]
for c,n in zip(A,F): person(c,n+'_sit',sit=True)
def byw(c,name,w,folder='buildings'):
    put(c,name,max(1,round(c.height*(w-2)/c.width)),folder,40,False);print(name,Image.open(P/folder/f'{name}.png').size)
b=crops('pixel_fix_buildings')
g=crops('pixel_fix_buildings',250)
byw(b[0],'da_dian',111);byw(b[1],'hall',128);byw(g[2],'gate',56);byw(b[3],'lei_tai',76);byw(b[4],'du_fang',92)
for c,n,w in zip([y if n==2 else x for n,(x,y) in enumerate(zip(crops('pixel_fix_houses'),crops('pixel_fix_houses',240,150)))],['cha_fang','bu_zhuang','yao_pu','cai_lou','zhai_yuan','liang_pu'],[70,70,74,76,84,70]): byw(c,n,w)
T=['zao_shu','ku_shu','zhu_cong','bai_yang','yu_shu','tao_hua','guan_mu','ku_cao','lao_huai','song_shu_snow','tu_qiu','huang_shi']
H=[32,32,32,38,34,32,12,16,34,40,14,15]
for c,n,h in zip([x if n==9 else y for n,(x,y) in enumerate(zip(crops('pixel_fix_trees'),crops('pixel_fix_trees',225,14)))],T,H):
    if n=='bai_yang':
        v=np.array(c).astype(float);lo=v[...,:3].min(2);sat=v[...,:3].max(2)-lo
        m=(sat<40)&(lo>110);v[m,:3]*=np.array([.62,.70,.40]);c=Image.fromarray(v.astype('uint8'))
    put(c,n,h,'props',32,n!='ku_cao')
    print(n,Image.open(P/'props'/f'{n}.png').size)
# 图标
import os
os.makedirs('art/icons',exist_ok=True)
N='dandao shuangdao jian qiang fu chui gong lian bang chanzhang bujia tiejia zhanpao yupei ling xiangnang hufu ma baima caoyao yaoping yaowan shu zhujian'.split()
ic=crops('icons_items');ih=crops('icons_items',248,120);ic=[x if N[k] in('baima','shu','dandao','shuangdao','jian') else y for k,(x,y) in enumerate(zip(ic,ih))]
for c,n in zip(ic,N):
    if n=='yaoping':
        v=np.array(c);h,w=v.shape[:2];
        y0,y1,x0,x1=int(h*.5),int(h*.85),int(w*.25),int(w*.75)
        r=v[y0:y1,x0:x1].astype(int);red=(r[...,0]>120)&(r[...,1]<80)
        ys,xs=np.nonzero(red);v[y0+ys.min()+3:y0+ys.max()-2,x0+xs.min()+3:x0+xs.max()-2,:3]=(168,44,32);c=Image.fromarray(v)
    s=120/max(c.size);c=c.resize((round(c.width*s),round(c.height*s)),Image.LANCZOS)
    o=Image.new('RGBA',(128,128));o.paste(c,((128-c.width)//2,(128-c.height)//2));
    o.quantize(colors=96,method=Image.Quantize.FASTOCTREE,dither=0).save(f'art/icons/{n}.png')
