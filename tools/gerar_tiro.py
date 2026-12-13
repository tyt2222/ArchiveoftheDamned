"""Sintetiza o tiro da Mercenária: audio/tiro_1.ogg e tiro_2.ogg (precisa do ffmpeg no PATH)."""
import subprocess, wave
import numpy as np

RATE = 44100


def tiro(seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(RATE * 1.4)
    t = np.arange(n) / RATE
    ruido = rng.standard_normal(n)
    estalo = ruido * np.exp(-t * 90.0)                                  # o estalo seco
    corpo = np.sin(2 * np.pi * (140 * np.exp(-t * 14) + 45) * t) * np.exp(-t * 11.0)  # o baque grave
    # eco de cômodo: ruído filtrado que some devagar
    cauda = np.convolve(ruido, np.ones(40) / 40, mode="same") * np.exp(-t * 3.4) * 0.22
    cauda *= np.clip(t * 30, 0, 1)
    som = estalo * 0.9 + corpo * 1.1 + cauda
    som = np.tanh(som * 1.6)
    return som / np.abs(som).max() * 0.9


for i, seed in enumerate((7, 21), 1):
    dados = (tiro(seed) * 32767).astype(np.int16)
    caminho = f"audio/tiro_{i}.wav"
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(dados.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", caminho, "-c:a", "libvorbis", "-q:a", "4", f"audio/tiro_{i}.ogg"], check=True)
    import os; os.remove(caminho)
