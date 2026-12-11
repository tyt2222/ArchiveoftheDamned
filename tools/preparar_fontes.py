# Recorta a fonte chinesa para só os caracteres que o jogo usa. Rodar de novo ao mudar os textos.
# Precisa do fontTools e do NotoSerifSC (variável) de https://github.com/google/fonts/tree/main/ofl/notoserifsc
# Uso: python tools/preparar_fontes.py <caminho do NotoSerifSC.ttf>
import csv
import io
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = Path(__file__).resolve().parents[1]

with io.open(ROOT / "translations" / "textos.csv", encoding="utf-8", newline="") as f:
    text = "".join(row["zh_CN"] for row in csv.DictReader(f))
text += "简体中文，。！？：；、“”‘’（）《》…—·" + "".join(chr(c) for c in range(32, 127))

font = instancer.instantiateVariableFont(TTFont(sys.argv[1]), {"wght": 500})
cutter = subset.Subsetter()
cutter.populate(text=text)
cutter.subset(font)
out = ROOT / "art" / "fontes" / "chines.ttf"
font.save(out)
print(out.name, out.stat().st_size // 1024, "KB,", len(set(text)), "caracteres")
