# Cartas em pixel art no estilo de silhueta sobre papel sépia.
# Uso: python cartas_pixel.py <pasta do projeto magnum_opus> <pasta de saída> [nome ...]
import math, random, sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
W, H, SCALE = 75, 105, 4
FONT = ImageFont.truetype(os.path.dirname(__file__) + "/fonte/PressStart2P.ttf", 8)

INK = (22, 13, 9)
EDGE = (58, 33, 19)
PAPER = [(228, 188, 130), (219, 177, 118), (208, 162, 104), (192, 142, 88)]
LIGHT = (240, 214, 160)
BLOOD = (150, 52, 36)

CARDS = {
    # nome: (título, custo, ataque, vida, efeito, ajustes de recorte)
    "husk": ("HUSK", 0, 0, 1, None, {}),
    "wick": ("WICK", 1, 1, 3, "comfort", {}),
    "lurk": ("LURK", 1, 2, 1, "shade", {"ink_sat": 0.6}),
    "shriek": ("SHRIEK", 1, 2, 1, "burn", {}),
    "maw": ("MAW", 2, 3, 2, "slam", {"ink_max": 64, "ink_sat": 0.7, "blood": True}),
    "creak": ("CREAK", 2, 2, 2, "draw", {}),
    "rust": ("RUST", 2, 2, 2, "haste", {"ink_max": 125, "ink_sat": 0.95}),
    "drip": ("DRIP", 2, 2, 4, "rain", {"ink_max": 62}),
    "slump": ("SLUMP", 2, 1, 4, "guard", {"ink_max": 50}),
}


def classify(path, size, opts):
    """Reduz a ilustração a: 0 papel, 1 tinta, 2 claro, 3 sangue."""
    src = np.array(Image.open(path).convert("RGB")).astype(np.float32)
    biggest = src.max(-1)
    smallest = src.min(-1)
    sat = (biggest - smallest) / np.maximum(biggest, 1)
    ink = (biggest < opts.get("ink_max", 42)) & (sat < opts.get("ink_sat", 0.9))
    light = (smallest > opts.get("light_min", 175)) & ~ink
    blood = (src[..., 0] > 120) & (src[..., 1] < 75) & (src[..., 2] < 70) & ~ink & bool(opts.get("blood", False))
    # corta na proporção do retrato, no centro
    height, width = ink.shape
    aspect = size[0] / size[1]
    new_h = int(width / aspect)
    top = max((height - new_h) // 2, 0)
    layers = []
    for mask in (ink, light, blood):
        crop = (mask[top:top + new_h] * 255).astype(np.uint8)
        small = Image.fromarray(crop).resize(size, Image.BOX)
        layers.append(np.array(small).astype(np.float32) / 255.0)
    result = np.zeros((size[1], size[0]), dtype=np.uint8)
    result[layers[2] > 0.45] = 3
    result[layers[1] > 0.42] = 2
    result[layers[0] > 0.5] = 1
    return result


def paper(rng):
    """Papel sépia com manchas, em poucos tons e com pontilhado."""
    grid = np.zeros((H, W), dtype=np.float32)
    for octave, weight in ((9, 0.55), (19, 0.4), (4, 0.08)):
        coarse = rng.random((H // octave + 2, W // octave + 2)).astype(np.float32)
        big = Image.fromarray((coarse * 255).astype(np.uint8)).resize((W + octave * 2, H + octave * 2), Image.BICUBIC)
        grid += np.array(big)[:H, :W].astype(np.float32) / 255.0 * weight
    grid /= 1.02
    # escurece as bordas
    yy, xx = np.mgrid[0:H, 0:W]
    edge = np.maximum(np.abs(xx - W / 2) / (W / 2), np.abs(yy - H / 2) / (H / 2))
    grid += (edge ** 3) * 0.45
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    grid += (np.tile(bayer, (H // 4 + 1, W // 4 + 1))[:H, :W] - 0.5) * 0.12
    index = np.clip(((grid - 0.42) / 0.5 * 4).astype(int), 0, 3)
    pixels = np.zeros((H, W, 3), dtype=np.uint8)
    for i, color in enumerate(PAPER):
        pixels[index == i] = color
    return pixels


def icon(kind, size=13):
    """Símbolo da habilidade: uma máscara de 1 bit desenhada direto em baixa resolução."""
    image = Image.new("1", (size, size), 0)
    d = ImageDraw.Draw(image)
    c = size // 2
    if kind == "slam":  # estrela de pontas
        points = []
        for i in range(16):
            r = c if i % 2 == 0 else 2.4
            a = i * math.pi / 8
            points.append((c + math.cos(a) * r, c + math.sin(a) * r))
        d.polygon(points, fill=1)
    elif kind == "draw":  # olho
        d.ellipse((0, 3, size - 1, size - 4), fill=1)
        d.ellipse((3, 4, size - 4, size - 5), fill=0)
        d.ellipse((5, 5, size - 6, size - 6), fill=1)
    elif kind == "rain":  # gotas
        for x, y in ((3, 1), (8, 4), (4, 7)):
            d.polygon([(x, y), (x - 2, y + 3), (x + 2, y + 3)], fill=1)
            d.ellipse((x - 2, y + 2, x + 2, y + 5), fill=1)
    elif kind == "shade":  # lua
        d.ellipse((1, 1, size - 2, size - 2), fill=1)
        d.ellipse((5, 0, size + 3, size - 3), fill=0)
    elif kind == "haste":  # três setas
        for x in (0, 4, 8):
            d.polygon([(x, 1), (x + 4, c), (x, size - 2), (x + 1, size - 2), (x + 5, c), (x + 1, 1)], fill=1)
            d.line([(x, 1), (x + 4, c), (x, size - 2)], fill=1, width=2)
    elif kind == "burn":  # chama
        d.polygon([(c, 0), (c + 4, 5), (c + 5, 9), (c + 3, size - 1), (c - 3, size - 1), (c - 5, 9), (c - 3, 5), (c - 1, 7)], fill=1)
        d.polygon([(c, 7), (c + 2, 10), (c, size - 2), (c - 2, 10)], fill=0)
    elif kind == "guard":  # escudo
        d.polygon([(1, 1), (size - 2, 1), (size - 2, 7), (c, size - 1), (1, 7)], fill=1)
        d.rectangle((c - 1, 3, c + 1, 8), fill=0)
        d.rectangle((c - 3, 5, c + 3, 6), fill=0)
    elif kind == "comfort":  # cruz de cura
        d.rectangle((c - 2, 0, c + 2, size - 1), fill=1)
        d.rectangle((0, c - 2, size - 1, c + 2), fill=1)
    elif kind == "heart":
        d.ellipse((0, 1, 6, 7), fill=1)
        d.ellipse((6, 1, 12, 7), fill=1)
        d.polygon([(0, 5), (12, 5), (c, size - 1)], fill=1)
    return np.array(image)


def stamp(pixels, mask, at, color):
    h, w = mask.shape
    for y in range(h):
        for x in range(w):
            if mask[y, x] and 0 <= at[1] + y < H and 0 <= at[0] + x < W:
                pixels[at[1] + y, at[0] + x] = color


def text_mask(text, font=FONT):
    box = font.getbbox(text)
    image = Image.new("1", (box[2] + 2, box[3] + 2), 0)
    d = ImageDraw.Draw(image)
    d.fontmode = "1"
    d.text((0, 0), text, font=font, fill=1)
    return np.array(image)


def big_number(value, scale=2):
    mask = text_mask(str(value))
    image = Image.fromarray(mask.astype(np.uint8) * 255).resize((mask.shape[1] * scale, mask.shape[0] * scale), Image.NEAREST)
    return np.array(image) > 0


def drop(color=INK):
    return np.array([[0, 1, 0], [0, 1, 0], [1, 1, 1], [1, 1, 1], [0, 1, 0]], dtype=bool)


def build(name, seed):
    title, cost, atk, hp, effect, opts = CARDS[name]
    rng = np.random.default_rng(seed)
    pixels = paper(rng)

    # moldura: borda grossa e irregular, com cantos comidos
    border = np.zeros((H, W), dtype=bool)
    for x in range(W):
        for y in (0, 1, H - 2, H - 1):
            border[y, x] = True
    for y in range(H):
        for x in (0, 1, W - 2, W - 1):
            border[y, x] = True
    for _ in range(26):
        x, y = int(rng.integers(0, W)), int(rng.choice([0, 1, H - 2, H - 1]))
        border[y, x] = False
    for _ in range(26):
        x, y = int(rng.choice([0, 1, W - 2, W - 1])), int(rng.integers(0, H))
        border[y, x] = False
    for cx, cy in ((0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)):
        for dx in range(3):
            for dy in range(3 - dx):
                border[abs(cy - dy), abs(cx - dx)] = False
    pixels[border] = INK
    # linhas internas
    top = 17
    portrait = (5, 19, 65, 60)  # x, y, largura, altura
    bottom = portrait[1] + portrait[3] + 2
    pixels[top, 4:W - 4] = INK
    pixels[bottom, 4:W - 4] = INK
    for y in range(top, bottom):
        pixels[y, 3] = INK if rng.random() > 0.15 else pixels[y, 3]
        pixels[y, W - 4] = INK if rng.random() > 0.15 else pixels[y, W - 4]

    # retrato: silhueta
    art = classify(os.path.join(ROOT, "art/modelos/desenhos/%s.png" % name), (portrait[2], portrait[3]), opts)
    px, py = portrait[0], portrait[1]
    area = pixels[py:py + portrait[3], px:px + portrait[2]]
    area[art == 1] = INK
    area[art == 2] = LIGHT
    area[art == 3] = BLOOD
    # o fundo do retrato fica um tom mais claro que o resto do papel
    mask = art == 0
    area[mask] = (area[mask].astype(np.int32) * 0.0 + np.array(PAPER[0]) * 0.0 + area[mask]).astype(np.uint8)

    # título
    label = text_mask(title)
    tx = (W - label.shape[1]) // 2
    stamp(pixels, label, (tx, 5), INK)

    # custo: gotas no canto do retrato, sobre uma plaquinha de papel
    if cost:
        plate_w = cost * 4 + 3
        x0 = W - 6 - plate_w
        pixels[py + 1:py + 10, x0:x0 + plate_w] = PAPER[0]
        pixels[py + 1, x0:x0 + plate_w] = INK
        pixels[py + 9, x0:x0 + plate_w] = INK
        pixels[py + 1:py + 10, x0] = INK
        pixels[py + 1:py + 10, x0 + plate_w - 1] = INK
        for i in range(cost):
            stamp(pixels, drop(), (x0 + 2 + i * 4, py + 3), INK)

    # base: ataque, símbolo e vida
    row = bottom + 2
    number = big_number(atk)
    stamp(pixels, number, (7, row + 1), INK)
    if effect:
        symbol = icon(effect)
        stamp(pixels, symbol, ((W - symbol.shape[1]) // 2 - 1, row + 4), INK)
    # coração claro atrás da vida
    big_heart = np.array(Image.fromarray(icon("heart", 13).astype(np.uint8) * 255).resize((19, 18), Image.NEAREST)) > 0
    stamp(pixels, big_heart, (W - 28, row), (196, 118, 100))
    number = big_number(hp)
    stamp(pixels, number, (W - 9 - number.shape[1], row + 1), INK)
    return Image.fromarray(pixels)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = ONLY or list(CARDS)
    sheet = Image.new("RGB", (3 * (W * SCALE + 20) + 20, ((len(names) + 2) // 3) * (H * SCALE + 20) + 20), (34, 24, 18))
    for i, name in enumerate(names):
        card = build(name, 7 + i)
        card.save("%s/%s_px.png" % (OUT, name))
        big = card.resize((W * SCALE, H * SCALE), Image.NEAREST)
        big.save("%s/%s.png" % (OUT, name))
        sheet.paste(big, (20 + (i % 3) * (W * SCALE + 20), 20 + (i // 3) * (H * SCALE + 20)))
    sheet.save(OUT + "/folha.png")
    print("ok", names)
