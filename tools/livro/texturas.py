"""Pinta as texturas do livro: couro remendado e costurado, papel e a beirada das folhas.

Rodar na pasta do projeto: python tools/livro/texturas.py
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/livro/fonte"
W, H = 1100, 1340
rng = random.Random(11)
np.random.seed(11)


def noise(w, h, cell):
    small = Image.fromarray((np.random.rand(h // cell + 2, w // cell + 2) * 255).astype(np.uint8))
    return np.asarray(small.resize((w, h), Image.BICUBIC), np.float32) / 255.0


grain_source = Image.open(ROOT / "art/fundo/rivais/brown_leather.jpg").convert("L")
grain = np.asarray(grain_source.resize((W, H), Image.LANCZOS), np.float32)
grain = (grain - grain.mean()) / (grain.std() + 1e-6)


def ragged(points, step=46, amount=9):
    out = []
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        length = math.dist(a, b)
        count = max(int(length // step), 1)
        for k in range(count):
            t = k / count
            wobble = 0 if k == 0 else amount
            out.append((a[0] + (b[0] - a[0]) * t + rng.uniform(-wobble, wobble),
                        a[1] + (b[1] - a[1]) * t + rng.uniform(-wobble, wobble)))
    return out


DARK = (58, 40, 29)
BROWN = (84, 54, 34)
GREEN = (38, 62, 50)
CREAM = (176, 154, 116)
BLACK = (36, 27, 23)

# Cada remendo: cor e contorno. A lombada fica à esquerda.
PATCHES = [
    (BLACK, [(-20, -20), (190, -20), (170, 420), (195, 900), (165, 1360), (-20, 1360)]),
    (GREEN, [(470, -20), (800, -20), (760, 170), (590, 250), (455, 150)]),
    (BROWN, [(180, 40), (460, 70), (445, 320), (250, 430), (170, 330)]),
    (CREAM, [(880, -20), (1120, -20), (1120, 520), (990, 560), (905, 400), (830, 250)]),
    (BLACK, [(640, 210), (850, 190), (930, 410), (830, 520), (690, 430)]),
    (CREAM, [(150, 880), (430, 800), (690, 905), (620, 1080), (370, 1120), (240, 1240), (160, 1150)]),
    (GREEN, [(780, 720), (1120, 640), (1120, 1040), (930, 1080), (800, 940)]),
    (BROWN, [(570, 1060), (860, 960), (960, 1140), (830, 1360), (560, 1360)]),
    (GREEN, [(-20, 560), (150, 520), (215, 700), (120, 820), (-20, 780)]),
    (CREAM, [(960, 1130), (1120, 1090), (1120, 1360), (900, 1360)]),
    (BROWN, [(230, 1180), (420, 1130), (520, 1360), (230, 1360)]),
]

color = np.zeros((H, W, 3), np.float32)
height = np.zeros((H, W), np.float32)


def lay(rgb, mask, raise_to):
    m = np.asarray(mask, np.float32) / 255.0
    tone = 1.0 + grain * 0.09 + (noise(W, H, 90) - 0.5) * 0.5 + (noise(W, H, 22) - 0.5) * 0.2
    patch = np.clip(np.array(rgb, np.float32)[None, None, :] * tone[:, :, None], 0, 255)
    # A beirada do remendo é mais gasta e escura.
    inner = np.asarray(mask.filter(ImageFilter.GaussianBlur(14)), np.float32) / 255.0
    patch *= (0.55 + 0.45 * np.clip(inner * 1.6 - 0.35, 0, 1))[:, :, None]
    color[:] = color * (1 - m[:, :, None]) + patch * m[:, :, None]
    soft = np.asarray(mask.filter(ImageFilter.GaussianBlur(5)), np.float32) / 255.0
    height[:] = height * (1 - m) + (raise_to * soft + grain * 0.12) * m


full = Image.new("L", (W, H), 255)
lay(DARK, full, 0.0)
outlines = []
for i, (rgb, points) in enumerate(PATCHES):
    shape = ragged(points)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(shape, fill=255)
    lay(rgb, mask, 1.5 + (i % 3) * 0.5)
    outlines.append(shape)

sheet = Image.fromarray(np.clip(color, 0, 255).astype(np.uint8))
relief = Image.new("L", (W, H), 0)
draw = ImageDraw.Draw(sheet)
bumps = ImageDraw.Draw(relief)


def stitch(path, closed=True, gap=30, size=13):
    points = path + [path[0]] if closed else path
    left = 0.0
    for a, b in zip(points, points[1:]):
        length = math.dist(a, b)
        if length < 1:
            continue
        ux, uy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
        at = left
        while at < length:
            x, y = a[0] + ux * at, a[1] + uy * at
            at += gap
            if not (8 < x < W - 8 and 8 < y < H - 8):
                continue
            tilt = rng.uniform(-0.35, 0.35)
            nx, ny = -uy * math.cos(tilt) - ux * math.sin(tilt), ux * math.cos(tilt) - uy * math.sin(tilt)
            reach = size * rng.uniform(0.8, 1.2)
            p = (x - nx * reach, y - ny * reach)
            q = (x + nx * reach, y + ny * reach)
            draw.line([(p[0] + 3, p[1] + 4), (q[0] + 3, q[1] + 4)], fill=(14, 9, 6), width=5)
            thread = rng.choice([(178, 148, 100), (162, 130, 84), (190, 164, 118)])
            draw.line([p, q], fill=thread, width=4)
            bumps.line([p, q], fill=255, width=5)
            for end in (p, q):
                draw.ellipse([end[0] - 3.5, end[1] - 3.5, end[0] + 3.5, end[1] + 3.5], fill=(18, 11, 7))
        left = at - length


for shape in outlines:
    draw.line(shape + [shape[0]], fill=(16, 10, 7), width=4)
    stitch(shape)
frame = [(34, 34), (W - 34, 34), (W - 34, H - 34), (34, H - 34)]
stitch(ragged(frame, 120, 3), gap=44, size=8)
# O vinco da lombada.
draw.line([(150, 0), (150, H)], fill=(14, 9, 6), width=9)
stitch([(128, 10), (128, H - 10)], closed=False, gap=40, size=9)
sheet.save(OUT / "capa.png")

height += np.asarray(relief.filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255.0 * 3.0
dy, dx = np.gradient(height)
normal = np.dstack((-dx * 1.4, dy * 1.4, np.ones_like(dx)))
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
Image.fromarray(((normal * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / "capa_normal.png")

# Papel velho, escurecendo nas beiradas.
pw, ph = 880, 1040
paper = np.array((222, 202, 163), np.float32)[None, None, :] * np.ones((ph, pw, 3), np.float32)
paper *= (1.0 + (noise(pw, ph, 120) - 0.5) * 0.12 + (noise(pw, ph, 3) - 0.5) * 0.06)[:, :, None]
xs = np.minimum(np.arange(pw), pw - 1 - np.arange(pw))[None, :]
ys = np.minimum(np.arange(ph), ph - 1 - np.arange(ph))[:, None]
border = np.clip(np.minimum(xs, ys) / 70.0, 0, 1)
paper *= (0.78 + 0.22 * border)[:, :, None]
Image.fromarray(np.clip(paper, 0, 255).astype(np.uint8)).save(OUT / "papel.png")

# As folhas vistas de lado.
edge = Image.new("RGB", (64, 128))
lines = ImageDraw.Draw(edge)
for y in range(128):
    shade = rng.uniform(0.72, 1.0) if y % 3 else rng.uniform(0.5, 0.65)
    lines.line([(0, y), (64, y)], fill=(int(212 * shade), int(190 * shade), int(148 * shade)))
edge.save(OUT / "beirada.png")
print("texturas ok")
