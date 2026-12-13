# Gera uma trilha para cada rival (audio/musica_<rival>.ogg): laços de uns 45 segundos, feitos para o jogo.
# Precisa de numpy e ffmpeg. Uso: python tools/gerar_musicas.py [rival ...]
# Cada trilha tem o jeito do rival: caixinha de música do Menino, baixo furtivo do Gatuno, coração pesado do Faminto,
# sinos e vento do Desenterrado, valsa de cravo da Nobre e a tensão seca da Mercenária.
import subprocess
import sys
from pathlib import Path

import numpy as np

AUDIO = Path(__file__).resolve().parents[1] / "audio"
RATE = 44100
TAIL = 6  # segundos de reverberação que voltam para o começo, para o laço não ter emenda
LEVEL_DB = -25.0  # o volume médio das trilhas que já existem


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def times(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def fft_filter(x, low=None, high=None):
    """Corta graves abaixo de `low` e agudos acima de `high` (Hz), com uma curva suave."""
    spectrum = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / RATE)
    gain = np.ones_like(freqs)
    if high:
        gain *= 1 / (1 + (freqs / high) ** 4)
    if low:
        gain *= 1 - 1 / (1 + (freqs / low) ** 4)
    return np.fft.irfft(spectrum * gain, len(x))


class Mix:
    def __init__(self, seconds, seed):
        self.seconds = seconds
        self.rng = np.random.default_rng(seed)
        self.size = int(RATE * seconds)
        self.buf = np.zeros((2, self.size + RATE * TAIL))

    def put(self, when, sound, gain=1.0, pan=0.0):
        start = int(when * RATE)
        if start >= self.size or start < 0:
            return
        end = min(start + len(sound), self.buf.shape[1])
        piece = sound[: end - start] * gain
        self.buf[0, start:end] += piece * np.cos((pan + 1) * np.pi / 4)
        self.buf[1, start:end] += piece * np.sin((pan + 1) * np.pi / 4)

    def reverb(self, wet=0.3, seconds=2.6, dark=3500.0):
        n = int(RATE * seconds)
        out = np.zeros_like(self.buf)
        for ch in range(2):
            ir = self.rng.normal(size=n) * np.exp(-np.arange(n) / (RATE * seconds / 5.0))
            ir = fft_filter(ir, 120, dark)
            size = 1 << int(np.ceil(np.log2(self.buf.shape[1] + n)))
            conv = np.fft.irfft(np.fft.rfft(self.buf[ch], size) * np.fft.rfft(ir, size), size)
            out[ch] = conv[: self.buf.shape[1]]
        out *= np.abs(self.buf).max() / max(np.abs(out).max(), 1e-9) * wet * 2.5
        self.buf = self.buf * (1 - wet * 0.5) + out

    def render(self):
        loop = self.buf[:, : self.size].copy()
        tail = self.buf[:, self.size:]
        loop[:, : tail.shape[1]] += tail
        loop -= loop.mean(axis=1, keepdims=True)
        rms = np.sqrt((loop ** 2).mean())
        loop *= 10 ** (LEVEL_DB / 20) / max(rms, 1e-9)
        peak = np.abs(loop).max()
        if peak > 0.89:
            loop *= 0.89 / peak
        return loop


# ---- vozes ----

def box(freq, dur=2.0):
    """Caixinha de música: um tom claro e curto, com um brilho que some rápido."""
    t = times(dur)
    s = np.sin(2 * np.pi * freq * t) * np.exp(-t * 3.2)
    s += 0.4 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t * 7)
    s += 0.2 * np.sin(2 * np.pi * freq * 4.2 * t) * np.exp(-t * 12)
    return s * np.minimum(t * 900, 1)


def bell(freq, dur=6.0, decay=1.1):
    """Sino de metal: parciais fora de proporção."""
    t = times(dur)
    s = np.zeros_like(t)
    for ratio, amp, fall in ((1.0, 1.0, 1.0), (2.01, 0.6, 1.4), (2.76, 0.55, 1.9), (5.4, 0.3, 2.6), (8.9, 0.15, 4.0)):
        s += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * decay * fall)
    return s * np.minimum(t * 800, 1)


def pluck(freq, dur=1.2, bright=3.0):
    """Corda beliscada: harmônicos que morrem mais rápido quanto mais agudos."""
    t = times(dur)
    s = np.zeros_like(t)
    for k in range(1, 14):
        if freq * k > 9000:
            break
        s += np.sin(2 * np.pi * freq * k * t) / k * np.exp(-t * (2.2 + k * bright * 0.5))
    return s * np.minimum(t * 1500, 1)


def pad(freqs, dur, attack=1.2, release=1.5, detune=0.004, tone=2200.0, harmonics=7):
    """Cordas: serras levemente desafinadas, com entrada e saída lentas."""
    t = times(dur)
    s = np.zeros_like(t)
    for f in freqs:
        for shift in (1 - detune, 1.0, 1 + detune):
            for k in range(1, harmonics + 1):
                s += np.sin(2 * np.pi * f * shift * k * t + k) / k
    env = np.minimum(t / attack, 1) * np.minimum((dur - t) / release, 1)
    return fft_filter(s, None, tone) * env / (len(freqs) * 2.5)


def drone(freq, dur, wobble=0.15, grit=0.0):
    t = times(dur)
    lfo = 1 + wobble * np.sin(2 * np.pi * 0.11 * t)
    s = np.sin(2 * np.pi * freq * t) + 0.5 * np.sin(2 * np.pi * freq * 2 * t)
    if grit:
        s += grit * (2 * ((freq * t) % 1) - 1)
    return s * lfo * np.minimum(t / 2.0, 1) * np.minimum((dur - t) / 2.0, 1)


def thump(freq=55.0, dur=0.6):
    t = times(dur)
    sweep = freq * (1 + 2.2 * np.exp(-t * 28))
    phase = 2 * np.pi * np.cumsum(sweep) / RATE
    return np.sin(phase) * np.exp(-t * 7) * np.minimum(t * 2000, 1)


def tick(rng, dur=0.08, low=2000.0, high=5500.0):
    n = rng.normal(size=int(RATE * dur))
    return fft_filter(n, low, high) * np.exp(-times(dur) * 70)


def wind(rng, dur, low=120.0, high=900.0, speed=0.13):
    n = fft_filter(rng.normal(size=int(RATE * dur)), low, high)
    t = times(dur)
    swell = 0.55 + 0.45 * np.sin(2 * np.pi * speed * t + rng.uniform(0, 6))
    return n * swell * np.minimum(t / 3.0, 1) * np.minimum((dur - t) / 3.0, 1)


def scale_notes(root, steps):
    return [root + s for s in steps]


# ---- as trilhas ----

def menino():
    """Caixinha de música em 3/4: uma melodia de criança, com notas que desafinam e um zumbido embaixo."""
    mix = Mix(45.0, 1)
    beat = 60 / 96
    bar = beat * 3
    chords = [(57, 60, 64), (53, 57, 60), (50, 53, 57), (52, 56, 59)]  # Lám, Fá, Ré m, Mi
    minor = [0, 2, 3, 5, 7, 8, 10, 12]
    note = 7
    for b in range(int(45.0 / bar)):
        chord = chords[(b // 2) % 4]
        for i, m in enumerate(chord):
            mix.put(b * bar + i * beat * 0.5, box(hz(m + 12), 2.4), 0.30, -0.3)
        for i in range(3):
            if mix.rng.random() < 0.8:
                note = int(np.clip(note + mix.rng.integers(-2, 3), 0, 7))
                midi = 69 + minor[note]
                bent = hz(midi) * (1 - 0.012 * (mix.rng.random() < 0.25))
                mix.put(b * bar + i * beat, box(bent, 2.6), 0.55, 0.35)
    mix.put(0.0, drone(hz(33), 45.0 + 2, 0.2), 0.35)
    mix.put(0.0, wind(mix.rng, 47.0, 400, 1800), 0.06, 0.0)
    mix.reverb(0.35, 2.4, 4500)
    return mix


def gatuno():
    """Baixo furtivo em 4/4: cordas curtas, estalos de dedo e pausas onde se esperaria o resto."""
    mix = Mix(44.4, 2)
    beat = 60 / 108
    bar = beat * 4
    roots = [38, 38, 41, 43, 38, 38, 36, 37]  # Ré, Ré, Fá, Sol, Ré, Ré, Dó, Réb
    for b in range(int(44.4 / bar)):
        root = roots[b % 8]
        for i, step in enumerate([0, 7, 12, 10]):
            if mix.rng.random() < 0.85:
                mix.put(b * bar + i * beat, pluck(hz(root + step), 0.8, 2.2), 0.7, -0.2)
        for i in range(8):
            if i % 2 == 1 or mix.rng.random() < 0.3:
                mix.put(b * bar + i * beat / 2, tick(mix.rng), 0.5 if i % 4 == 1 else 0.25, mix.rng.uniform(-0.6, 0.6))
        if b % 2 == 1:
            mix.put(b * bar + beat * 2.5, pluck(hz(root + 24), 0.9, 1.5), 0.45, 0.5)
            mix.put(b * bar + beat * 3.0, pluck(hz(root + 27), 0.9, 1.5), 0.35, 0.5)
        if b % 8 == 0:
            mix.put(b * bar, bell(hz(root + 36), 5.0, 1.4), 0.12, 0.7)
    mix.put(0.0, pad([hz(50), hz(53), hz(57)], 44.4 + 2, 3.0, 3.0, 0.003, 900.0, 5), 0.25)
    mix.reverb(0.25, 1.8, 3000)
    return mix


def faminto():
    """Um coração pesado, um rosnado grave que sobe e some, e sinos de dois tons que não combinam."""
    mix = Mix(43.6, 3)
    beat = 60 / 66
    bar = beat * 4
    for b in range(int(43.6 / bar)):
        for i in range(4):
            mix.put(b * bar + i * beat, thump(52.0, 0.7), 0.95)
            mix.put(b * bar + i * beat + beat * 0.3, thump(46.0, 0.6), 0.6)
        if b % 3 == 0:
            mix.put(b * bar, bell(hz(60), 7.0, 0.9), 0.14, -0.5)
            mix.put(b * bar + beat * 2, bell(hz(66), 7.0, 0.9), 0.12, 0.5)  # trítono
    for chunk in range(0, int(43.6), 11):
        growl = drone(hz(28), 12.0, 0.3, 0.6)
        open_up = np.sin(np.linspace(0, np.pi, len(growl))) ** 2  # o rosnado abre no meio e fecha de novo
        growl = fft_filter(growl, 25, 140) * (1 - open_up) + fft_filter(growl, 25, 540) * open_up
        mix.put(chunk, growl, 0.9)
    for start in (6.0, 21.0, 35.0):
        swell = fft_filter(mix.rng.normal(size=int(RATE * 7)), 150, 1400) * np.sin(np.linspace(0, np.pi, int(RATE * 7))) ** 2
        mix.put(start, swell, 0.25)
    mix.reverb(0.22, 2.0, 2500)
    return mix


def desenterrado():
    """Terra e vento: um aglomerado de notas coladas, sinos graves a intervalos tortos e rangidos distantes."""
    mix = Mix(48.0, 4)
    for midi, start in ((38, 0.0), (39, 0.0), (41, 0.0), (45, 0.0), (34, 24.0), (35, 24.0), (40, 24.0)):
        mix.put(start, pad([hz(midi)], 24.0 + 2, 5.0, 5.0, 0.006, 700.0, 6), 0.55, mix.rng.uniform(-0.5, 0.5))
    for when, midi in ((3.0, 43), (11.5, 43), (17.0, 38), (26.5, 43), (33.0, 40), (41.5, 38)):
        mix.put(when, bell(hz(midi), 9.0, 0.55), 0.30, mix.rng.uniform(-0.7, 0.7))
    mix.put(0.0, wind(mix.rng, 50.0, 80, 700, 0.07), 0.6, -0.3)
    mix.put(0.0, wind(mix.rng, 50.0, 200, 1400, 0.05), 0.35, 0.3)
    for when in (8.0, 19.0, 30.0, 38.0):
        t = times(2.2)
        sweep = 300 + 140 * np.sin(2 * np.pi * 0.7 * t)
        creak = np.sin(2 * np.pi * np.cumsum(sweep) / RATE) * np.sin(np.pi * t / 2.2) ** 2
        mix.put(when, fft_filter(creak + 0.5 * mix.rng.normal(size=len(t)), 200, 900), 0.10, mix.rng.uniform(-0.8, 0.8))
    mix.reverb(0.4, 3.4, 2500)
    return mix


def nobre():
    """Valsa de cravo em 3/4: arpejos elegantes sobre um acorde menor, cordas que respiram e um violoncelo grave."""
    mix = Mix(45.0, 5)
    beat = 60 / 80
    bar = beat * 3
    chords = [(50, 53, 57), (46, 50, 53), (43, 46, 50), (45, 49, 52)]  # Ré m, Sib, Sol m, Lá (com sétima sensível)
    for b in range(int(45.0 / bar)):
        chord = chords[(b // 2) % 4]
        shape = [chord[0] + 12, chord[1] + 12, chord[2] + 12, chord[1] + 24, chord[2] + 12, chord[1] + 12]
        for i, m in enumerate(shape):
            mix.put(b * bar + i * beat / 2, pluck(hz(m), 1.4, 1.0) * 0.9, 0.5, -0.25 + 0.1 * (i % 3))
        mix.put(b * bar, pluck(hz(chord[2] + 24), 1.8, 0.8), 0.35, 0.4)
        if b % 2 == 0:
            mix.put(b * bar, pad([hz(m + 12) for m in chord], bar * 2 + 1.0, 1.6, 2.0, 0.004, 1800.0, 6), 0.30)
            cello = fft_filter(drone(hz(chord[0] - 12), bar * 2 + 0.5, 0.05, 0.8), None, 600)
            mix.put(b * bar, cello, 0.55)
    for when in (0.0, 22.5):
        mix.put(when, bell(hz(74), 7.0, 0.9), 0.14, 0.6)
    mix.reverb(0.35, 2.8, 4000)
    return mix


def mercenaria():
    """Tensão seca: cordas graves que mal tocam, um estalo no 2 e no 4 e muito espaço vazio entre eles."""
    mix = Mix(43.6, 6)
    beat = 60 / 88
    bar = beat * 4
    line = [40, 41, 40, 43, 40, 41, 38, 40]  # Mi frígio, com a segunda menor
    for b in range(int(43.6 / bar)):
        root = line[b % 8]
        mix.put(b * bar, pluck(hz(root), 2.4, 1.6), 0.95, -0.1)
        if b % 2 == 1:
            mix.put(b * bar + beat * 2.5, pluck(hz(root + 7), 1.6, 1.6), 0.55, -0.1)
            mix.put(b * bar + beat * 3.0, pluck(hz(root + 12), 1.6, 1.6), 0.40, 0.2)
        for i in (1, 3):
            mix.put(b * bar + i * beat, tick(mix.rng, 0.12, 900, 3000), 0.6, 0.3)
        if b % 4 == 3:
            mix.put(b * bar + beat * 3.5, thump(70.0, 0.5), 0.5)
    mix.put(0.0, drone(hz(28), 43.6 + 2, 0.1, 0.3), 0.45)
    mix.put(0.0, pad([hz(52), hz(55)], 21.8 + 2, 4.0, 4.0, 0.005, 1100.0, 5), 0.18)
    mix.put(21.8, pad([hz(52), hz(56)], 21.8 + 2, 4.0, 4.0, 0.005, 1100.0, 5), 0.18)
    mix.reverb(0.3, 2.2, 3000)
    return mix


TRACKS = {"menino": menino, "gatuno": gatuno, "faminto": faminto, "desenterrado": desenterrado, "nobre": nobre, "mercenaria": mercenaria}


def save(name, loop):
    out = AUDIO / f"musica_{name}.ogg"
    raw = (loop.T.astype(np.float32)).tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", str(out)], input=raw, check=True)
    print("gerado", out.name, round(loop.shape[1] / RATE, 1), "s")


if __name__ == "__main__":
    wanted = sys.argv[1:] or list(TRACKS)
    for name in wanted:
        save(name, TRACKS[name]().render())
