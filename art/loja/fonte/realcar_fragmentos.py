"""Acende os fragmentos: o vidro original era opaco e cinza, e sumia na mesa escura.

Lê fonte/fragmentos_original.png e escreve ../fragmentos.png, mais claro e quente,
com as arestas brilhando como vidro com luz de vela por dentro.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
src = Image.open(HERE / "fragmentos_original.png").convert("RGBA")
a = np.asarray(src, np.float32) / 255.0
alpha = a[..., 3]
lum = a[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
lum = (lum - lum[alpha > 0.5].min()) / max(float(np.ptp(lum[alpha > 0.5])), 1e-3)

# Mantém as faces do vidro, só mais claras e quentes: cada tom do original ganha luz de vela.
orig = a[..., :3]
stretch = np.clip((orig - 0.12) / 0.55, 0.0, 1.4)
warm = np.array([1.0, 0.80, 0.46], np.float32)
rgb = np.clip(stretch * warm * 1.25 + orig * 0.18, 0.0, 1.0)

# Arestas: onde a luminosidade muda de repente, entra um fio claro.
edges = Image.fromarray((lum * 255).astype(np.uint8)).filter(ImageFilter.FIND_EDGES)
edge = np.clip(np.asarray(edges, np.float32) / 255.0 * 4.0, 0, 1)[..., None]
rgb = np.clip(rgb + edge * np.array([0.35, 0.3, 0.18], np.float32), 0, 1)

out = np.dstack((rgb, alpha))
Image.fromarray((out * 255).astype(np.uint8)).save(HERE.parent / "fragmentos.png")
print("fragmentos ok")
