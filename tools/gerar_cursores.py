"""Desenha os cursores do jogo: uma ponta de papel velho com contorno de tinta.

Rodar na pasta do projeto: python tools/gerar_cursores.py
Saem em art/cursor/*.png (64x64, a ponta em (6, 6)); o jogo reduz conforme a janela.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).resolve().parents[1] / "art/cursor"
OUT.mkdir(parents=True, exist_ok=True)
INK = (31, 20, 14)
PAPER = (217, 189, 140)
PAPER_LIGHT = (232, 208, 164)
WAX = (150, 38, 34)
WAX_LIGHT = (190, 66, 52)
SS = 8            # supersampling
SIZE = 64
TIP = (6, 6)


def arrow(scale=1.0):
    """O contorno do ponteiro, levemente torto, como recortado a mão."""
    rng = random.Random(11)
    base = [(0, 0), (0, 36), (8.5, 28.5), (14.5, 42), (21, 39), (15, 26), (26, 26)]
    return [(TIP[0] + (x + rng.uniform(-0.5, 0.5)) * scale, TIP[1] + (y + rng.uniform(-0.5, 0.5)) * scale) for x, y in base]


def blank():
    return Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))


def pt(points):
    return [(x * SS, y * SS) for x, y in points]


def finish(image, name):
    shadow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    alpha = image.getchannel("A").point(lambda a: int(a * 0.5))
    shadow.putalpha(alpha)
    shadow = Image.composite(Image.new("RGBA", image.size, (0, 0, 0, 255)), shadow, alpha)
    shadow.putalpha(alpha)
    shadow = shadow.filter(ImageFilter.GaussianBlur(SS * 1.6))
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    out.alpha_composite(shadow, (int(SS * 1.8), int(SS * 2.4)))
    out.alpha_composite(image)
    out.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / name)


def pointer(fill, light, name, mark=None):
    image = blank()
    shape = pt(arrow())
    draw = ImageDraw.Draw(image)
    draw.polygon(shape, fill=INK)
    draw.line(shape + [shape[0]], fill=INK, width=int(3.4 * SS), joint="curve")
    # Papel: o mesmo contorno, encolhido para dentro, mais claro na borda de cima.
    cx = sum(x for x, _ in shape) / len(shape)
    cy = sum(y for _, y in shape) / len(shape)
    inner = [(cx + (x - cx) * 0.8 + 1.0 * SS, cy + (y - cy) * 0.8 + 1.2 * SS) for x, y in shape]
    # Reaproxima a ponta, que o encolhimento afastaria do canto.
    inner[0] = (shape[0][0] + 2.2 * SS, shape[0][1] + 2.6 * SS)
    draw.polygon(inner, fill=fill)
    draw.line([inner[0], inner[1]], fill=light, width=int(1.2 * SS))
    draw.line([inner[0], inner[-1]], fill=light, width=int(1.2 * SS))
    if mark == "?":
        font = ImageFont.truetype("C:/Windows/Fonts/georgiab.ttf", int(22 * SS))
        draw.text((TIP[0] * SS + 27 * SS, TIP[1] * SS + 17 * SS), "?", font=font, fill=INK, stroke_width=int(0.8 * SS), stroke_fill=PAPER)
    finish(image, name)


pointer(PAPER, PAPER_LIGHT, "seta.png")
pointer(WAX, WAX_LIGHT, "mao.png")        # sobre o que se clica: lacre de cera
pointer(PAPER, PAPER_LIGHT, "ajuda.png", mark="?")
pointer(WAX, WAX_LIGHT, "arrasto.png")
print("cursores ok")
