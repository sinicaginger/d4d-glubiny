# Генератор тестовых пиксель-арт частей героя (game_config hero_sprites_pixel_art): python3 tools/hero_pixel_parts.py
# Цвета — сверху (из config/hero_look.tres), размеры частей — в head(), torso() dims и LIMB.
from PIL import Image
import colorsys
H=lambda s: tuple(int(s[i:i+2],16) for i in (0,2,4))
C=dict(skin=H('fdc0a6'),hair=H('5c3824'),eyes=H('3a2018'),shirt=H('a72839'),trim=H('d9cc99'),pants=H('4d4238'),boots=H('33241a'),glove=H('81441c'),belt=H('734d29'))
def sh(c,k):  # k>0 lighter, <0 darker, with hue shift (warm light, cool shadow)
    r,g,b=[x/255 for x in c]; h,l,s=colorsys.rgb_to_hls(r,g,b)
    if k>0: l=min(1,l+k*(1-l)); h=(h-0.02*k)%1
    else: l=max(0,l*(1+k)); h=(h+0.03*-k)%1; s=min(1,s*1.1)
    r,g,b=colorsys.hls_to_rgb(h,l,s); return (int(r*255),int(g*255),int(b*255),255)
def body(w,h,base,round_=2,shade=True):
    im=Image.new('RGBA',(w,h),(0,0,0,0)); p=im.load()
    def inside(x,y):
        r=round_
        for cx,cy in ((r,r),(w-1-r,r),(r,h-1-r),(w-1-r,h-1-r)):
            if (x<r and y<r and cx==r and cy==r) or (x>w-1-r and y<r and cx==w-1-r and cy==r) or (x<r and y>h-1-r and cx==r and cy==h-1-r) or (x>w-1-r and y>h-1-r and cx==w-1-r and cy==h-1-r):
                return (x-cx)**2+(y-cy)**2<=r*r+0.5
        return 0<=x<w and 0<=y<h
    for y in range(h):
        for x in range(w):
            if not inside(x,y): continue
            edge=not(inside(x-1,y) and inside(x+1,y) and inside(x,y-1) and inside(x,y+1))
            if edge: p[x,y]=sh(base,-0.6)
            elif shade and (not inside(x+2,y) or not inside(x,y+2)): p[x,y]=sh(base,-0.22)
            elif shade and (not inside(x-2,y) or not inside(x,y-2)): p[x,y]=sh(base,0.28)
            else: p[x,y]=sh(base,0)
    return im
def band(im,y0,y1,col):  # recolor a horizontal band inside the shape, keep outline/shade
    p=im.load(); w,h=im.size
    for y in range(max(0,y0),min(h,y1)):
        for x in range(w):
            if p[x,y][3]==0: continue
            edge = x==0 or y==0 or x==w-1 or y==h-1 or p[x-1,y][3]==0 or p[x+1,y][3]==0 or p[x,y-1][3]==0 or p[x,y+1][3]==0
            p[x,y]=sh(col,-0.6) if edge else (sh(col,-0.22) if (x>=w-3) else (sh(col,0.28) if x<=1 else sh(col,0)))
def px(im,x,y,c):
    w,h=im.size
    if 0<=x<w and 0<=y<h: im.putpixel((x,y),c)
out={}
SIDES=['front','back','left','right','top','bottom']
# ── голова (чиби: крупнее, чем у кубиков)
def head(sd):
    W,Hh=24,22
    if sd in('top',): im=body(W,22,C['hair'],6); 
    elif sd=='bottom':
        im=body(W,22,C['skin'],6); band(im,0,5,C['hair'])
    elif sd=='back': im=body(W,Hh,C['hair'],6)
    else:
        im=body(W if sd=='front' else 22,Hh,C['skin'],6); w=im.size[0]
        band(im,0,8,C['hair'])  # чёлка
        if sd=='front':
            for x in range(1,w-1):   # неровная чёлка
                if x%4 in (1,2): px(im,x,8,sh(C['hair'],-0.2)); px(im,x,9,sh(C['hair'],0)) if x%4==1 else None
            for ex in (6,w-8):       # глаза 2×3 с бликом
                for yy in range(11,14):
                    px(im,ex,yy,sh(C['eyes'],0)); px(im,ex+1,yy,sh(C['eyes'],-0.3))
                px(im,ex,11,(255,255,255,255))
            px(im,4,15,sh(C['skin'],-0.1)); px(im,w-5,15,sh(C['skin'],-0.1))   # румянец
            px(im,w//2-1,17,sh(C['skin'],-0.45)); px(im,w//2,17,sh(C['skin'],-0.45))  # рот
        else:
            # профиль: волосы сзади, лицо спереди
            back_left = sd=='left'   # «left» — левый бок героя: лицо (он смотрит на +Z) — в левой части картинки
            for y in range(0,Hh):
                for x in range(w):
                    far = x>w-9 if back_left else x<8
                    if far and im.getpixel((x,y))[3]>0 and y<17:
                        edge = im.getpixel((x,y))==sh(C['skin'],-0.6)
                        im.putpixel((x,y),sh(C['hair'],-0.6) if edge else sh(C['hair'],0))
            ex = 4 if back_left else w-6
            for yy in range(11,14): px(im,ex,yy,sh(C['eyes'],0)); px(im,ex+(1 if back_left else 0),yy,sh(C['eyes'],-0.3))
            px(im,ex,11,(255,255,255,255))
    return im
for s in SIDES: out[('head',s)]=head(s)
# ── грудь, живот, таз
def torso(name,sd):
    dims={'chest':(24,18,14),'spine':(20,13,12),'hips':(20,11,13)}[name]
    W,Hh,D=dims
    w = W if sd in('front','back','top','bottom') else D
    hh = D if sd in('top','bottom') else Hh
    base = C['pants'] if name=='hips' else C['shirt']
    im=body(w,hh,base,3)
    if name=='chest' and sd=='front':
        for i in range(5): px(im,w//2-1-i//1+0,1+i,sh(C['trim'],0)) if False else None
        for i in range(4):   # V-ворот
            px(im,w//2-2+i//2-0,1+i,sh(C['skin'],0)); px(im,w//2+1-i//2,1+i,sh(C['skin'],0))
        for y in range(1,hh-1): px(im,w//2,y,sh(C['trim'],0)) if y>4 else None
    if name=='chest' and sd=='top':
        band(im,hh//2-2,hh//2+2,C['skin'])  # шея
    if name=='spine' and sd!='top':
        band(im,hh-4,hh-1,C['belt'])
        if sd=='front': px(im,w//2,hh-3,sh(C['trim'],0.3)); px(im,w//2-1,hh-3,sh(C['trim'],0))
    if name=='hips' and sd in('front','back') :
        for y in range(3,hh-1): px(im,w//2,y,sh(C['pants'],-0.35))
    return im
for n in('chest','spine','hips'):
    for s in SIDES: out[(n,s)]=torso(n,s)
# ── руки и ноги
LIMB={'upper_arm':(8,20,'shirt'),'forearm':(7,17,'skin'),'hand':(7,9,'glove'),'thigh':(10,28,'pants'),'shin':(9,25,'pants'),'foot':(9,9,'boots')}
def limb(name,sd):
    w,h,col=LIMB[name]
    if sd in('top','bottom'):
        if name=='foot': im=body(w,15,C[col],2)
        else: im=body(w,w,C[col],2)
        return im
    if name=='foot' and sd in('left','right'):
        im=body(15,h,C[col],3)
        band(im,h-3,h,sh(C['boots'],-0.3)[:3])   # подошва
        return im.transpose(Image.FLIP_LEFT_RIGHT) if sd=='right' else im
    im=body(w,h,C[col],2)
    if name=='forearm': band(im,0,4,C['trim'])   # манжета рукава
    if name=='shin': band(im,h-8,h,C['boots'])   # голенище сапога
    if name=='upper_arm': band(im,0,3,sh(C['shirt'],-0.15)[:3])
    if name=='foot': band(im,h-3,h,sh(C['boots'],-0.3)[:3])
    return im
for n in LIMB:
    for side in('l','r'):
        for s in SIDES: out[(f'{n}_{side}',s)]=limb(n,s)

# ── стороны 3/4: front_left, front_right, back_left, back_right
Q=['front_left','front_right','back_left','back_right']
def head_q(sd):
    w,Hh=23,22
    front = sd.startswith('front')
    face_left = sd in ('front_left','back_left')   # лицо (или ухо сзади) — в левой части картинки
    if not front:
        im=body(w,Hh,C['hair'],6)
        # сзади-сбоку: краешек щеки и ухо у края
        ex = 1 if face_left else w-3
        for y in range(11,17):
            for x in (ex, ex+1):
                if im.getpixel((x,y))[3]>0 and im.getpixel((x,y))!=sh(C['hair'],-0.6):
                    im.putpixel((x,y),sh(C['skin'],-0.1 if x in (0,w-1) else 0))
        return im
    im=body(w,Hh,C['skin'],6)
    band(im,0,8,C['hair'])
    # волосы на дальней стороне (бок и затылок)
    for y in range(0,17):
        for x in range(w):
            far = x>=w-8 if face_left else x<8
            if far and im.getpixel((x,y))[3]>0:
                edge = im.getpixel((x,y))==sh(C['skin'],-0.6)
                im.putpixel((x,y),sh(C['hair'],-0.6) if edge else sh(C['hair'],0 if y<14 else -0.15))
    for x in range(1,w-1):
        if x%4 in (1,2) and not ((x>=w-8) if face_left else (x<8)):
            px(im,x,8,sh(C['hair'],-0.2))
    # глаза: ближний целиком, дальний — у края лица, уже
    near, far_ = (5, 11) if face_left else (w-7, w-12)
    for yy in range(11,14):
        px(im,near,yy,sh(C['eyes'],0)); px(im,near+1,yy,sh(C['eyes'],-0.3))
        px(im,far_,yy,sh(C['eyes'],-0.1))
    px(im,near,11,(255,255,255,255)); px(im,far_,11,(255,255,255,255))
    px(im,near-1 if face_left else near+2,15,sh(C['skin'],-0.1))
    mx = 7 if face_left else w-9
    px(im,mx,17,sh(C['skin'],-0.45)); px(im,mx+1,17,sh(C['skin'],-0.45))
    return im
for q in Q: out[('head',q)]=head_q(q)
def mid(a,b): return (a+b+1)//2
def torso_q(name,sd):
    W,Hh,D={'chest':(24,18,14),'spine':(20,13,12),'hips':(20,11,13)}[name]
    w=mid(W,D)
    base = C['pants'] if name=='hips' else C['shirt']
    im=body(w,Hh,base,3)
    front = sd.startswith('front'); face_left = sd in ('front_left','back_left')
    cx = (w//2-3) if face_left else (w//2+3)   # середина груди смещена к ближней стороне
    if name=='chest' and front:
        for i in range(4):
            px(im,cx-1+i//2,1+i,sh(C['skin'],0)); px(im,cx+2-i//2,1+i,sh(C['skin'],0))
        for y in range(5,Hh-1): px(im,cx,y,sh(C['trim'],0))
    if name=='spine':
        band(im,Hh-4,Hh-1,C['belt'])
        if front: px(im,cx,Hh-3,sh(C['trim'],0.3))
    if name=='hips':
        for y in range(3,Hh-1): px(im,cx,y,sh(C['pants'],-0.35))
    return im
for n in('chest','spine','hips'):
    for q in Q: out[(n,q)]=torso_q(n,q)
def limb_q(name,sd):
    w,h,col=LIMB[name]
    if name=='foot':
        im=body(12,h,C[col],2); band(im,h-3,h,sh(C['boots'],-0.3)[:3])
        face_left = sd in ('front_left','back_left')
        front = sd.startswith('front')
        # носок — к лицевой стороне: у front_left лицо слева
        return im if (face_left == front) else im.transpose(Image.FLIP_LEFT_RIGHT)
    return limb(name,'front')
for n in LIMB:
    for side in('l','r'):
        for q in Q: out[(f'{n}_{side}',q)]=limb_q(n,q)
import os
d=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sprites', 'hero_parts_pixel')
for (p,s),im in out.items(): im.save(f'{d}/{p}_{s}.png')
print(len(out))
# лист для просмотра
parts=sorted({p for p,_ in out}); S=8; cell=32*S
ALL=['front','front_left','left','back_left','back','back_right','right','front_right','top','bottom']
W=Image.new('RGBA',(len(ALL)*cell,len(parts)*cell),(40,40,50,255))
for r,p in enumerate(parts):
    for c,s in enumerate(ALL):
        im=out[(p,s)]; im=im.resize((im.width*S,im.height*S),Image.NEAREST)
        W.paste(im,(c*cell+(cell-im.width)//2,r*cell+(cell-im.height)//2),im)
W.save('/tmp/hero_parts_pixel_sheet.png')
