# Recorta cada peça renderizada da balança e grava na pasta art/loja com um JSON de posições.
# Uso: python recortar.py <pasta dos renders> <pasta de saída>
import json, sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
SCALE = 0.6
meta = json.load(open(src + "/balanca_meta.json"))
pieces = {"base": "base", "braco": "braco", "prato_esq": "prato_esq", "prato_dir": "prato_dir", "corrente": "corrente"}
result = {"escala": SCALE, "pecas": {}}


def scaled(point):
    return [round(point[0] * SCALE, 1), round(point[1] * SCALE, 1)]


for name in pieces:
    image = Image.open("%s/p_%s.png" % (src, name))
    alpha = np.array(image)[..., 3]
    ys, xs = np.where(alpha > 6)
    box = (max(xs.min() - 4, 0), max(ys.min() - 4, 0), min(xs.max() + 5, image.width), min(ys.max() + 5, image.height))
    piece = image.crop(box)
    piece = piece.resize((round(piece.width * SCALE), round(piece.height * SCALE)), Image.LANCZOS)
    piece.save("%s/balanca_%s.png" % (dst, name))
    result["pecas"][name] = {"canto": scaled(box[:2]), "tamanho": [piece.width, piece.height]}
    print(name, piece.size)
for key, value in meta.items():
    if key == "px_por_unidade":
        result[key] = round(value * SCALE, 2)
    elif isinstance(value[0], list):
        result[key] = [scaled(p) for p in value]
    else:
        result[key] = scaled(value)
json.dump(result, open(dst + "/balanca.json", "w"), indent=1)
