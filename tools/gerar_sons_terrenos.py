# Gera os sons dos terrenos (água e fogo) em audio/. Precisa de numpy e ffmpeg.
# Uso: python tools/gerar_sons_terrenos.py
import subprocess
from pathlib import Path

import numpy as np

AUDIO = Path(__file__).resolve().parents[1] / "audio"
RATE = 44100
rng = np.random.default_rng(7)


def tempo(segundos):
    return np.arange(int(RATE * segundos)) / RATE


def faixa(sinal, baixo, alto):
    """Deixa passar só as frequências entre `baixo` e `alto`, com bordas suaves."""
    espectro = np.fft.rfft(sinal)
    f = np.fft.rfftfreq(len(sinal), 1 / RATE) + 1e-6
    ganho = 1 / (1 + (baixo / f) ** 4) / (1 + (f / alto) ** 4)
    return np.fft.irfft(espectro * ganho, len(sinal))


def ruido(segundos, baixo, alto):
    sinal = faixa(rng.uniform(-1, 1, int(RATE * segundos)), baixo, alto)
    return sinal / np.abs(sinal).max()


def ondular(segundos, vezes_por_segundo):
    """Uma curva lenta entre 0 e 1, para o som não ficar parado."""
    pontos = max(int(segundos * vezes_por_segundo), 2)
    x = np.linspace(0, pontos, int(RATE * segundos), endpoint=False)
    return np.interp(x, np.arange(pontos + 1), np.append(v := rng.uniform(0, 1, pontos), v[0]))


def somar(destino, som, quando, volume, circular=False):
    inicio = int(quando * RATE)
    posicoes = np.arange(inicio, inicio + len(som))
    if circular:
        np.add.at(destino, posicoes % len(destino), som * volume)
    else:
        cabe = posicoes < len(destino)
        destino[posicoes[cabe]] += som[cabe] * volume


def gota(nota, dura=0.13):
    """O "plim" de uma gota: um tom curto que sobe."""
    t = tempo(dura)
    altura = nota * (1 + 1.3 * (t / dura) ** 0.6)
    fase = 2 * np.pi * np.cumsum(altura) / RATE
    return np.sin(fase) * np.exp(-t * 34) * np.minimum(t * 900, 1)


def estalo(brilho):
    """Um estalo de lenha."""
    dura = rng.uniform(0.006, 0.03)
    t = tempo(dura)
    return ruido(dura, brilho, brilho * 4) * np.exp(-t * 5 / dura)


def em_laco(sinal, emenda=0.6):
    """Emenda o fim no começo, para repetir sem tranco."""
    n = int(RATE * emenda)
    subida = np.linspace(0, 1, n)
    corpo = sinal[:-n].copy()
    corpo[:n] = corpo[:n] * np.sqrt(subida) + sinal[-n:] * np.sqrt(1 - subida)
    return corpo


def salvar(nome, sinal, pico):
    sinal = sinal / np.abs(sinal).max() * pico
    amostras = (sinal * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "4", str(AUDIO / f"{nome}.ogg")], input=amostras, check=True)
    print(nome)


def agua_ambiente():
    dura = 9.0
    n = int(RATE * dura)
    som = ruido(dura, 180, 750) * (0.55 + 0.45 * ondular(dura, 1.6)) * 0.55
    som += ruido(dura, 900, 2600) * ondular(dura, 5) ** 2 * 0.12
    for _ in range(80):  # borbulhas pequenas da correnteza
        somar(som, gota(rng.uniform(280, 750), rng.uniform(0.04, 0.09)), rng.uniform(0, dura), rng.uniform(0.04, 0.16), True)
    return em_laco(som[:n])


def fogo_ambiente():
    dura = 9.0
    som = ruido(dura, 40, 260) * (0.5 + 0.5 * ondular(dura, 3)) * 0.5
    som += ruido(dura, 500, 1800) * ondular(dura, 7) ** 3 * 0.07
    for _ in range(110):
        somar(som, estalo(rng.uniform(900, 3200)), rng.uniform(0, dura), rng.uniform(0.04, 1.0) ** 3 * 0.9, True)
    return em_laco(som)


def agua_entra():
    dura = 1.7
    t = tempo(dura)
    volume = np.sin(np.pi * np.minimum(t / dura, 1) ** 0.6) ** 2
    som = (ruido(dura, 150, 900) + ruido(dura, 900, 3200) * ondular(dura, 12) * 0.35) * volume
    for _ in range(25):
        somar(som, gota(rng.uniform(300, 900), 0.08), rng.uniform(0.15, 1.4), rng.uniform(0.1, 0.35))
    return som


def labareda(dura):
    """O fogo subindo de uma vez."""
    t = tempo(dura)
    volume = np.minimum(t / (dura * 0.18), 1) * np.exp(-t * 3.2 / dura)
    grave = ruido(dura, 50, 380)
    agudo = ruido(dura, 350, 1500) * np.exp(-t * 6 / dura)
    som = (grave + agudo * 0.6) * volume
    for _ in range(int(dura * 22)):
        somar(som, estalo(rng.uniform(1200, 3500)), rng.uniform(0.02, dura * 0.8), rng.uniform(0.1, 0.5))
    return som * np.minimum((dura - t) * 20, 1)


salvar("ambiente_agua", agua_ambiente(), 0.5)
salvar("ambiente_fogo", fogo_ambiente(), 0.5)
salvar("agua_1", agua_entra(), 0.5)
salvar("fogo_1", labareda(1.5), 0.6)
for i, dura in enumerate((0.6, 0.75), 1):
    salvar(f"labareda_{i}", labareda(dura), 0.5)
