"""Pinta as texturas do baú: veio de madeira envelhecida e couro costurado.

Rodar na pasta do projeto: python tools/bau/texturas.py
"""
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/bau/fonte"
rng = random.Random(5)
np.random.seed(5)


def noise(w, h, cell):
    small = Image.fromarray((np.random.rand(h // cell + 2, w // cell + 2) * 255).astype(np.uint8))
    return np.asarray(small.resize((w, h), Image.BICUBIC), np.float32) / 255.0


# Madeira: um veio contínuo; cada tábua do modelo pega um pedaço diferente dele.
S = 1024
planks = 1
height_map = np.zeros((S, S), np.float32)
color = np.zeros((S, S, 3), np.float32)
base = np.array((78, 47, 31), np.float32)
band = S // planks + 1
stretch = np.asarray(Image.fromarray((np.random.rand(S // 2 + 2, 24) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC), np.float32) / 255.0
for p in range(planks):
    y0, y1 = p * S // planks, (p + 1) * S // planks
    tone = rng.uniform(0.72, 1.18)
    tint = np.array((rng.uniform(0.96, 1.08), rng.uniform(0.94, 1.03), rng.uniform(0.88, 1.04)), np.float32)
    grain = np.asarray(Image.fromarray((np.random.rand(10, S // 6 + 2) * 255).astype(np.uint8)).resize((S, y1 - y0), Image.BICUBIC), np.float32) / 255.0
    fine = np.asarray(Image.fromarray((np.random.rand((y1 - y0) // 2 + 2, S // 90 + 2) * 255).astype(np.uint8)).resize((S, y1 - y0), Image.BICUBIC), np.float32) / 255.0
    ring = np.sin((np.arange(y1 - y0)[:, None] * 0.35 + grain * 18.0 + fine * 4.0)) * 0.5 + 0.5
    patch = base[None, None, :] * tint * tone * (0.78 + 0.3 * ring[:, :, None] + 0.12 * fine[:, :, None])
    color[y0:y1] = patch
    height_map[y0:y1] = 0.4 * ring + 0.3 * fine
    # As frestas entre as tábuas são geometria no modelo; aqui só o veio.
mottle = noise(S, S, 140)
color *= (0.74 + 0.4 * mottle)[:, :, None]
color *= (0.86 + 0.3 * noise(S, S, 18))[:, :, None] # manchas de uso
# Cantos escuros e riscos.
img = Image.fromarray(np.clip(color, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(img)
for _ in range(90):
    x, y = rng.randint(0, S), rng.randint(0, S)
    d.line([(x, y), (x + rng.randint(20, 120), y + rng.randint(-2, 2))], fill=(52, 28, 16), width=1)
for _ in range(26):
    x, y = rng.randint(20, S - 20), rng.randint(20, S - 20)
    d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(40, 30, 26))
img.save(OUT / "madeira.png")
Image.fromarray(np.clip(np.asarray(img, np.float32) * 0.52, 0, 255).astype(np.uint8)).save(OUT / "madeira_escura.png")
dy, dx = np.gradient(height_map)
n = np.dstack((-dx * 4.5, dy * 4.5, np.ones_like(dx)))
n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / "madeira_normal.png")

# Couro: a tira corre ao longo do V; costura tracejada perto das duas bordas.
W, H = 256, 512
leather = np.array((52, 33, 27), np.float32)[None, None, :] * np.ones((H, W, 3), np.float32)
leather *= (0.85 + 0.35 * noise(W, H, 10) + 0.12 * noise(W, H, 3))[:, :, None]
edge = np.minimum(np.arange(W), W - 1 - np.arange(W))[None, :]
leather *= (0.7 + 0.3 * np.clip(edge / 22.0, 0, 1))[:, :, None]
tex = Image.fromarray(np.clip(leather, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(tex)
for x in (26, W - 27):
    for y in range(6, H, 26):
        d.line([(x, y), (x, y + 13)], fill=(10, 6, 4), width=5)
        d.line([(x, y), (x, y + 13)], fill=(132, 104, 80), width=3)
tex.save(OUT / "couro.png")
print("texturas ok")
