# Recorta as mãos pintadas sobre fundo preto e salva em art/maos/<id>.png,
# no mesmo tamanho de npc.png. Uso: python tools/maos/recortar_maos.py
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

MAOS = Path(__file__).resolve().parents[2] / "art" / "maos"
TAMANHO = (933, 1685)
PRETO = 11  # o fundo nunca passa de 6; acima disso já é a pintura
FONTES = {
    "menino": "npc_kid",
    "gatuno": "ladino",
    "faminto": "starving_guy",
    "desenterrado": "morto_vivo",
    "nobre": "nobre",
    "nobre_esquerda": "nobre_semanel",  # a outra mão; o jogo a espelha
}


def recortar(origem: Path) -> Image.Image:
    imagem = Image.open(origem).convert("RGB")
    r, g, b = imagem.split()
    brilho = ImageChops.lighter(ImageChops.lighter(r, g), b)
    escuro = brilho.point(lambda v: 255 if v <= PRETO else 0)
    # Só some o preto ligado à borda: as sombras de dentro da mão ficam.
    moldura = Image.new("L", (imagem.width + 2, imagem.height + 2), 255)
    moldura.paste(escuro, (1, 1))
    ImageDraw.floodfill(moldura, (0, 0), 128)
    fundo = moldura.crop((1, 1, imagem.width + 1, imagem.height + 1))
    alfa = fundo.point(lambda v: 0 if v == 128 else 255)
    # Come 1 px da borda e suaviza, para não sobrar contorno preto serrilhado.
    alfa = alfa.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.0))
    imagem.putalpha(alfa)
    return imagem.resize(TAMANHO, Image.LANCZOS)


for nome, fonte in FONTES.items():
    recortar(MAOS / "fonte" / f"{fonte}.jpeg").save(MAOS / f"{nome}.png")
    print(nome)
