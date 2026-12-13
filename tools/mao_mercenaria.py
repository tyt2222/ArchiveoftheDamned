"""Recorta as duas mãos da Mercenária (fundo preto) e salva em art/maos/: parada e com a arma."""
import numpy as np
from collections import deque
from PIL import Image, ImageFilter

SCALE = 1.2536 # deixa a mão do tamanho das outras (1685 de altura)
def cortar(origem: str, destino: str, limite: int) -> Image.Image:
    src = Image.open(origem).convert("RGB")
    a = np.asarray(src)
    h, w, _ = a.shape
    dark = a.max(-1) < limite
    bg = np.zeros((h, w), bool)
    queue = deque()
    for x in range(w):
        for y in (0, h - 1):
            if dark[y, x] and not bg[y, x]:
                bg[y, x] = True
                queue.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if dark[y, x] and not bg[y, x]:
                bg[y, x] = True
                queue.append((y, x))
    while queue:
        y, x = queue.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and dark[ny, nx] and not bg[ny, nx]:
                bg[ny, nx] = True
                queue.append((ny, nx))
    alpha = Image.fromarray(((~bg) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))
    out = src.convert("RGBA")
    out.putalpha(alpha)
    out = out.resize((round(w * SCALE), round(h * SCALE)), Image.LANCZOS)
    out.save(destino)
    return out


cortar("art/maos/fonte/mercenaria_original.png", "art/maos/2d/mercenaria.png", 26)
arma = cortar("art/maos/fonte/mercenaria_arma_original.png", "art/maos/2d/mercenaria_arma.png", 11)
# A boca do cano: o ponto opaco mais baixo da imagem com a arma.
alfa = np.asarray(arma)[..., 3]
linhas = np.where(alfa.max(1) > 128)[0]
baixo = linhas.max()
colunas = np.where(alfa[baixo - 6] > 128)[0]
print("boca do cano:", int(colunas.mean()), int(baixo), arma.size)
