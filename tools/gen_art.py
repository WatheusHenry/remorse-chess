#!/usr/bin/env python3
"""Gera os sprites pixel art (32x32) do Remorse Chess.

Uso: python3 tools/gen_art.py   (precisa de Pillow)

Cada peça é uma silhueta feita de formas simples (sem antialias). O script
adiciona contorno de 1px, luz à esquerda e sombra à direita automaticamente.
Para ajustar à mão, edite os PNGs em assets/sprites no Aseprite (e não rode
o script de novo, senão ele sobrescreve).
"""
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
S = 32  # tamanho da peça / casa

PALETTES = {
    #  0 contorno, 1 preench., 2 luz, 3 brilho, 4 sombra, 5 sombra forte, 6 borda de luz (direita),
    #  7 sulco, 8 joia, 9 brilho da joia
    "white": ["#2a1420", "#ecd9b6", "#f8ebd2", "#ffffff", "#cfae8c", "#a8836a", "#a8836a",
              "#a8836a", "#d0485f", "#ff9aab"],
    "black": ["#12060d", "#4e1a31", "#6d2743", "#b04a72", "#391228", "#250a18", "#d0628a",
              "#1c0812", "#ffd75e", "#fff4c0"],
}

BOARD_LIGHT = "#efd9b0"
BOARD_LIGHT_D = "#e2c69a"
BOARD_DARK = "#a9606c"
BOARD_DARK_D = "#97525f"
FRAME = "#1a0d14"
SPLAT = ["#5c1546", "#7d1f5e", "#a42a7a", "#c23a8f"]
BG = "#120a10"


def rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# ------------------------------------------------------------------ silhuetas

def base(d, det, hi):
    """Pedestal comum: degrau de cima, sulco e base larga."""
    d.rectangle([9, 21, 22, 23], fill=1)
    d.rectangle([6, 24, 25, 27], fill=1)
    det.line([(7, 24), (24, 24)], fill=1)
    hi.line([(8, 25), (23, 25)], fill=1)


def pawn(d, det, hi, acc):
    d.ellipse([10, 3, 21, 14], fill=1)
    d.ellipse([9, 14, 22, 17], fill=1)
    d.polygon([(13, 17), (18, 17), (21, 21), (10, 21)], fill=1)
    base(d, det, hi)
    det.line([(10, 17), (21, 17)], fill=1)


def knight(d, det, hi, acc):
    d.polygon([(15, 3), (17, 6), (19, 2), (21, 6), (24, 9), (26, 14), (26, 19), (24, 21),
               (10, 21), (11, 18), (15, 14), (14, 12), (10, 14), (6, 14), (4, 12), (5, 9),
               (10, 6), (13, 5)], fill=1)
    base(d, det, hi)
    det.rectangle([12, 8, 13, 9], fill=1)            # olho
    det.point([(6, 11)], fill=1)                       # narina
    det.line([(7, 13), (10, 13)], fill=1)              # boca
    det.line([(22, 7), (25, 12), (25, 17)], fill=1)    # crina
    det.line([(23, 13), (24, 18)], fill=1)
    det.line([(10, 21), (23, 21)], fill=1)
    acc.point([(12, 8)], fill=1)                       # brilho do olho (joia)


def bishop(d, det, hi, acc):
    d.ellipse([14, 0, 17, 3], fill=1)
    d.polygon([(15, 3), (16, 3), (21, 9), (21, 14), (10, 14), (10, 9)], fill=1)
    d.ellipse([10, 7, 21, 17], fill=1)
    d.ellipse([9, 16, 22, 19], fill=1)
    d.polygon([(13, 19), (18, 19), (21, 21), (10, 21)], fill=1)
    base(d, det, hi)
    det.line([(19, 7), (14, 12)], fill=1)  # fenda da mitra
    det.line([(19, 8), (15, 12)], fill=1)
    det.line([(10, 19), (21, 19)], fill=1)
    acc.rectangle([15, 1, 16, 2], fill=1)


def rook(d, det, hi, acc):
    d.rectangle([8, 2, 23, 9], fill=1)
    d.rectangle([12, 2, 13, 4], fill=0)  # ameias
    d.rectangle([18, 2, 19, 4], fill=0)
    d.polygon([(10, 10), (21, 10), (20, 20), (11, 20)], fill=1)
    d.rectangle([9, 20, 22, 20], fill=1)
    base(d, det, hi)
    det.line([(9, 9), (22, 9)], fill=1)
    det.line([(11, 14), (20, 14)], fill=1)  # fiadas de tijolo
    det.line([(15, 10), (15, 13)], fill=1)
    det.line([(13, 15), (13, 19)], fill=1)
    det.line([(18, 15), (18, 19)], fill=1)
    det.line([(10, 20), (21, 20)], fill=1)
    acc.rectangle([15, 5, 16, 6], fill=1)   # janelinha acesa


def queen(d, det, hi, acc):
    for x in (7, 24):
        d.ellipse([x - 1, 1, x + 1, 3], fill=1)
    d.ellipse([14, 0, 17, 3], fill=1)
    d.polygon([(7, 4), (11, 9), (15, 3), (16, 3), (20, 9), (24, 4), (22, 13), (9, 13)], fill=1)
    d.polygon([(10, 14), (21, 14), (18, 18), (13, 18)], fill=1)
    d.ellipse([9, 17, 22, 20], fill=1)
    d.polygon([(12, 20), (19, 20), (21, 21), (10, 21)], fill=1)
    base(d, det, hi)
    det.line([(9, 13), (22, 13)], fill=1)
    det.line([(10, 20), (21, 20)], fill=1)
    acc.rectangle([15, 1, 16, 2], fill=1)
    acc.point([(7, 2), (24, 2)], fill=1)
    acc.rectangle([15, 10, 16, 11], fill=1)


def king(d, det, hi, acc):
    d.rectangle([14, 0, 17, 8], fill=1)
    d.rectangle([11, 2, 20, 4], fill=1)
    d.ellipse([9, 8, 22, 14], fill=1)
    d.polygon([(9, 11), (22, 11), (21, 16), (10, 16)], fill=1)
    d.ellipse([9, 15, 22, 18], fill=1)
    d.polygon([(12, 18), (19, 18), (21, 21), (10, 21)], fill=1)
    base(d, det, hi)
    det.line([(9, 11), (22, 11)], fill=1)
    det.line([(10, 18), (21, 18)], fill=1)
    det.line([(14, 7), (17, 7)], fill=1)
    acc.rectangle([15, 3, 16, 3], fill=1)


ORDER = [pawn, knight, bishop, rook, queen, king]  # = tipos 1..6 no jogo


def render_piece(fn, pal):
    """Silhueta -> sprite: contorno 4-vizinhos, luz de cima/esquerda com faixa de brilho,
    sombra pontilhada à direita, borda de luz, sulcos com chanfro e joias."""
    layers = [Image.new("1", (S, S), 0) for _ in range(4)]
    fn(*[ImageDraw.Draw(l) for l in layers])
    m, dt, hi, ac = [l.load() for l in layers]
    inside = lambda x, y: 0 <= x < S and 0 <= y < S and m[x, y]
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    o = out.load()
    c = [rgba(h) for h in pal]
    for y in range(S):
        for x in range(S):
            if not inside(x, y):
                if any(inside(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                    o[x, y] = c[0]
                continue
            if ac[x, y]:
                o[x, y] = c[9] if not (inside(x - 1, y - 1) and ac[x - 1, y - 1]) and not ac[x - 1, y] else c[8]
                continue
            if dt[x, y]:
                o[x, y] = c[7]
                continue
            dl = 0
            while inside(x - dl - 1, y):
                dl += 1
            dr = 0
            while inside(x + dr + 1, y):
                dr += 1
            run = dl + dr + 1
            u = dl / max(1, run - 1)
            top = not inside(x, y - 1)
            bottom = not inside(x, y + 1)
            if dr == 0 and run >= 4:
                col = c[6]
            elif dr <= 1 and run >= 4:
                col = c[5]
            elif top and u < 0.55:
                col = c[3] if u < 0.4 else c[2]
            elif dl == 0:
                col = c[2]
            elif dl == 1 and run >= 7:
                col = c[3]
            elif u < 0.4:
                col = c[2]
            elif u > 0.74:
                col = c[4]
            else:
                col = c[1]
            if bottom and col not in (c[5], c[6]):
                col = c[4]
            if hi[x, y] or (y > 0 and dt[x, y - 1] and col in (c[1], c[2])):
                col = c[3] if u < 0.5 else c[2]  # chanfro logo abaixo do sulco
            o[x, y] = col
    return out


def pieces():
    img = Image.new("RGBA", (S * 6, S * 2), (0, 0, 0, 0))
    for row, pal in enumerate(["white", "black"]):
        for col, fn in enumerate(ORDER):
            img.alpha_composite(render_piece(fn, PALETTES[pal]), (col * S, row * S))
    img.save(os.path.join(ROOT, "pieces.png"))


# ------------------------------------------------------------------ cenário

def splatter(draw, w, h, rng, count, big=1):
    for _ in range(count):
        cx, cy = rng.randrange(w), rng.randrange(h)
        color = rgba(rng.choice(SPLAT))
        r = rng.choice([1, 2, 2, 3, 4, 6, 9]) * big
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)
        for _ in range(rng.randrange(3, 10)):  # gotinhas
            dx = rng.randint(-r * 3 - 4, r * 3 + 4)
            dy = rng.randint(-r * 3 - 4, r * 3 + 4)
            s = rng.choice([0, 1, 1, 2])
            draw.rectangle([cx + dx, cy + dy, cx + dx + s, cy + dy + s], fill=color)
        if rng.random() < 0.35:  # escorrido
            ln = rng.randrange(5, 22)
            wdt = rng.choice([1, 2])
            draw.rectangle([cx, cy, cx + wdt - 1, cy + ln], fill=color)
            draw.rectangle([cx - 1, cy + ln, cx + wdt, cy + ln + 1], fill=color)


def rounded(d, box, fill, k=3):
    """Retângulo com cantos em degrau (pixel art)."""
    x0, y0, x1, y1 = box
    for i in range(k):
        inset = k - i
        d.rectangle([x0 + inset, y0 + i, x1 - inset, y1 - i], fill=fill)
    d.rectangle([x0, y0 + k, x1, y1 - k], fill=fill)


def board():
    """Tabuleiro como objeto físico: moldura 16px com bisel + face frontal de 10px.
    Imagem 288x298: casas 8x8 de 32px começam em (16,16)."""
    W, H, FACE = 288, 288, 10
    img = Image.new("RGBA", (W, H + FACE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = rgba("#1a0d14")
    # face frontal (espessura)
    rounded(d, [0, 8, W - 1, H + FACE - 1], ink, 4)
    rounded(d, [2, 10, W - 3, H + FACE - 3], rgba("#4a1b2b"), 3)
    d.rectangle([4, H - 2, W - 5, H], fill=rgba("#5e2537"))  # luz na quina
    # tampo
    rounded(d, [0, 0, W - 1, H - 1], ink, 4)
    rounded(d, [2, 2, W - 3, H - 3], rgba("#8a3a4c"), 3)          # moldura
    d.rectangle([5, 3, W - 6, 4], fill=rgba("#b45a6b"))           # bisel claro (topo)
    d.rectangle([3, 5, 4, H - 6], fill=rgba("#a24f60"))           # bisel claro (esq.)
    d.rectangle([5, H - 5, W - 6, H - 4], fill=rgba("#6a2a3b"))   # bisel escuro (base)
    d.rectangle([W - 5, 5, W - 4, H - 6], fill=rgba("#76334a"))
    # rebites nos cantos
    for cx, cy in [(8, 8), (W - 9, 8), (8, H - 9), (W - 9, H - 9)]:
        d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=rgba("#f0dcb8"))
        d.point([(cx + 1, cy + 1)], fill=rgba("#c9a184"))
    # fundo das casas
    d.rectangle([14, 14, W - 15, H - 15], fill=ink)
    rng = random.Random(3)
    for r in range(8):
        for c in range(8):
            light = (r + c) % 2 == 0
            col, dith = (BOARD_LIGHT, BOARD_LIGHT_D) if light else (BOARD_DARK, BOARD_DARK_D)
            x0, y0 = 16 + c * S, 16 + r * S
            d.rectangle([x0, y0, x0 + S - 1, y0 + S - 1], fill=rgba(col))
            for _ in range(10):  # textura
                img.putpixel((x0 + rng.randrange(S), y0 + rng.randrange(S)), rgba(dith))
    img.save(os.path.join(ROOT, "board.png"))


def icons():
    """Folha 64x16: ficha de culpa (0,0 28x9), lágrima (30,0 7x10), X (40,0 11x11)."""
    img = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([0, 0, 27, 8], fill=rgba("#3a0a16"))
    d.ellipse([1, 0, 26, 7], fill=rgba("#e0405a"))
    d.ellipse([2, 1, 25, 6], fill=rgba("#8a1228"))
    d.line([(7, 2), (15, 2)], fill=rgba("#b8243f"))
    tear = ["...o...", "..oho..", ".ohhho.", ".ohhho.", "ohhhhho",
            "ohwhhho", "ohwhhho", "ohhhhho", ".ohhho.", "..ooo.."]
    cols = {"o": "#3a0a16", "h": "#ff6b81", "w": "#ffd1d8"}
    for y, line in enumerate(tear):
        for x, ch in enumerate(line):
            if ch != ".":
                img.putpixel((30 + x, y), rgba(cols[ch]))
    for i in range(11):
        for (x, y) in [(i, i), (10 - i, i)]:
            for (ox, oy) in [(0, 0), (1, 0)]:
                if x + ox < 11:
                    img.putpixel((40 + x + ox, y + oy), rgba("#ff3355"))
    # sombra de peça (0,16) 24x7
    sh = ImageDraw.Draw(img)
    sh.ellipse([0, 16, 23, 22], fill=(26, 13, 20, 110))
    sh.ellipse([3, 17, 20, 21], fill=(26, 13, 20, 150))
    # brilho em cruz (30,16) 7x7
    for (x, y, c) in [(3, 0, "#fff6d0"), (3, 1, "#ffd75e"), (3, 2, "#ffd75e"), (0, 3, "#ffd75e"), (1, 3, "#ffd75e"),
                      (2, 3, "#fff6d0"), (3, 3, "#ffffff"), (4, 3, "#fff6d0"), (5, 3, "#ffd75e"), (6, 3, "#ffd75e"),
                      (3, 4, "#ffd75e"), (3, 5, "#ffd75e"), (3, 6, "#fff6d0")]:
        img.putpixel((30 + x, 16 + y), rgba(c))
    img.save(os.path.join(ROOT, "icons.png"))


if __name__ == "__main__":
    os.makedirs(ROOT, exist_ok=True)
    pieces()
    board()
    icons()
    print("sprites gerados em", os.path.normpath(ROOT))
