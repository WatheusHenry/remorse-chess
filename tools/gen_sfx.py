#!/usr/bin/env python3
"""Gera os efeitos sonoros chiptune do Remorse Chess em assets/sfx/*.wav.

Uso: python3 tools/gen_sfx.py   (precisa de numpy)
Tudo é sintetizado aqui (ondas quadrada/triângulo/ruído), sem samples externos.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(42)


def t(dur):
    return np.arange(int(SR * dur)) / SR


def note(n):
    """Número MIDI -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def osc(freq, dur, shape="square", duty=0.5):
    """freq pode ser número ou array (glide)."""
    tt = t(dur)
    f = np.broadcast_to(np.asarray(freq, dtype=float), tt.shape)
    phase = np.cumsum(f) / SR % 1.0
    if shape == "square":
        return np.where(phase < duty, 1.0, -1.0)
    if shape == "triangle":
        return 4 * np.abs(phase - 0.5) - 1
    if shape == "sine":
        return np.sin(2 * np.pi * phase)
    raise ValueError(shape)


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def env(n, attack=0.002, decay=None, sustain=1.0, curve=3.0):
    """Envelope: ataque linear, depois queda exponencial até o fim."""
    a = max(1, int(SR * attack))
    e = np.ones(n)
    e[:a] = np.linspace(0, 1, a)
    rest = n - a
    if rest > 0:
        x = np.linspace(0, 1, rest)
        e[a:] = sustain * (1 - x) ** curve if decay is None else np.exp(-x * decay)
    return e


def lowpass(x, k=0.2):
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def seq(parts, gap=0.0):
    out = []
    for p in parts:
        out.append(p)
        if gap:
            out.append(np.zeros(int(SR * gap)))
    return np.concatenate(out)


def mix(*xs):
    n = max(len(x) for x in xs)
    out = np.zeros(n)
    for x in xs:
        out[: len(x)] += x
    return out


def save(name, x, vol=0.5):
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * vol
    fade = min(len(x), int(SR * 0.004))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ------------------------------------------------------------------ sons

def wood_tok(base=180, dur=0.09, crunch=0.35):
    """Batida de peça de madeira: queda de tom + clique de ruído."""
    tt = t(dur)
    body = osc(base * (1 + 1.5 * np.exp(-tt * 60)), dur, "triangle") * env(len(tt), 0.001, curve=4)
    click = lowpass(noise(0.025), 0.5) * env(int(SR * 0.025), 0.0005, curve=6)
    return mix(body, click * crunch)


def sfx_move():
    save("move", wood_tok(), 0.55)


def sfx_select():
    x = osc(note(84), 0.035, "square", 0.25) * env(int(SR * 0.035), 0.001, curve=2)
    save("select", x, 0.22)


def sfx_capture():
    a = wood_tok(140, 0.12, 0.8)
    crunch = lowpass(noise(0.14), 0.25) * env(int(SR * 0.14), 0.001, curve=3)
    hit = osc(np.linspace(note(52), note(40), int(SR * 0.12)), 0.12, "square", 0.3) * env(int(SR * 0.12), 0.001, curve=3)
    save("capture", mix(a, crunch * 0.6, hit * 0.35), 0.65)


def sfx_castle():
    save("castle", seq([wood_tok(190), wood_tok(160)], 0.05), 0.55)


def sfx_guilt():
    """Duas notas tristes descendo com vibrato."""
    def sad(n, dur):
        tt = t(dur)
        f = note(n) * (1 + 0.012 * np.sin(2 * np.pi * 6 * tt))
        return osc(f, dur, "square", 0.25) * env(len(tt), 0.01, curve=1.5)
    x = seq([sad(64, 0.16), sad(60, 0.38)], 0.01)
    save("guilt", lowpass(x, 0.35), 0.35)


def sfx_absolve_start():
    notes = [72, 76, 79]
    x = seq([osc(note(n), 0.07, "triangle") * env(int(SR * 0.07), 0.003, curve=2) for n in notes])
    save("absolve_start", x, 0.3)


def sfx_absolved():
    """Sininho brilhante subindo."""
    parts = []
    for i, n in enumerate([72, 76, 79, 84, 88]):
        dur = 0.08 if i < 4 else 0.5
        tone = mix(osc(note(n), dur, "triangle"), osc(note(n + 12), dur, "sine") * 0.4)
        parts.append(tone * env(len(tone), 0.002, curve=2 if i < 4 else 3))
    x = seq(parts)
    shimmer = osc(note(96), len(x) / SR, "sine") * np.linspace(0, 0.15, len(x))
    save("absolved", mix(x, shimmer), 0.4)


def sfx_interrupted():
    x = osc(np.linspace(note(67), note(55), int(SR * 0.2)), 0.2, "square", 0.5) * env(int(SR * 0.2), 0.002, curve=1.5)
    save("interrupted", lowpass(x, 0.3), 0.28)


def sfx_check():
    b = osc(note(81), 0.07, "square", 0.5) * env(int(SR * 0.07), 0.001, sustain=1, curve=0.6)
    save("check", seq([b, b], 0.05), 0.3)


def sfx_mate():
    """Fanfarra curta."""
    def n(m, d):
        x = mix(osc(note(m), d, "square", 0.25), osc(note(m - 12), d, "triangle") * 0.6)
        return x * env(len(x), 0.004, curve=1.2)
    x = seq([n(67, 0.11), n(67, 0.11), n(67, 0.11), n(72, 0.6)], 0.02)
    save("mate", x, 0.38)


def sfx_draw():
    x = seq([osc(note(m), 0.18, "triangle") * env(int(SR * 0.18), 0.004, curve=1.5) for m in (67, 64, 60)], 0.02)
    save("draw", x, 0.35)


def sfx_promote():
    d = 0.35
    f = np.geomspace(note(60), note(84), int(SR * d))
    x = osc(f, d, "square", 0.25) * env(len(f), 0.005, curve=1.2)
    save("promote", mix(x, osc(f * 1.5, d, "triangle") * 0.3), 0.32)


def sfx_blocked():
    x = osc(note(40), 0.14, "square", 0.5) * env(int(SR * 0.14), 0.001, curve=1.0)
    save("blocked", lowpass(x, 0.25), 0.3)


def sfx_undo():
    d = 0.14
    f = np.geomspace(note(79), note(60), int(SR * d))
    save("undo", osc(f, d, "triangle") * env(len(f), 0.002, curve=1.5), 0.3)


def sfx_ui():
    x = osc(note(76), 0.03, "square", 0.25) * env(int(SR * 0.03), 0.001, curve=2)
    save("ui", x, 0.18)


def sfx_hover():
    x = osc(note(88), 0.02, "square", 0.125) * env(int(SR * 0.02), 0.001, curve=3)
    save("hover", x, 0.12)


def sfx_pop():
    d = 0.09
    f = np.geomspace(note(60), note(84), int(SR * d))
    x = osc(f, d, "square", 0.25) * env(len(f), 0.002, curve=2.5)
    save("pop", x, 0.25)


def sfx_whoosh():
    d = 0.4
    n = noise(d)
    out = np.zeros_like(n)
    acc = 0.0
    k = np.concatenate([np.linspace(0.02, 0.35, len(n) // 2), np.linspace(0.35, 0.02, len(n) - len(n) // 2)])
    for i, v in enumerate(n):
        acc += k[i] * (v - acc)
        out[i] = acc
    e = np.sin(np.linspace(0, np.pi, len(n))) ** 1.5
    save("whoosh", out * e, 0.3)


def sfx_land():
    """Peça tocando o tabuleiro depois do pulo (mais grave que o move)."""
    save("land", wood_tok(120, 0.08, 0.5), 0.35)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for fn in [v for k, v in dict(globals()).items() if k.startswith("sfx_")]:
        fn()
    print("sons gerados em", os.path.normpath(OUT))
