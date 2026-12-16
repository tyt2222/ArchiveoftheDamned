"""Gera a arte do mapa em art/mapa/: a folha de papel (cor e relevo), os carimbos de tinta, os riscos do caminho, o fio e o lacre.

Precisa de numpy, scipy e pillow. Antes, fotografar as mãos e o baú do jogo:
    godot --path . -s res://tools/mapa/fotografar.gd -- <pasta>
    python tools/mapa/gerar_mapa.py <pasta>
Os carimbos saem brancos, só com a densidade da tinta no alfa: a cor é dada pelo jogo (scenes/map/map_sheet.gd).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf

R = str(Path(__file__).resolve().parents[2]).replace("\\", "/") + "/"
CAR = sys.argv[1].rstrip("/") + "/"
OUT = R + "art/mapa/"
def noise(h,w,s,seed=0):
    n=gf(np.random.default_rng(seed).standard_normal((h,w)),s,mode="wrap"); return (n-n.min())/(n.max()-n.min())
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
W,H=1800,3400
# ---- papel
crump=np.asarray(Image.open(R+"art/mapa/fonte/papel_amassado.jpg").convert("L").resize((H,H)),float)[:,:W]/255
grain=np.asarray(Image.open(R+"art/mapa/fonte/papel_fibra.jpg").convert("L").resize((H//2,H//2)),float)/255; grain=np.tile(grain,(2,2))[:H,:W]
tone=1+(crump-crump.mean())*1.5+(grain-grain.mean())*0.9
stain=noise(H,W,120,3); spots=.35*ss(.60,.95,noise(H,W,30,4))*ss(.5,.7,noise(H,W,160,5))
yy,xx=np.mgrid[0:H,0:W].astype(float)
wob=lambda s,seed:(noise(H,W,s,seed)-.5)
edge=np.minimum(np.minimum(xx,W-xx),np.minimum(yy,H-yy))-34+wob(40,8)*90+wob(6,9)*26+wob(2,10)*7
alpha=ss(-1.5,1.5,edge)
paper=np.array([0.80,0.67,0.46])*tone[...,None]
paper*= (1-0.09*ss(.45,.9,stain))[...,None]
paper*= 1-np.array([.10,.2,.32])*spots[...,None]
burn=1-ss(0,130,edge+wob(20,11)*60); paper*=1-np.array([.45,.58,.70])*(burn**1.6)[...,None]
# dobras do papel: luz de um lado, sombra do outro, e o papel gasto na linha
def fold(d):
    return 1-0.16*np.exp(-np.clip(d,0,None)/34)*(d>0)+0.08*np.exp(np.clip(d,None,0)/30)*(d<=0), np.exp(-(d/2.2)**2)
hgt=crump*1.2+grain*.12
for pos,ax in ((W/2,0),(H/5,1),(2*H/5,1),(3*H/5,1),(4*H/5,1)):
    d=(xx if ax==0 else yy)-pos+wob(90,int(pos))*10
    hgt=hgt+np.exp(-np.abs(d)/16)*.10*(1 if int(pos)%2 else -1); m,l=fold(d); m=1+(m-1)*.5; paper*=m[...,None]; paper=paper*(1-.35*l[...,None]*noise(H,W,3,5)[...,None])+np.array([.93,.84,.66])*.35*(l*noise(H,W,3,5))[...,None]
# ---- carimbos
def stamp_from(img,seed,hand=False,contrast=1.0):
    a=np.asarray(img,float)/255; A=a[...,3]; L=a[...,:3].mean(-1)
    sig=img.width/26
    base=gf(L*A,sig)/(gf(A,sig)+1e-4); loc=(L-base)
    h,w=A.shape
    n=noise(h,w,1.1,seed); big=noise(h,w,14,seed+1)
    d=0.62-loc*7.5*contrast
    d=ss(.18,.82,d+(n-.5)*.55+(big-.5)*.5)
    rim=ss(.0,.9,np.clip(A-gf(A,2.2),0,1)*3.2)
    d=np.clip(np.maximum(d*.92,rim*.9),0,1)*ss(.3,.7,A)
    d*=ss(.16,.34,n+.12) # falhas do carimbo
    return d
def hand(name):
    im=Image.open(CAR+"%s_y.png"%name).convert("RGBA"); im=im.crop(im.getbbox()).rotate(90,expand=True) # dedos para cima
    w,h=im.size; im=im.crop((0,0,w,int(h*{"generico":.40,"menino":.40,"gatuno":.46,"faminto":.52,"desenterrado":.50,"nobre":.42,"marionetista":.42}[name])))
    a=np.asarray(im).copy(); hh=a.shape[0]
    fade=1-ss(.80,.99,np.mgrid[0:hh,0:a.shape[1]][0]/hh+ (noise(hh,a.shape[1],8,2)-.5)*.3); a[...,3]=(a[...,3]*fade).astype("uint8")
    im=Image.fromarray(a); im=im.crop(im.getbbox()); k=700/im.height; im=im.resize((int(im.width*k),700),Image.LANCZOS)
    p=Image.new("RGBA",(im.width+60,760)); p.paste(im,(30,30)); return stamp_from(p,sum(map(ord, name)) % 99)
hands={n:hand(n) for n in ("generico","menino","gatuno","faminto","desenterrado","nobre","marionetista")}
c=Image.open(CAR+"bau_f.png").convert("RGBA"); c=c.crop(c.getbbox()); p=Image.new("RGBA",(c.width+60,c.height+60)); p.paste(c,(30,30)); chest=stamp_from(p,5,contrast=1.5)
lg=Image.open(R+"art/logo/mao.png").convert("RGBA"); e=lg.crop((235,540,650,850)); ea=np.asarray(e.convert("RGB"),float)/255
gy,gx=np.mgrid[0:e.height,0:e.width]; mask=1-ss(.82,1.0,np.hypot((gx-e.width/2)/(e.width/2),(gy-e.height*.46)/(e.height/2.05))); eye=ss(.35,.62,1-ea.mean(-1)*1.05)*mask*(.75+.25*noise(e.height,e.width,1.2,4))
def balance():
    D=json.load(open(R+"art/loja/balanca.json")); im=Image.new("RGBA",(984,640)); d=ImageDraw.Draw(im)
    for s in("esq","dir"):
        g=D["gancho_"+s]
        for a in D["argolas_"+s]: d.line([tuple(g),tuple(a)],fill=(90,70,30,255),width=7)
    for n in("base","braco","prato_esq","prato_dir"):
        q=D["pecas"][n]; a=Image.open(R+"art/loja/balanca_%s.png"%n).convert("RGBA").resize([int(v) for v in q["tamanho"]]); im.alpha_composite(a,tuple(int(v) for v in q["canto"]))
    return stamp_from(im,12,contrast=1.1)
scale=balance()


def save(d, name, size):
    """Um carimbo: branco, com a densidade da tinta no alfa, cortado rente."""
    im = Image.fromarray((np.clip(d, 0, 1) * 255).astype("uint8")); im = im.crop(im.point(lambda v: 255 if v > 6 else 0).getbbox())
    k = size / max(im.size); im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    rgba = Image.new("RGBA", (im.width + 8, im.height + 8), (255, 255, 255, 0)); a = Image.new("L", rgba.size); a.paste(im, (4, 4)); rgba.putalpha(a); rgba.save(OUT + name + ".png")


for n, d in hands.items(): # a da Nobre só aparece grande, no fim do mapa
    if n != "nobre":
        save(d, "mao_" + n, 320)
save(hands["nobre"], "mao_final", 700)
save(chest, "bau", 320); save(scale, "balanca", 340); save(eye, "olho", 320)

# ---- riscos do caminho: oito pinceladas curtas numa tira
w, h, K = 48, 24, 8
strip = np.zeros((h, w * K))
for k in range(K):
    r = np.random.default_rng(40 + k); im = Image.new("L", (w * 4, h * 4)); d = ImageDraw.Draw(im)
    for i in range(60):
        x = 8 + 32 * i / 59; q = 4.2 * (.72 + .28 * np.sin(i * .12 + k)) * min(1, .45 + i * .12, .45 + (59 - i) * .12); y = h / 2 + np.sin(i * .07 + k) * .9 + r.normal(0, .12)
        d.ellipse([(x - q) * 4, (y - q) * 4, (x + q) * 4, (y + q) * 4], fill=255)
    strip[:, k * w:(k + 1) * w] = gf(np.asarray(im.resize((w, h), Image.LANCZOS), float) / 255, .5) * (.72 + .28 * noise(h, w, 1.3, k))
a = np.full((h, w * K, 4), 255, "uint8"); a[..., 3] = (np.clip(strip, 0, 1) * 255).astype("uint8"); Image.fromarray(a).save(OUT + "riscos.png")

# ---- o fio torcido, que se repete ao longo do caminho
w, h = 36, 20
ys, xs = np.mgrid[0:h, 0:w].astype(float); v = (ys - h / 2 + .5) / 6.0
twist = (xs / 12 + v * .55) % 1; round_ = np.sqrt(np.clip(1 - v * v, 0, 1)); lit = round_ * (.55 + .75 * np.sin(twist * np.pi) ** 1.5) * (1 - .25 * v)
col = np.array([.58, .05, .045]) * lit[..., None] + np.array([.22, .07, .06]) * (np.sin(twist * np.pi) ** 8 * round_)[..., None]
a = np.dstack([np.clip(col, 0, 1), 1 - ss(.86, 1.08, np.abs(v))]); Image.fromarray((a * 255).astype("uint8")).save(OUT + "fio.png")

# ---- o lacre de cera, com a sombra dele
def wax(r, seed):
    rr = np.random.default_rng(seed); s = int(r * 3.4); ys, xs = np.mgrid[0:s, 0:s].astype(float); c = s / 2; a = np.arctan2(ys - c, xs - c); D = np.hypot(xs - c, ys - c)
    k = r * (1 + sum(rr.uniform(-.06, .06) * np.cos(a * f + rr.uniform(0, 6)) for f in range(2, 8)))
    body = 1 - ss(-r * .34, 0, D - k); ring = -.55 * np.exp(-((D - r * .66) / (r * .06)) ** 2); flat = np.where(D < r * .66, -.28, 0)
    key = (np.hypot(xs - c, ys - c + r * .14) < r * .17) | ((np.abs(xs - c) < (r * .07 + np.clip(ys - c, 0, None) * .28)) & (ys > c - r * .05) & (ys < c + r * .38))
    hh = body + gf(ring + flat, r * .03) - gf(key.astype(float), r * .025) * .7 + noise(s, s, r * .08, seed) * .12
    gy, gx = np.gradient(gf(hh, r * .022) * r * .5); nz = 1 / np.sqrt(1 + gx ** 2 + gy ** 2)
    lam = np.clip((gx * .55 + gy * .6 + .62) * nz, 0, 1.4); sp = np.clip((gx * .5 + gy * .55 + .66) * nz, 0, 1) ** 26
    m = 1 - ss(-1.2, 1.2, D - k); col = np.array([.62, .06, .045]) * (.35 + .95 * lam[..., None]) + sp[..., None] * .5
    sh = gf(np.roll(np.roll(m, int(r * .14), 0), int(r * .12), 1), r * .12) * .65; al = m + sh * (1 - m)
    Image.fromarray((np.clip(np.dstack([col * (m / np.maximum(al, 1e-3))[..., None], al]), 0, 1) * 255).astype("uint8")).resize((170, 170), Image.LANCZOS).save(OUT + "lacre_%d.png" % seed)


for seed in (1, 2, 3):
    wax(100, seed)

Image.fromarray((np.dstack([np.clip(paper, 0, 1), alpha]) * 255).astype("uint8")).save(OUT + "folha.png")
hgt = gf(hgt, 1.2); gy, gx = np.gradient(hgt * 26); n = np.dstack([-gx, gy, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=-1, keepdims=True)
Image.fromarray(((n * .5 + .5) * 255).astype("uint8")).resize((W // 2, H // 2), Image.LANCZOS).save(OUT + "folha_relevo.png")
