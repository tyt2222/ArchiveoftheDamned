# Junta os 4 cacos renderizados numa tira de 4 quadros de 256 (como as velas).
import sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
strip = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
for i in range(4):
    image = Image.open("%s/p_f%d.png" % (src, i))
    alpha = np.array(image)[..., 3]
    ys, xs = np.where(alpha > 6)
    piece = image.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    scale = min(228 / piece.width, 228 / piece.height)
    piece = piece.resize((max(int(piece.width * scale), 1), max(int(piece.height * scale), 1)), Image.LANCZOS)
    strip.alpha_composite(piece, (i * 256 + (256 - piece.width) // 2, (256 - piece.height) // 2))
strip.save(dst)
print("ok", dst)
