#!/usr/bin/env python3
"""Compõe e sintetiza as músicas chiptune do Remorse Chess (assets/music/*.ogg).

Uso: python3 tools/gen_music.py   (precisa de numpy e ffmpeg com libvorbis)

As músicas são escritas aqui como partitura: (nota, duração em tempos).
Cada faixa é um loop perfeito: o final das notas que passam do fim do loop
é somado ao começo, então não há "clique" nem pausa ao repetir.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")
rng = np.random.default_rng(1)

NOTE_INDEX = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6,
              "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def midi(name):
    """'A4' -> 69."""
    n, octave = name[:-1], int(name[-1])
    return 12 * (octave + 1) + NOTE_INDEX[n]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


CHORDS = {  # notas do acorde (MIDI, oitava 3) para baixo e arpejo
    "Am": ["A3", "C4", "E4"], "F": ["F3", "A3", "C4"], "C": ["C3", "E3", "G3"],
    "G": ["G3", "B3", "D4"], "Dm": ["D3", "F3", "A3"], "E": ["E3", "G#3", "B3"],
}

# ---------------------------------------------------------------- instrumentos


def osc(freq, n, shape, duty=0.5, vibrato=0.0, vib_delay=0.15):
    t = np.arange(n) / SR
    f = np.full(n, freq, dtype=float)
    if vibrato:
        ramp = np.clip((t - vib_delay) / 0.2, 0, 1)
        f *= 1 + vibrato * ramp * np.sin(2 * np.pi * 5.2 * t)
    ph = np.cumsum(f) / SR % 1.0
    if shape == "pulse":
        return np.where(ph < duty, 1.0, -1.0)
    if shape == "tri":
        return 4 * np.abs(ph - 0.5) - 1
    if shape == "sine":
        return np.sin(2 * np.pi * ph)
    raise ValueError(shape)


def adsr(n, a=0.005, d=0.08, s=0.6, r=0.06):
    e = np.full(n, s)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = max(1, min(na, n))
    e[:na] = np.linspace(0, 1, na)
    if na < n:
        k = min(nd, n - na)
        e[na:na + k] = np.linspace(1, s, k)
    nr = min(nr, n)
    e[n - nr:] *= np.linspace(1, 0, nr)
    return e


class Track:
    def __init__(self, bpm, bars, beats_per_bar=4):
        self.spb = 60.0 / bpm  # segundos por tempo
        self.bpb = beats_per_bar
        self.length = int(bars * beats_per_bar * self.spb * SR)
        self.buf = np.zeros(self.length + SR * 3)  # folga para caudas (depois "dobradas" no início)

    def at(self, beat):
        return int(beat * self.spb * SR)

    def add(self, start_beat, sig):
        i = self.at(start_beat)
        self.buf[i:i + len(sig)] += sig

    def note(self, beat, dur, m, shape="pulse", vol=0.2, duty=0.25, vibrato=0.0, legato=0.92,
             a=0.005, d=0.08, s=0.6, r=0.06):
        n = int(dur * self.spb * SR * legato) + int(r * SR)
        sig = osc(hz(m), n, shape, duty, vibrato) * adsr(n, a, d, s, r) * vol
        self.add(beat, sig)

    def kick(self, beat, vol=0.5):
        n = int(0.16 * SR)
        t = np.arange(n) / SR
        f = 45 + 110 * np.exp(-t * 35)
        sig = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 18) * vol
        self.add(beat, sig)

    def hat(self, beat, vol=0.06, length=0.035):
        n = int(length * SR)
        x = rng.uniform(-1, 1, n)
        x = np.diff(x, prepend=0)  # passa-alta simples: chiado fino
        self.add(beat, x * np.exp(-np.arange(n) / SR * 90) * vol)

    def snare(self, beat, vol=0.12):
        n = int(0.12 * SR)
        t = np.arange(n) / SR
        x = rng.uniform(-1, 1, n) * np.exp(-t * 28) + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 40) * 0.5
        self.add(beat, x * vol)

    def melody(self, start_beat, phrase, octave_shift=0, **kw):
        b = start_beat
        for name, dur in phrase:
            if name != ".":
                self.note(b, dur, midi(name) + 12 * octave_shift, **kw)
            b += dur
        return b

    def render(self):
        loop = self.buf[: self.length].copy()
        tail = self.buf[self.length:]
        loop[: len(tail)] += tail  # caudas do fim continuam no começo do loop
        # eco curto (sala pequena), também circular
        d = int(0.19 * SR)
        loop += np.roll(loop, d) * 0.22 + np.roll(loop, 2 * d) * 0.08
        # passa-baixa leve para tirar a aspereza das ondas quadradas
        y = np.empty_like(loop)
        acc = loop[-1]
        k = 0.45
        for i in range(len(loop)):
            acc += k * (loop[i] - acc)
            y[i] = acc
        y /= max(1e-9, np.max(np.abs(y)))
        return y * 0.85


# ---------------------------------------------------------------- composições

def menu_theme():
    """'Remorso': lá menor, lento, melancólico. 8 compassos x 2 (a 2ª vez com harmonia)."""
    prog = ["Am", "F", "C", "E", "Am", "F", "Dm", "E"]
    mel = [
        [("E5", 2), ("D5", 1), ("C5", 1)],
        [("C5", 1.5), ("B4", 0.5), ("A4", 2)],
        [("G4", 1), ("C5", 1), ("E5", 1), ("G5", 1)],
        [("E5", 1.5), ("D5", 0.5), ("B4", 1), ("G#4", 1)],
        [("A4", 1), ("C5", 1), ("E5", 1), ("A5", 1)],
        [("G5", 1.5), ("F5", 0.5), ("E5", 1), ("C5", 1)],
        [("D5", 1), ("F5", 1), ("E5", 1), ("D5", 1)],
        [("B4", 2), ("G#4", 1), ("B4", 1)],
    ]
    # harmonia (segunda voz, terças abaixo) para a repetição
    harm = [
        [("C5", 2), ("B4", 1), ("A4", 1)],
        [("A4", 1.5), ("G4", 0.5), ("F4", 2)],
        [("E4", 1), ("G4", 1), ("C5", 1), ("E5", 1)],
        [("B4", 1.5), ("B4", 0.5), ("G#4", 1), ("E4", 1)],
        [("E4", 1), ("A4", 1), ("C5", 1), ("E5", 1)],
        [("C5", 1.5), ("C5", 0.5), ("C5", 1), ("A4", 1)],
        [("A4", 1), ("D5", 1), ("C5", 1), ("A4", 1)],
        [("G#4", 2), ("E4", 1), ("G#4", 1)],
    ]
    tr = Track(bpm=70, bars=16)
    for rep in range(2):
        for bar, chord in enumerate(prog):
            b0 = (rep * 8 + bar) * 4
            notes = [midi(n) for n in CHORDS[chord]]
            # baixo: semibreve + quinta
            tr.note(b0, 2, notes[0] - 12, "tri", vol=0.32, s=0.8, r=0.1)
            tr.note(b0 + 2, 2, notes[0] - 12 + (7 if chord != "E" else 7), "tri", vol=0.26, s=0.8, r=0.1)
            # arpejo em colcheias, bem baixinho
            pattern = [0, 1, 2, 1, 2, 1, 0, 1] if rep == 0 else [0, 1, 2, 4, 2, 1, 2, 1]
            for i, p in enumerate(pattern):
                m = notes[p % 3] + 12 * (p // 3) + 12
                tr.note(b0 + i * 0.5, 0.5, m, "pulse", vol=0.05, duty=0.125, s=0.3, d=0.1, r=0.03)
            # melodia
            tr.melody(b0, mel[bar], vol=0.15 if rep == 0 else 0.17, duty=0.25 if rep == 0 else 0.5,
                      vibrato=0.006, s=0.55, r=0.12)
            if rep == 1:
                tr.melody(b0, harm[bar], vol=0.08, shape="tri", s=0.7, r=0.1)
                tr.hat(b0 + 1, 0.025)
                tr.hat(b0 + 3, 0.025)
    return tr.render()


def game_theme():
    """'Consciência': lá menor, andamento médio, discreto para não atrapalhar a partida."""
    prog = ["Am", "F", "C", "G"]
    phrase_a = [
        [("A4", 0.5), ("C5", 0.5), ("E5", 1), ("D5", 0.5), ("C5", 0.5), ("B4", 1)],
        [("C5", 1), ("A4", 1), ("F4", 1), ("A4", 1)],
        [("G4", 0.5), ("C5", 0.5), ("E5", 1), ("G5", 1), ("E5", 1)],
        [("D5", 1.5), ("B4", 0.5), ("G4", 2)],
    ]
    phrase_b = [
        [("E5", 1), ("A5", 1), ("G5", 0.5), ("E5", 0.5), ("C5", 1)],
        [("F5", 1.5), ("E5", 0.5), ("C5", 2)],
        [("E5", 1), ("G5", 1), ("C6", 1), ("B5", 1)],
        [("B5", 1), ("G5", 1), ("D5", 2)],
    ]
    phrase_b2 = phrase_b[:3] + [[("B5", 1), ("A5", 0.5), ("G5", 0.5), ("E5", 2)]]
    sections = [None, phrase_a, phrase_b, phrase_a, phrase_b2]  # intro sem melodia
    tr = Track(bpm=92, bars=4 * len(sections))
    for si, phrase in enumerate(sections):
        for bar, chord in enumerate(prog):
            b0 = (si * 4 + bar) * 4
            notes = [midi(n) for n in CHORDS[chord]]
            root = notes[0] - 12
            # baixo em colcheias: raiz, raiz, quinta, raiz...
            for i, off in enumerate([0, 0, 7, 0, 12, 0, 7, 0]):
                tr.note(b0 + i * 0.5, 0.5, root + off, "tri", vol=0.28, s=0.7, r=0.03, legato=0.8)
            # arpejo em semicolcheias
            for i in range(16):
                p = [0, 1, 2, 1][i % 4]
                tr.note(b0 + i * 0.25, 0.25, notes[p] + 12, "pulse", vol=0.035, duty=0.125,
                        s=0.25, d=0.06, r=0.02)
            # bateria leve
            if si > 0:
                tr.kick(b0, 0.35)
                tr.kick(b0 + 2.5, 0.25)
                tr.snare(b0 + 1, 0.06)
                tr.snare(b0 + 3, 0.06)
            for i in range(8):
                tr.hat(b0 + i * 0.5 + 0.5 * (i % 2 == 0) * 0, 0.03 if i % 2 else 0.018)
            if phrase is not None:
                tr.melody(b0, phrase[bar], vol=0.12, duty=0.25, vibrato=0.005, s=0.5, r=0.08)
    return tr.render()


# ---------------------------------------------------------------- saída

def export(name, y):
    os.makedirs(OUT, exist_ok=True)
    data = (np.clip(y, -1, 1) * 32767).astype("<i2")
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis",
                    "-q:a", "4", dst], check=True)
    os.unlink(path)
    print(f"{dst}: {len(y) / SR:.1f}s, {os.path.getsize(dst) // 1024} KB")


if __name__ == "__main__":
    export("menu", menu_theme())
    export("game", game_theme())
