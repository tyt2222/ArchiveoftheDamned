# Gera o som de vitória: uma frase curta e baixa de caixinha de música. Precisa de numpy e ffmpeg.
# Uso: python tools/gerar_som_vitoria.py
import subprocess
from pathlib import Path

import numpy as np

AUDIO = Path(__file__).resolve().parents[1] / "audio"
RATE = 44100
rng = np.random.default_rng(11)


def nota(freq, dura=2.2):
    """Uma lâmina de metal: o tom, um irmão levemente desafinado e um brilho que some logo."""
    t = np.arange(int(RATE * dura)) / RATE
    som = np.sin(2 * np.pi * freq * t) * np.exp(-t * 2.6)
    som += 0.35 * np.sin(2 * np.pi * freq * 1.003 * t) * np.exp(-t * 1.9)
    som += 0.10 * np.sin(2 * np.pi * freq * 2.0 * t) * np.exp(-t * 5.0)
    som += 0.07 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t * 16.0)
    # o estalinho do pente soltando a lâmina
    clique = rng.uniform(-1, 1, len(t)) * np.exp(-t * 700) * 0.12
    return (som + clique) * np.minimum(t * 600, 1)


# (quando, frequência, volume): sobe devagar e descansa; a última nota ganha um grave.
FRASE = [
    (0.00, 440.00, 0.75),  # lá
    (0.30, 523.25, 0.70),  # dó
    (0.62, 659.25, 0.80),  # mi
    (1.08, 587.33, 0.65),  # ré
    (1.55, 880.00, 0.70),  # lá agudo
    (1.57, 440.00, 0.45),
    (1.60, 220.00, 0.35),
]

sinal = np.zeros(int(RATE * 4.2))
for quando, freq, volume in FRASE:
    inicio = int((quando + rng.uniform(0, 0.012)) * RATE)  # nunca no tempo exato
    som = nota(freq)[: len(sinal) - inicio]
    sinal[inicio:inicio + len(som)] += som * volume

# Uma sala pequena de madeira em volta.
cauda = np.arange(int(RATE * 1.1)) / RATE
sala = rng.uniform(-1, 1, len(cauda)) * np.exp(-cauda * 5.5)
sala = np.convolve(sala, np.ones(12) / 12, mode="same")  # abafa os agudos
tamanho = len(sinal) + len(sala)
eco = np.fft.irfft(np.fft.rfft(sinal, tamanho) * np.fft.rfft(sala, tamanho), tamanho)[: len(sinal)]
sinal = sinal + eco / np.abs(eco).max() * np.abs(sinal).max() * 0.22

sinal *= np.minimum((len(sinal) - np.arange(len(sinal))) / (RATE * 0.5), 1)  # termina sem corte
sinal = sinal / np.abs(sinal).max() * 0.55
subprocess.run(
    ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
     "-c:a", "libvorbis", "-q:a", "4", str(AUDIO / "vitoria_1.ogg")],
    input=(sinal * 32767).astype(np.int16).tobytes(), check=True)
print("vitoria_1.ogg")
