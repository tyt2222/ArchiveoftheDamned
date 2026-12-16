"""Pinta os marcadores do livro: tiras do couro da capa, com a ponta em rabo de andorinha e a beirada costurada.

Rodar na pasta do projeto: python tools/livro/marcadores.py
Saem em art/livro/marcador_1.png a _4.png, com a ponta para a esquerda; a direita fica escondida atrás da folha.
"""
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/livro"
W, H = 480, 180 # três vezes o tamanho na tela
EDGE = 14 # folga em volta, onde cabe a sombra
NOTCH = 34
COLORS = [(112, 66, 36), (40, 74, 60), (98, 40, 34), (58, 60, 84)]

# O meio da capa, onde não há remendo nem costura.
leather = Image.open(ROOT / "art/livro/livro_capa.png").convert("L").crop((240, 500, 630, 770))


def blur(mask, size):
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(size)), np.float32) / 255.0


def cloud(cell, seed):
    small = np.random.default_rng(seed).random((H // cell + 3, W // cell + 3)) * 255
    return np.asarray(Image.fromarray(small.astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255.0


for number, rgb in enumerate(COLORS, 1):
    rng = random.Random(number)
    top, bottom, tip = EDGE, H - EDGE - 8, EDGE
    middle = (top + bottom) / 2
    path = [(tip, top), (W, top), (W, bottom), (tip, bottom), (tip + NOTCH, middle)]
    edge = []
    for a, b in zip(path, path[1:] + path[:1]): # cortado à mão: a beirada treme um pouco
        steps = max(int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) // 22), 1)
        edge += [(a[0] + (b[0] - a[0]) * k / steps, a[1] + (b[1] - a[1]) * k / steps + (rng.uniform(-1.8, 1.8) if k else 0)) for k in range(steps)]
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(edge, fill=255)
    shape = blur(mask, 0.8)

    y = (number - 1) * 40
    grain = np.asarray(leather.crop((0, y, 390, y + 146)).resize((W, H), Image.LANCZOS), np.float32)
    grain = (grain - grain.mean()) / (grain.std() + 1e-6)
    tone = 1 + grain * 0.1 + (cloud(60, number) - 0.5) * 0.45 + (cloud(16, number + 9) - 0.5) * 0.18
    inner = np.clip(blur(mask, 9) * 1.8 - 0.75, 0, 1)
    tone *= 0.5 + 0.5 * inner # a beirada é mais gasta e escura
    tone *= 1.1 - 0.22 * np.linspace(0, 1, H)[:, None]
    color = np.clip(np.array(rgb, np.float32) * tone[..., None], 0, 255)

    threads = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pen = ImageDraw.Draw(threads)
    for line in (top + 15, bottom - 15):
        at = tip + NOTCH + 8
        while at < W:
            tilt = rng.uniform(-2, 2)
            pen.line([(at, line + 2), (at + 13, line + 2 + tilt)], fill=(14, 8, 5, 200), width=5)
            pen.line([(at, line), (at + 13, line + tilt)], fill=(196, 166, 112, 255), width=3)
            for end in (at - 1, at + 14):
                pen.ellipse([end - 2.5, line - 2, end + 2.5, line + 3], fill=(14, 8, 5, 230))
            at += 25
    thread = np.asarray(threads.filter(ImageFilter.GaussianBlur(0.5)), np.float32)
    cover = thread[..., 3:] / 255
    color = color * (1 - cover) + thread[..., :3] * cover

    shadow = np.roll(blur(mask, 5), 7, 0) * 0.6
    alpha = shape + shadow * (1 - shape)
    color *= (shape / np.maximum(alpha, 1e-3))[..., None]
    Image.fromarray(np.dstack([color, alpha * 255]).astype(np.uint8)).save(OUT / f"marcador_{number}.png")
