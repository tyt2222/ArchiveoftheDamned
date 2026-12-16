"""Faz art/fundo/mesa_repete.png a partir de mesa.png: a mesma madeira, com os lados que se encaixam quando ela se repete (mesa 3D).

As beiradas opostas se sobrepõem e o corte entre elas segue o caminho em que as duas mais se parecem, com uma passagem macia.
Rodar em magnum_opus: python tools/fundo/madeira_sem_emenda.py
"""
import cv2
import numpy as np

OVERLAP = 340  # pontos em que as beiradas opostas se sobrepõem
SOFT = 14  # largura da passagem de uma para a outra


def join(picture: np.ndarray) -> np.ndarray:
    """Encaixa a beirada direita na esquerda."""
    n = OVERLAP
    left, right = picture[:, :n], picture[:, -n:].copy()
    # as duas beiradas com a mesma claridade geral, para não ficar uma faixa
    blur = lambda part: cv2.GaussianBlur(part, (0, 0), 60)
    middle = (blur(left) + blur(right)) / 2
    ramp = np.linspace(0, 1, n)[None, :, None]
    left = left + (middle - blur(left)) * (1 - ramp) ** 0.5
    right = right + (middle - blur(right)) * ramp ** 0.5
    cost = cv2.GaussianBlur(np.abs(left - right).sum(2), (0, 0), 2)
    cost[:, :SOFT * 2] += 1e3
    cost[:, -SOFT * 2:] += 1e3
    total = cost.copy()
    for y in range(1, len(total)):
        before = np.pad(total[y - 1], 1, constant_values=1e9)
        total[y] += np.minimum(np.minimum(before[:-2], before[1:-1]), before[2:])
    path = np.zeros(len(total), int)
    path[-1] = total[-1].argmin()
    for y in range(len(total) - 2, -1, -1):
        low = max(path[y + 1] - 1, 0)
        path[y] = low + total[y, low:path[y + 1] + 2].argmin()
    weight = np.clip((np.arange(n)[None] - path[:, None]) / SOFT + 0.5, 0, 1)[..., None]
    mixed = right * (1 - weight) + left * weight
    return np.concatenate([mixed, picture[:, n:-n]], 1)


wood = cv2.imread("art/fundo/mesa.png").astype(np.float32)
wood = join(wood)
wood = join(wood.transpose(1, 0, 2)).transpose(1, 0, 2)
cv2.imwrite("art/fundo/mesa_repete.png", np.clip(wood, 0, 255).astype(np.uint8))
print(wood.shape)
