# Gera as trilhas dos rivais, a do menu e a do tutorial (audio/musica_<nome>.ogg): laços de quase dois minutos, feitos para o jogo.
# Precisa de numpy e ffmpeg. Uso: python tools/gerar_musicas.py [--notas <pasta>] [rival ...]
# As trilhas em RECORDED são tocadas com notas gravadas (VCSL e VSCO 2 CE, CC0, ver audio/LICENCAS.md), que ficam fora
# do projeto, na pasta de --notas. Elas saem em dois arquivos do mesmo tamanho: a música e a camada de tensão (a do menu e a do Quill não têm).
# A da Mercenária ainda é toda sintetizada.
import re
import subprocess
import sys
from functools import lru_cache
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


# ---- notas gravadas ----

NOTES = Path(".")  # a pasta de --notas
AS_WRITTEN = {"piano", "violino", "violino_pizz"}  # os que soam na altura do nome; os outros, uma oitava acima
NAMES = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


@lru_cache(maxsize=None)
def recording(path):
    """Uma gravação em estéreo, sem o silêncio do começo e com pico 1."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float).reshape(-1, 2).T
    x = x / np.abs(x).max()
    return x[:, max(int(np.argmax(np.abs(x).max(axis=0) > 0.02)) - 100, 0):]


@lru_cache(maxsize=None)
def takes(folder, pattern):
    """As notas de um instrumento: [midi, arquivo]."""
    found = []
    for file in sorted((NOTES / folder).glob("*.wav")):
        m = re.search(r"_([A-G]#?)(\d)_", file.name)
        if m and re.search(pattern, file.name):
            found.append((NAMES[m[1]] + 12 * (int(m[2]) + (1 if folder in AS_WRITTEN else 2)), file))
    return found


class Score:
    """Uma partitura: conta em tempos, e o andamento respira como o de alguém tocando."""

    def __init__(self, beats, bpm, phrase, seed, swing=0.5):
        self.swing = swing  # onde cai a segunda colcheia: 0.5 é reto, 0.62 balança
        self.rng = np.random.default_rng(seed)
        pace = np.ones(beats)
        for b in range(beats):  # cada frase acelera um nada no meio e se segura no fim
            at = (b % phrase) / phrase
            pace[b] = 1.0 - 0.02 * np.sin(np.pi * at) + 0.07 * max(0.0, (at - 0.86) / 0.14)
        self.marks = np.concatenate([[0.0], np.cumsum(pace * 60 / bpm)])
        self.mix = Mix(self.marks[-1], seed)

    def when(self, beat):
        whole, part = divmod(beat, 1)
        beat = whole + (part * 2 * self.swing if part < 0.5 else self.swing + (part - 0.5) * 2 * (1 - self.swing))
        return float(np.interp(beat, np.arange(len(self.marks)), self.marks))

    def add(self, when, x, gain, pan=0.0):
        """Soma um som estéreo; o que passa do fim dá a volta na emenda (ver Mix.render)."""
        start = max(int(when * RATE), 0)
        end = min(start + x.shape[1], self.mix.buf.shape[1])
        self.mix.buf[0, start:end] += x[0, : end - start] * gain * min(1.0, 1.0 - pan)
        self.mix.buf[1, start:end] += x[1, : end - start] * gain * min(1.0, 1.0 + pan)

    def note(self, folder, pattern, beat, midi, beats, gain, pan=0.0, attack=0.0, release=0.25, loose=0.008, tone=None):
        near, file = min(takes(folder, pattern), key=lambda take: abs(take[0] - midi))
        start, stop = self.when(beat), self.when(beat + beats)
        pitch = 2 ** ((midi - near) / 12)
        x = recording(file)
        size = min(int((stop - start + release) * RATE), int((x.shape[1] - 2) / pitch))
        steps = np.arange(size) * pitch
        x = np.stack([np.interp(steps, np.arange(x.shape[1]), ch) for ch in x])
        env = np.ones(size)
        if attack:
            n = min(int(attack * RATE), size)
            env[:n] = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
        n = min(int(release * RATE), size)
        env[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
        x = x * env
        if tone:
            x = np.stack([fft_filter(ch, None, tone) for ch in x])
        self.add(start - (attack * 0.35 if attack else 0.0) + self.rng.normal(0, loose), x, gain * self.rng.uniform(0.88, 1.08), pan)

    def hit(self, path, beat, gain, pan=0.0, dur=None, loose=0.006):
        x = recording(NOTES / path)
        if dur:
            x = x[:, : int(dur * RATE)] * np.cos(np.linspace(0, np.pi / 2, min(int(dur * RATE), x.shape[1]))) ** 0.7
        self.add(self.when(beat) + self.rng.normal(0, loose), x, gain, pan)


def nobre():
    """Valsa em Ré menor, 3/4: o cravo leva o tema, o violoncelo responde e as violas respiram por baixo.
    Tema, variação, resposta em Fá, um respiro só de cravo, o tema cheio e a volta."""
    A = [(50, [57, 62, 65]), (43, [58, 62, 67]), (49, [57, 64, 67]), (50, [57, 62, 65]), (46, [58, 62, 65]), (43, [58, 63, 67]), (45, [57, 61, 67]), (50, [57, 62, 65])]
    B = [(53, [57, 60, 65]), (52, [55, 60, 67]), (50, [57, 62, 65]), (46, [58, 62, 65]), (43, [58, 62, 67]), (51, [58, 63, 67]), (45, [57, 62, 64]), (45, [57, 61, 67])]
    C = [(50, [57, 62, 65]), (48, [57, 62, 65]), (47, [55, 62, 67]), (46, [58, 62, 65]), (45, [57, 62, 65]), (43, [58, 62, 67]), (45, [57, 62, 64]), (45, [57, 61, 64])]
    D = [(50, [57, 62, 65]), (43, [58, 62, 67]), (45, [57, 62, 65]), (45, [57, 61, 67]), (46, [58, 62, 65]), (51, [58, 63, 67]), (45, [57, 62, 64]), (45, [57, 61, 67])]
    tune = [[(0, 74, 1.5), (1.5, 76, .5), (2, 77, 1)], [(0, 79, 2), (2, 77, .5), (2.5, 74, .5)], [(0, 76, 1), (1, 73, 1), (2, 76, 1)], [(0, 74, 3)],
            [(0, 74, 1.5), (1.5, 77, .5), (2, 82, 1)], [(0, 79, 1.5), (1.5, 75, .5), (2, 70, 1)], [(0, 73, 1), (1, 76, 1), (2, 79, 1)], [(0, 77, .5), (.5, 76, .5), (1, 74, 2)]]
    turn = [[(0, 74, 1), (1, 77, .5), (1.5, 76, .5), (2, 74, .5), (2.5, 77, .5)], [(0, 79, 1), (1, 82, 1), (2, 79, .5), (2.5, 77, .5)], [(0, 76, .5), (.5, 79, .5), (1, 76, .5), (1.5, 73, .5), (2, 69, 1)], [(0, 74, 2), (2, 69, 1)],
            [(0, 70, .5), (.5, 74, .5), (1, 77, 1), (2, 82, 1)], [(0, 79, 1), (1, 75, .5), (1.5, 74, .5), (2, 70, 1)], [(0, 69, .5), (.5, 73, .5), (1, 76, .5), (1.5, 79, .5), (2, 81, 1)], [(0, 77, .5), (.5, 76, .5), (1, 74, 2)]]
    reply = [[(0, 60, 2), (2, 65, 1)], [(0, 64, 2), (2, 67, 1)], [(0, 65, 1.5), (1.5, 64, .5), (2, 62, 1)], [(0, 58, 3)], [(0, 62, 2), (2, 67, 1)], [(0, 67, 1.5), (1.5, 65, .5), (2, 63, 1)], [(0, 64, 2), (2, 62, 1)], [(0, 61, 3)]]
    under = [[(0, 57, 3)], [(0, 58, 2), (2, 62, 1)], [(0, 61, 2), (2, 57, 1)], [(0, 62, 3)], [(0, 62, 2), (2, 58, 1)], [(0, 58, 2), (2, 55, 1)], [(0, 57, 2), (2, 61, 1)], [(0, 62, 3)]]
    lament = {1: [(1.5, 77, .5), (2, 76, 1)], 3: [(1, 74, 2)], 5: [(1.5, 79, .5), (2, 77, 1)], 6: [(1, 76, 2)], 7: [(1, 73, 2)]}
    last = [[(0, 74, 3)], [(0, 79, 1), (1, 77, 1), (2, 74, 1)], [(0, 77, 2), (2, 74, 1)], [(0, 76, 3)], [(0, 74, 1), (1, 70, 1), (2, 77, 1)], [(0, 75, 2), (2, 79, 1)], [(0, 74, 1.5), (1.5, 76, .5), (2, 74, 1)], [(0, 73, 3)]]
    s = Score(48 * 3, 88, 24, 5)
    tension = Score(48 * 3, 88, 24, 5)
    KEY, BOW, VIOLA = "cravo", "cello", "violas"

    def key(beat, midi, beats, gain, pan=0.0):
        s.note(KEY, "Normal", beat, midi, beats, gain, pan, release=0.35)

    def accompany(bar, chord, gain, style):
        bass, upper = chord
        at = bar * 3
        key(at, bass, 2.6, gain * 1.15, -0.15)
        if style == "valsa":
            for beat in (1, 2):
                for i, m in enumerate(upper):  # o acorde é arranhado, de baixo para cima
                    key(at + beat + i * 0.03, m, 0.7, gain * (0.5 if beat == 1 else 0.42), -0.1)
        else:  # arpejo em colcheias
            for i, m in enumerate([upper[0], upper[1], upper[2], upper[1] + 12, upper[2]]):
                key(at + 0.5 * (i + 1), m, 1.2, gain * 0.5, -0.2 + 0.1 * i)

    def sing(bar, phrase, gain, double=False):
        for beat, m, beats in phrase:
            key(bar * 3 + beat, m, beats * 1.05, gain, 0.2)
            if double:
                key(bar * 3 + beat + 0.015, m - 12, beats * 1.05, gain * 0.5, 0.1)
            if beats >= 3 and bar % 4 == 3 and bar < 40:  # mordente na nota longa, como pede o cravo
                key(bar * 3 + beat + 1.5, m + 1, 0.12, gain * 0.5, 0.2)
                key(bar * 3 + beat + 1.62, m, 1.3, gain * 0.6, 0.2)

    def bow(bar, phrase, gain, pattern="v3", pan=0.15):
        for beat, m, beats in phrase:
            s.note(BOW, pattern, bar * 3 + beat, m, beats, gain, pan, attack=0.16, release=0.4, loose=0.012)

    def breathe(bar, chord, bars, gain):
        for i, m in enumerate(chord[1]):
            s.note(VIOLA, "v1", bar * 3, m, bars * 3, gain, (-0.3, 0.0, 0.3)[i], attack=0.7, release=1.0, loose=0.02, tone=2600)

    for i in range(8):  # tema: cravo sozinho, com o violoncelo beliscando o baixo
        accompany(i, A[i], 0.5, "valsa")
        sing(i, tune[i], 0.85)
        s.note("cello_pizz", "v1", i * 3, A[i][0], 2.0, 0.35, 0.1)
    for i in range(8):  # variação: o violoncelo entra por baixo
        accompany(8 + i, A[i], 0.48, "valsa")
        sing(8 + i, turn[i], 0.8)
        bow(8 + i, under[i], 0.30, "v1")
        breathe(8 + i, A[i], 1, 0.10)
    for i in range(8):  # resposta em Fá: canta o violoncelo
        accompany(16 + i, B[i], 0.42, "arpejo")
        bow(16 + i, reply[i], 0.55)
        breathe(16 + i, B[i], 1, 0.14)
    for i in range(8):  # respiro: o baixo desce, e o cravo quase para
        if i % 2 == 0:
            accompany(24 + i, C[i], 0.40, "arpejo")
        else:
            key((24 + i) * 3, C[i][0], 2.8, 0.45, -0.15)
        if i in lament:
            sing(24 + i, lament[i], 0.6)
        if i >= 4:
            breathe(24 + i, C[i], 1, 0.10)
    for i in range(8):  # o tema cheio, dobrado em oitavas
        accompany(32 + i, A[i], 0.55, "valsa")
        sing(32 + i, tune[i] if i < 4 else turn[i], 0.9, True)
        bow(32 + i, under[i], 0.42)
        bow(32 + i, [(0, A[i][0] - (12 if A[i][0] >= 48 else 0), 3)], 0.30, "v1", -0.1)
        breathe(32 + i, A[i], 1, 0.16)
    for i in range(8):  # a volta, que se desfaz na dominante e entrega o começo
        accompany(40 + i, D[i], 0.46 - i * 0.015, "valsa" if i < 4 else "arpejo")
        sing(40 + i, last[i], 0.75 - i * 0.03)
        bow(40 + i, [(0, D[i][0], 3)], 0.30 - i * 0.015, "v1")
        breathe(40 + i, D[i], 1, 0.12)

    # Tensão: um coração no bumbo, o arco grave e o tambor que não larga o compasso.
    roots = [chord[0] for part in (A, A, B, C, A, D) for chord in part]
    for bar, root in enumerate(roots):
        tension.hit("bumbo/BDrumNew_hit_v3_rr%d_Sum.wav" % (1 + bar % 2), bar * 3, 0.8)
        tension.hit("bumbo/BDrumNew_hit_v2_rr%d_Sum.wav" % (1 + bar % 2), bar * 3 + 0.4, 0.45)
        for beat in (1, 1.5, 2, 2.5):
            tension.hit("tambor/HDrumL_HitMuted_v2_rr%d_Sum.wav" % (1 + int(beat * 2) % 2), bar * 3 + beat, 0.30 if beat % 1 == 0 else 0.18, 0.25)
        low = root - 12 if root >= 48 else root
        tension.note(BOW, "v3", bar * 3, low, 3, 0.45, -0.15, attack=0.12, release=0.3, tone=900)
        if bar % 4 == 3:  # a segunda menor, que não resolve
            tension.note(BOW, "v1", bar * 3, low + 13, 3, 0.35, 0.3, attack=0.8, release=0.5, tone=1800)
    s.mix.reverb(0.26, 2.6, 4200)
    tension.mix.reverb(0.2, 1.8, 2200)
    return s.mix, tension.mix


def line(text, bar):
    """Lê uma melodia: "D4:1.5 E4:.5 -:1 | ..." (nota:tempos, "-" é pausa, sem número vale 1). Devolve [(tempo, midi, tempos)]."""
    out = []
    for b, part in enumerate(text.split("|")):
        at = 0.0
        for word in part.split():
            name, _, size = word.partition(":")
            size = float(size or 1)
            if name != "-":
                flat = name.replace("Bb", "A#").replace("Eb", "D#").replace("Ab", "G#").replace("Db", "C#").replace("Gb", "F#")
                out.append((b * bar + at, NAMES[flat[:-1]] + 12 * (int(flat[-1]) + 1), size))
            at += size
        assert at == bar, (part, at)
    return out


CHORDS = {"m": (0, 3, 7), "M": (0, 4, 7), "7": (0, 4, 10)}


def chord(name, floor):
    """As três notas de um acorde ("Dm", "BbM", "A7"), na posição mais próxima acima de `floor`."""
    root = line(name[:-1] + "4", 1)[0][1]
    return sorted(floor + (root + step - floor) % 12 for step in CHORDS[name[-1]])


def root_of(name, floor):
    return floor + (line(name[:-1] + "4", 1)[0][1] - floor) % 12


def sing(s, folder, pattern, beat, notes, gain, pan=0.0, shift=0, hold=1.0, **how):
    """Um instrumento toca uma melodia de `line` a partir de `beat`."""
    for at, midi, beats in notes:
        s.note(folder, pattern, beat + at, midi + shift, beats * hold, gain, pan, **how)


BOWED = {"attack": 0.14, "release": 0.4, "loose": 0.012}
SOFT = {"attack": 0.7, "release": 1.1, "loose": 0.02, "tone": 2600}
BLOWN = {"attack": 0.06, "release": 0.25, "loose": 0.01}
DRUM = "bumbo/BDrumNew_hit_v%d_rr%d_Sum.wav"
SKIN = "tambor/HDrumL_HitMuted_v2_rr%d_Sum.wav"


def pads(s, beat, name, beats, gain, floor=55, folder="violas", pattern="v1"):
    for i, m in enumerate(chord(name, floor)):
        s.note(folder, pattern, beat, m, beats, gain, (-0.35, 0.0, 0.35)[i], **SOFT)


def danger(beats, bpm, phrase, seed, chords, bar, hits, bow="baixo_trem", swing=0.5):
    """A camada de tensão: coração no bumbo, contrabaixo tremendo na fundamental e o tambor nos tempos de `hits`."""
    t = Score(beats, bpm, phrase, seed, swing)
    for b, name in enumerate(chords):
        at = b * bar
        t.hit(DRUM % (3, 1 + b % 2), at, 0.8)
        t.hit(DRUM % (2, 1 + b % 2), at + 0.4, 0.45)
        if bar == 4:
            t.hit(DRUM % (3, 2 - b % 2), at + 2, 0.65)
            t.hit(DRUM % (2, 2 - b % 2), at + 2.4, 0.4)
        for i, beat in enumerate(hits):
            t.hit(SKIN % (1 + i % 2), at + beat, 0.30 if beat % 1 == 0 else 0.18, 0.25)
        t.note(bow, "v2" if bow == "baixo_trem" else "v3", at, root_of(name, 31), bar, 0.42, -0.15, attack=0.15, release=0.4, tone=1100)
        if b % 4 == 3:  # a segunda menor, que não resolve
            t.note("violas_trem", "v1", at, root_of(name, 55) + 1, bar, 0.22, 0.3, attack=0.9, release=0.6, tone=2400)
    t.mix.reverb(0.2, 1.8, 2200)
    return t.mix


def menino():
    """Canção de ninar em Lá menor, 3/4: um carrilhão de brinquedo, um piano de armário e uma flauta que chama de longe.
    Canção, resposta da flauta, a canção no piano, o brinquedo que falha e a canção inteira."""
    one = line("A5 C6 E6 | E6:2 D6 | F6 E6 D6 | C6:3 | C6 A5 F5 | D6:2 C6 | B5 C6 D6 | E6:3", 3)
    two = line("A5 C6 E6 | A6:2 G6 | F6 E6 D6 | E6:2 C6 | D6 F6 E6 | C6:2 A5 | B5 D6 G#5 | A5:3", 3)
    call = line("C5:2 F5 | E5:2 G5 | F5:1.5 E5:.5 D5 | E5:2 C5 | D5 F5 Bb5 | A5:2 F5 | E5:1.5 F5:.5 G#5 | B5:3", 3)
    broken = line("A5 C6 E6 | -:3 | F6 E6 -:1 | -:3 | C6 A5 F5 | -:3 | B5:2 C6 | -:3", 3)
    low = line("A4:3 | C5:3 | D5:2 F5 | E5:3 | F4:3 | A4:2 D5 | G#4:3 | B4:3", 3)
    c1 = ["Am", "Am", "Dm", "Am", "FM", "Dm", "EM", "EM"]
    c2 = ["Am", "FM", "Dm", "Am", "Dm", "Am", "E7", "Am"]
    c3 = ["FM", "CM", "Dm", "Am", "BbM", "FM", "EM", "E7"]
    plan = c1 + c2 + c3 + c1 + c1 + c1 + c2
    s = Score(56 * 3, 92, 24, 21)
    for b, name in enumerate(plan):
        at, part = b * 3, b // 8
        if part == 4:  # o brinquedo falha: só o baixo, de dois em dois
            if b % 2 == 0:
                s.note("piano", "pp", at, root_of(name, 45), 5, 0.5, -0.2, release=0.8)
            continue
        loud = (0.34, 0.36, 0.34, 0.40, 0, 0.42, 0.42)[part]
        s.note("piano", "pp", at, root_of(name, 41), 2.8, loud * 1.3, -0.2, release=0.5)
        for beat in (1, 2):
            for m in chord(name, 57):
                s.note("piano", "pp", at + beat, m, 0.9, loud * (0.62 if beat == 1 else 0.5), -0.15, release=0.3)
        if part in (2, 5, 6):
            pads(s, at, name, 3, 0.10 if part == 2 else 0.14, 57)
        if part in (3, 5, 6):
            for beat in (1, 2):
                s.note("violino_pizz", "_p_", at + beat, chord(name, 67)[beat], 0.6, 0.22, 0.4)
    ring = {"release": 1.4}
    sing(s, "glock", "soft", 0, one, 0.20, 0.25, **ring)
    sing(s, "glock", "soft", 24, two, 0.20, 0.25, **ring)
    sing(s, "flauta", "v1", 48, call, 0.27, 0.1, **BLOWN)
    sing(s, "piano", "mf", 72, one, 0.46, 0.1, -12, release=0.5)
    sing(s, "violinos", "v1", 72, low, 0.16, 0.3, **BOWED)
    sing(s, "glock", "soft", 96, broken, 0.19, 0.3, **ring)
    s.note("glock", "soft", 96 + 10, 87, 2, 0.12, 0.5, **ring)  # uma nota que não é dali
    s.note("baixo", "v1", 96 + 9, 39, 6, 0.28, -0.2, **SOFT)
    s.note("baixo", "v1", 96 + 18, 40, 6, 0.28, -0.2, **SOFT)
    sing(s, "glock", "medium", 120, one, 0.18, 0.25, **ring)
    sing(s, "flauta", "v1", 120, one, 0.20, -0.1, -12, **BLOWN)
    sing(s, "glock", "medium", 144, two, 0.18, 0.25, **ring)
    sing(s, "piano", "mf", 144, two, 0.36, 0.0, -12, release=0.5)
    s.mix.reverb(0.3, 2.6, 4600)
    return s.mix, danger(56 * 3, 92, 24, 21, plan, 3, (1, 2))


def gatuno():
    """Passo de gato em Ré menor, 4/4 balançado: contrabaixo beliscado, clarinete que espia e madeira que estala.
    Tema, tema com o fagote, a fuga no violino beliscado, o esconderijo e o tema com todos."""
    tune = line("-:.5 D4:.5 E4:.5 F4:.5 A4 - | -:.5 G#4:.5 A4:.5 F4:.5 D4 - | -:.5 G4:.5 A4:.5 Bb4:.5 D5 C5:.5 Bb4:.5 | A4 - F4:.5 E4:.5 D4 | "
                "-:.5 D5:.5 D5:.5 Bb4:.5 F4 - | -:.5 C#5:.5 C#5:.5 G4:.5 E4 - | F4:.5 E4:.5 D4:.5 C#4:.5 D4 A4 | -:2 E4:.5 G4:.5 C#4", 4)
    answer = line("-:3 D3:.5 F3:.5 | -:2 F3:.5 D3:.5 A2 | -:3 Bb2:.5 D3:.5 | -:2 A2 D3 | -:3 Bb2:.5 D3:.5 | -:3 A2:.5 C#3:.5 | -:2 F3:.5 D3:.5 F3 | A2:.5 C#3:.5 E3 -:2", 4)
    chase = line("G4:.5 Bb4:.5 D5:.5 Bb4:.5 G5 D5 | F5:.5 Eb5:.5 D5:.5 C5:.5 Bb4 G4 | F4:.5 A4:.5 D5:.5 A4:.5 F5 D5 | E5:.5 D5:.5 C#5:.5 D5:.5 A4:2 | "
                 "G4:.5 Bb4:.5 Eb5:.5 Bb4:.5 G5 Eb5 | F5:.5 Eb5:.5 D5:.5 Eb5:.5 Bb4 G4 | E4:.5 G4:.5 C#5:.5 G4:.5 E5 C#5 | G5:.5 E5:.5 C#5:.5 Bb4:.5 A4 -", 4)
    peek = line("-:4 | -:.5 D4:.5 E4:.5 F4:.5 - - | -:4 | -:.5 G#4:.5 A4 -:2 | -:4 | -:.5 D5:.5 C#5:.5 Bb4:.5 - - | -:4 | -:3 E4:.5 C#4:.5", 4)
    a = ["Dm", "Dm", "Gm", "Dm", "BbM", "A7", "Dm", "A7"]
    c = ["Gm", "Gm", "Dm", "Dm", "EbM", "EbM", "A7", "A7"]
    plan = a + a + c + a + a + a
    s = Score(48 * 4, 106, 32, 22, 0.62)
    for b, name in enumerate(plan):
        at, part = b * 4, b // 8
        low = root_of(name, 34)
        after = root_of(plan[(b + 1) % 48], 34)
        fifth = low + 7
        if part == 3:  # escondido: só um passo por compasso
            s.note("baixo_pizz", "v1", at, low, 1.4, 0.75, -0.1)
            if b % 2:
                s.note("baixo_pizz", "v1", at + 3.5, after + 1, 0.5, 0.5, -0.1)
        else:
            for i, m in enumerate((low, fifth, low + 12 if b % 2 else fifth - 2, after + (1 if b % 4 < 2 else -1))):  # o último passo escorrega para o próximo
                s.note("baixo_pizz", "v3" if part in (2, 4) else "v1", at + i, m, 0.95, 0.85 if i == 0 else 0.68, -0.1)
        for beat in ((1, 3) if part != 3 else (2,)):
            s.hit("bloco/wood_click_pp_rr%d.wav" % (1 + (b + beat) % 3), at + beat, 0.30, 0.45)
            if part in (2, 4) and beat == 3:
                s.hit("bloco/wood_click_mp.wav", at + 3.5, 0.16, 0.5)
        if part in (1, 4, 5):
            for beat in (1, 3) if part != 5 else (1,):
                for i, m in enumerate(chord(name, 62)):
                    s.note("violino_pizz", "_p_", at + beat + i * 0.02, m, 0.4, 0.20, 0.35)
        if part in (2, 4):
            pads(s, at, name, 4, 0.10, 57)
    toot = {"release": 0.15}
    sing(s, "clarinete_stac", "v2", 0, tune, 0.50, 0.15, **toot)
    sing(s, "clarinete_stac", "v2", 32, tune, 0.50, 0.15, **toot)
    sing(s, "fagote_stac", "v2", 32, answer, 0.48, -0.3, **toot)
    sing(s, "violino_pizz", "_f_", 64, chase, 0.50, 0.25, release=0.4)
    sing(s, "clarinete_stac", "v1", 96, peek, 0.42, 0.4, **toot)
    sing(s, "clarinete_stac", "v3", 128, tune, 0.50, 0.15, **toot)
    sing(s, "violino_pizz", "_f_", 128, tune, 0.30, 0.3, 12, release=0.4)
    sing(s, "fagote_stac", "v2", 128, answer, 0.48, -0.3, **toot)
    sing(s, "fagote_stac", "v2", 160, tune, 0.48, -0.2, -12, **toot)
    sing(s, "clarinete_stac", "v1", 160, peek, 0.38, 0.4, **toot)
    s.mix.reverb(0.2, 1.7, 3800)
    return s.mix, danger(48 * 4, 106, 32, 22, plan, 4, (0.5, 1, 1.5, 2.5, 3, 3.5), swing=0.62)


def faminto():
    """Um coração pesado em Dó menor, 4/4 lento: tuba e contrabaixo mastigam duas notas, o fagote reclama e os trombones respondem.
    Fome, lamento, um estômago vazio, e a fome inteira."""
    moan = line("G3:2 Ab3 G3 | Eb3:3 - | F3:2 Ab3 F3 | Eb3:1.5 D3:.5 C3:2 | Ab3:2 C4 Bb3 | Ab3:2 F3:2 | Db3 F3 Ab3:1.5 G3:.5 | G3:2 B2:2", 4)
    roar = line("C3:3 C3 | G3:2 Gb3:2 | F3:3 Ab3 | G3:2 Eb3:2 | Eb3:3 Ab3 | C4:2 Ab3:2 | Ab3:2 F3 Db3 | D3:2 G3:2", 4)
    c = ["Cm", "Cm", "DbM", "Cm", "AbM", "Fm", "DbM", "GM"]
    hollow = ["Cm", "DbM", "Cm", "DbM", "Cm", "GM"]
    plan = c + c + hollow + c
    s = Score(30 * 4, 66, 16, 23)
    for b, name in enumerate(plan):
        at = b * 4
        low = root_of(name, 31)
        empty = 16 <= b < 22
        full = b >= 22
        s.hit(DRUM % (5 if full else 3, 1 + b % 2), at, 0.62 if full else 0.7)
        s.hit(DRUM % (2, 1 + b % 2), at + 0.35, 0.45)
        if not empty:
            s.hit(DRUM % (3, 2 - b % 2), at + 2, 0.55)
            s.hit(DRUM % (2, 2 - b % 2), at + 2.35, 0.38)
            for beat, m, size in ((0, low, 1.5), (1.5, low, 0.5), (2, low + 1, 1.0), (3, low, 1.0)):  # mastiga: a nota e a vizinha
                s.note("tuba", "v2" if full else "v1", at + beat, m, size * 0.85, 0.40 if full else 0.34, -0.2, attack=0.03, release=0.2, tone=1500)
                s.note("baixo", "v3" if full else "v1", at + beat, m, size * 0.9, 0.36, 0.15, attack=0.05, release=0.2)
        else:
            s.note("baixo_trem", "v1", at, low, 4, 0.36, 0.1, attack=0.8, release=0.9)
        if full:
            pads(s, at, name, 4, 0.22, 48, "cello", "v1")
        if b % 4 == 0:  # dois sinos que não combinam
            s.note("sinos", "_pp?_", at, 60, 6, 0.13, -0.5, release=2.5)
            s.note("sinos", "_pp?_", at + 2, 66, 6, 0.11, 0.5, release=2.5)
    sing(s, "fagote", "v1", 32, moan, 0.55, 0.2, **BLOWN)
    sing(s, "cello", "v1", 32, moan, 0.26, 0.3, -12, **BOWED)
    for k, m in enumerate((67, 66, 63)):  # o estômago vazio: um gemido que desce
        s.note("violas_trem", "v1", 64 + k * 8, m, 7, 0.24, 0.35, attack=1.5, release=1.5)
        s.note("fagote", "v1", 64 + k * 8 + 4, m - 24, 3, 0.36, -0.2, attack=0.3, release=0.8)
    sing(s, "trombone", "v1", 88, roar, 0.46, -0.1, **BLOWN)
    sing(s, "fagote", "v2", 88, moan, 0.36, 0.25, **BLOWN)
    s.hit("prato/susCymb1_cresc_4s.wav", 84.2, 0.16, 0.1)
    s.mix.reverb(0.26, 2.4, 3000)
    return s.mix, danger(30 * 4, 66, 16, 23, plan, 4, (1, 1.5, 2.5, 3, 3.5))


def desenterrado():
    """Um enterro ao contrário, em Sol menor: sinos de igreja, contrabaixo com arco, um canto de violoncelo e uma flauta que é quase só sopro.
    Os sinos, o canto, a cova aberta e os dois juntos."""
    toll = line("Bb4:2 A4:2 | Bb4:2 G4:2 | Ab4:4 | G4:4 | Bb4:2 G4:2 | Eb5:2 C5:2 | A4:4 | D4:4", 4)
    chant = line("G3:3 A3 | Bb3:2 A3 G3 | C4:3 Bb3 | Bb3:2 G3:2 | G3:2 Bb3 Eb4 | D4:2 C4 Bb3 | A3:3 G3 | F#3:4", 4)
    breath = line("- D5:3 | C5 Bb4:3 | - Eb5:2 D5 | C#5:4 | -:4 | D5:4", 4)
    c = ["Gm", "Gm", "AbM", "Gm", "EbM", "Cm", "D7", "DM"]
    open_grave = ["Gm", "Gm", "Cm", "A7", "EbM", "D7"]
    plan = c + c + open_grave + c
    s = Score(30 * 4, 63, 16, 24)
    for b, name in enumerate(plan):
        at, grave = b * 4, 16 <= b < 22
        low = root_of(name, 31)
        s.note("baixo", "v1", at, low, 4, 0.34 if not grave else 0.22, -0.15, attack=0.5, release=0.9)
        if not grave:
            s.note("harpa", "v2", at, low + 12, 4, 0.40, 0.25, release=1.2)
            s.note("harpa", "v2", at + 2, low + 19, 2, 0.26, 0.25, release=1.0)
        else:
            for i, m in enumerate(chord(name, 50) + chord(name, 62)):  # a harpa sobe devagar, como quem tira a terra
                s.note("harpa", "v2", at + i * 0.5, m, 3, 0.30, 0.1 + i * 0.06, release=1.5)
        if 8 <= b < 16 or b >= 22:
            pads(s, at, name, 4, 0.15 if b < 22 else 0.20, 55)
        if b >= 22:
            for i, m in enumerate(chord(name, 67)[:2]):
                s.note("violinos", "v1", at, m, 4, 0.10, (-0.4, 0.4)[i], **SOFT)
        if b % 2 == 0 and not grave:
            s.hit(DRUM % (2, 1 + b // 2 % 2), at, 0.7)
    for start, gain in ((0, 0.26), (88, 0.24)):
        sing(s, "sinos", "_pp?_" if start == 0 else "_(f|ff|fff|p)_", start, toll, gain, 0.15, hold=1.3, release=3.0, loose=0.015)
    sing(s, "cello", "v1", 32, chant, 0.52, 0.1, **BOWED)
    sing(s, "flauta", "v1", 64, breath, 0.28, 0.3, attack=0.25, release=0.9, tone=3500)
    sing(s, "cello", "v3", 88, chant, 0.44, -0.1, **BOWED)
    sing(s, "flauta", "v1", 88, chant, 0.16, 0.4, 24, attack=0.2, release=0.6, tone=3500)
    s.hit("prato/susCymb1_bow_7.wav", 30, 0.12, 0.6)
    s.hit("prato/susCymb1_bow_13.wav", 62, 0.12, -0.6)
    s.hit("prato/susCymb1_bow_7.wav", 84, 0.10, 0.4)
    s.mix.reverb(0.38, 3.6, 3000)
    return s.mix, danger(30 * 4, 63, 16, 24, plan, 4, (1.5, 2, 3.5))


def marionetista():
    """Teatrinho de bonecos em Lá menor, 3+3+2: marimba, fagote aos pulos e um violino que puxa os fios.
    A dança na marimba, a dança com a banda, a valsa do titereiro, os fios soltos e a dança de novo."""
    dance = line("A5:1.5 E5:1.5 F5 | F5:1.5 C5:1.5 D5 | E5:1.5 B4:1.5 G#4 | A4 C5 E5 A5 | A5:1.5 F5:1.5 D5 | E5:1.5 C5:1.5 A4 | G#4 B4 D5 F5 | E5:2 A5:2", 4)
    strings = line("D5:3 E5 | F5:2 E5 D5 | C5:3 D5 | E5:2 C5:2 | F5:3 G5 | A5:2 F5:2 | E5:2 D5 B4 | G#4:4", 4)
    jerk = line("A5:1.5 E5:.5 -:2 | -:4 | F5:1.5 C5:.5 -:2 | -:4 | E5:1.5 B4:.5 -:2 | -:4 | G#4 B4 D5 F5 | -:4", 4)
    a = ["Am", "FM", "EM", "Am", "Dm", "Am", "E7", "Am"]
    v = ["Dm", "Dm", "Am", "Am", "FM", "Dm", "E7", "EM"]
    loose = ["Am", "Am", "FM", "FM", "EM", "EM", "E7", "E7"]
    plan = a + a + v + loose + a + a
    s = Score(48 * 4, 108, 32, 25)
    for b, name in enumerate(plan):
        at, part = b * 4, b // 8
        low = root_of(name, 40)
        tones = chord(name, 57)
        if part == 3:
            if b % 2 == 0:
                s.note("marimba", "soft", at, low, 1.5, 0.5, -0.2, release=0.5)
                s.note("baixo_pizz", "v1", at, low, 2, 0.5, 0.0)
            continue
        for beat, loud in ((0, 1.0), (1.5, 0.8), (3, 0.7)):  # 3 + 3 + 2, como um boneco que anda aos trancos
            s.note("baixo_pizz", "v1", at + beat, low if beat != 3 else low + 7, 0.9, 0.62 * loud, -0.05)
            if part in (1, 2, 4):
                s.note("fagote_stac", "v1", at + beat, low + (12 if beat == 3 else 0), 0.4, 0.34 * loud, -0.35)
        if part != 2:
            for i in range(8):  # a marimba não para quieta
                if i not in (0, 3, 6):
                    s.note("marimba", "soft", at + i * 0.5, tones[i % 3], 0.5, 0.26, -0.3, release=0.3)
            s.hit("bloco/wood_click_pp_rr%d.wav" % (1 + b % 3), at + 1.5, 0.22, 0.5)
            s.hit("bloco/wood_click_pp_rr%d.wav" % (1 + (b + 1) % 3), at + 3, 0.18, 0.5)
        else:
            for i, m in enumerate(tones + [tones[1]]):
                s.note("harpa", "v2", at + i, m, 1.5, 0.30, -0.25, release=0.6)
        if part in (2, 4):
            pads(s, at, name, 4, 0.12, 57)
    knock = {"release": 0.5}
    sing(s, "marimba", "med", 0, dance, 0.58, 0.2, **knock)
    sing(s, "marimba", "med", 32, dance, 0.50, 0.2, **knock)
    sing(s, "violino_pizz", "_f_", 32, dance, 0.34, 0.35, release=0.4)
    sing(s, "violino", "_p", 64, strings, 0.34, 0.15, **BOWED)
    sing(s, "marimba", "soft", 96, jerk, 0.50, 0.3, **knock)
    for at, m in ((100, 76), (108, 77), (116, 80), (124, 83)):  # um fio que se estica
        s.note("violino", "_p", at, m, 3.5, 0.17, 0.5, attack=1.2, release=0.5)
        s.note("violino", "_p", at, m + 1, 3.5, 0.10, 0.55, attack=1.8, release=0.5)
    sing(s, "marimba", "med", 128, dance, 0.50, 0.2, **knock)
    sing(s, "violino", "_p", 128, dance, 0.24, 0.3, attack=0.04, release=0.2)
    sing(s, "marimba", "soft", 160, dance, 0.56, 0.2, -12, **knock)
    sing(s, "violino_pizz", "_p_", 160, jerk, 0.32, 0.4, release=0.4)
    s.mix.reverb(0.22, 1.9, 4200)
    return s.mix, danger(48 * 4, 108, 32, 25, plan, 4, (0.5, 1, 1.5, 2, 2.5, 3, 3.5))


def estranho():
    """Um desconhecido senta à mesa: Mi menor, 4/4, violoncelos que andam, um piano grave e uma trompa abafada.
    Passos, a trompa, o piano sozinho e a conversa inteira."""
    horn = line("B3:2 G3 A3 | B3:3 - | C4:2 B3 G3 | F#3:4 | E3 G3 B3 E4 | C4:2 A3:2 | A3 C4 F4:2 | D#4:2 B3:2", 4)
    keys = line("-:.5 B4:.5 E5 -:2 | G5 F#5 E5:2 | -:.5 G4:.5 C5 -:2 | D#5 C5 B4:2 | -:.5 B4:.5 E5 G5:2 | A5 G5 E5 C5 | F5:2 E5 C5 | B4:4", 4)
    a = ["Em", "Em", "CM", "BM", "Em", "Am", "FM", "B7"]
    plan = a * 5
    s = Score(40 * 4, 92, 16, 26)
    for b, name in enumerate(plan):
        at, part = b * 4, b // 8
        low = root_of(name, 36)
        tones = chord(name, 52)
        if part == 3:  # sobra o piano
            s.note("piano", "pp", at, low, 3.8, 0.50, -0.2, release=0.8)
            s.note("piano", "pp", at + 2, tones[1], 1.8, 0.30, -0.1, release=0.6)
            s.note("piano", "pp", at + 2, tones[2], 1.8, 0.30, -0.1, release=0.6)
        else:
            walk = (low + 12, tones[0], low + 12, tones[1], low + 12, tones[2], low + 12, tones[1])
            for i, m in enumerate(walk):
                s.note("cello_spic", "v%d_RR%d" % (2 if part in (2, 4) else 1, 1 + i % 2), at + i * 0.5, m, 0.45, 0.42 if i % 4 == 0 else 0.28, 0.2, release=0.15)
            s.note("piano", "pp", at, low, 3.5, 0.46, -0.25, release=0.7)
            s.note("baixo_pizz", "v1", at, low, 1.5, 0.5, 0.0)
            s.note("baixo_pizz", "v1", at + 2.5, low, 1.0, 0.32, 0.0)
        if part in (2, 4):
            pads(s, at, name, 4, 0.17, 55)
            s.hit(DRUM % (3, 1 + b % 2), at, 0.42)
            s.hit(SKIN % 1, at + 2, 0.3, 0.2)
    sing(s, "trompa_surda", "v1", 32, horn, 0.40, -0.1, **BLOWN)
    sing(s, "piano", "mf", 64, keys, 0.42, 0.2, release=0.6)
    sing(s, "cello", "v1", 64, horn, 0.30, 0.0, **BOWED)
    sing(s, "piano", "pp", 96, keys, 0.50, 0.2, release=1.0)
    sing(s, "trompa", "v1", 128, horn, 0.34, -0.15, **BLOWN)
    sing(s, "violinos", "v1", 128, horn, 0.24, 0.25, 12, **BOWED)
    s.mix.reverb(0.24, 2.0, 3600)
    return s.mix, danger(40 * 4, 92, 16, 26, plan, 4, (1, 1.5, 2.5, 3, 3.5))


def menu():
    """O Arquivo, antes de qualquer duelo: Ré menor, devagar. A harpa vira as páginas, o piano lembra quatro notas,
    o violoncelo conta a história, o violino a repete mais alto e a harpa fecha o livro."""
    memory = line("-:4 | A4 D5 E5 F5 | -:4 | E5:1.5 D5:.5 C5:2 | -:4 | A4 D5 F5 E5 | -:4 | C#5:3 -", 4)
    story = line("A3:3 D4 | F4:2 E4 D4 | C4:3 A3 | G3:2 C4 E4 | D4:3 Bb3 | A3:2 D4 F4 | G4:2 F4 Eb4 | E4:4", 4)
    higher = line("A4:3 D5 | F5:2 G5 F5 | A5:3 F5 | E5:2 D5 C5 | Bb4:2 D5 G5 | F5:2 E5 D5 | Eb5:2 G5 F5 | E5:2 C#5:2", 4)
    c = ["Dm", "BbM", "FM", "CM", "Gm", "Dm", "EbM", "A7"]
    s = Score(32 * 4, 70, 16, 27)
    for b, name in enumerate(c * 4):
        at, part = b * 4, b // 8
        low = root_of(name, 38)
        tones = chord(name, 50)
        s.note("harpa", "v2", at, low, 4, 0.50, -0.1, release=1.5)
        for i, m in enumerate((tones[0], tones[1], tones[2], tones[0] + 12, tones[2], tones[1], tones[0])):
            if part == 3 and i > 4:
                continue
            s.note("harpa", "v2", at + 0.5 + i * 0.5, m, 2, 0.30, -0.2 + i * 0.07, release=1.2)
        if part:
            s.note("baixo", "v1", at, low, 4, 0.20 if part != 2 else 0.28, -0.1, attack=0.5, release=0.8)
        if part in (1, 2):
            pads(s, at, name, 4, 0.10 if part == 1 else 0.17, 57)
    sing(s, "piano", "pp", 0, memory, 0.80, 0.2, release=1.2)
    sing(s, "cello", "v1", 32, story, 0.50, 0.1, **BOWED)
    sing(s, "violino", "_p", 64, higher, 0.34, 0.15, **BOWED)
    sing(s, "cello", "v1", 64, story, 0.26, -0.2, **BOWED)
    sing(s, "piano", "pp", 96, memory, 0.74, 0.2, release=1.5)
    sing(s, "flauta", "v1", 96, line("D5:4 | -:4 | C5:4 | -:4 | Bb4:4 | -:4 | Bb4:4 | -:4", 4), 0.18, 0.35, attack=0.5, release=1.2, tone=3500)
    s.mix.reverb(0.32, 3.0, 4200)
    return s.mix, None


def quill():
    """Alguém paciente ensina um jogo estranho: Mi menor, devagar. O piano pergunta, o clarinete responde baixinho,
    e o violoncelo beliscado espera os dois. Muito silêncio, para dar tempo de ler."""
    ask = line("- B4 E5 F#5 | G5:3 - | - A4 C5 E5 | D5:2 B4 - | - G4 C5 E5 | F#5 E5 C5 - | - F#4 A4 D#5 | B4:3 -", 4)
    reply = line("-:4 | - E4 G4 B4 | A4:3 - | - B4 A4 G4 | E4:3 - | -:4 | - C5 B4 A4 | F#4:3 -", 4)
    far = line("E5:3 - | D5:3 - | C5 E5 A5:2 | G5:3 - | E5:3 G5 | F#5 E5 C5:2 | C5:2 A4:2 | B4:3 -", 4)
    a = ["Em", "Em", "Am", "Em", "CM", "Am", "B7", "B7"]
    c = ["CM", "GM", "Am", "Em", "CM", "Am", "FM", "B7"]
    s = Score(32 * 4, 74, 32, 28)
    for b, name in enumerate(a + a + c + a):
        at, part = b * 4, b // 8
        low = root_of(name, 36)
        tones = chord(name, 52)
        s.note("cello_pizz", "v2", at, low, 2, 0.46, -0.15)
        s.note("cello_pizz", "v1", at + 2, tones[b % 3], 1.5, 0.34, -0.1)
        if b % 2:
            s.note("cello_pizz", "v1", at + 3, tones[(b + 1) % 3], 1, 0.26, -0.1)
        if part == 2:
            for i, m in enumerate(tones):
                s.note("piano", "pp", at + i * 0.04, m, 3.6, 0.40, -0.15, release=1.0)
        if part in (2, 3):
            pads(s, at, name, 4, 0.08, 55)
    sing(s, "piano", "pp", 0, ask, 0.80, 0.2, release=1.2)
    sing(s, "piano", "pp", 32, ask, 0.70, 0.2, release=1.2)
    sing(s, "clarinete", "v1", 32, reply, 0.30, 0.3, attack=0.12, release=0.4, tone=3000)
    sing(s, "clarinete", "v1", 64, far, 0.28, 0.25, -12, attack=0.12, release=0.4, tone=3000)
    sing(s, "piano", "pp", 96, ask, 0.72, 0.2, release=1.2)
    sing(s, "clarinete", "v1", 96, reply, 0.28, 0.3, attack=0.12, release=0.4, tone=3000)
    s.mix.reverb(0.3, 2.6, 3600)
    return s.mix, None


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


TRACKS = {"menino": menino, "gatuno": gatuno, "faminto": faminto, "desenterrado": desenterrado, "nobre": nobre, "mercenaria": mercenaria,
          "marionetista": marionetista, "estranho": estranho, "menu": menu, "quill": quill}

RECORDED = set(TRACKS) - {"mercenaria"}


def save(name, loop):
    out = AUDIO / f"musica_{name}.ogg"
    raw = (loop.T.astype(np.float32)).tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", str(out)], input=raw, check=True)
    print("gerado", out.name, round(loop.shape[1] / RATE, 1), "s")


if __name__ == "__main__":
    wanted = sys.argv[1:]
    if "--notas" in wanted:
        at = wanted.index("--notas")
        NOTES = Path(wanted[at + 1])
        del wanted[at: at + 2]
    for name in wanted or [track for track in TRACKS if track not in RECORDED or NOTES != Path(".")]:
        made = TRACKS[name]()
        if name in RECORDED:
            save(name, made[0].render())
            if made[1]:
                save(name + "_tensao", made[1].render())
        else:
            save(name, made.render())
