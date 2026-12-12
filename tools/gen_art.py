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
    #          contorno     preench.    luz         sombra
    "white": ["#1a0d14", "#efdcbc", "#fff6e4", "#c9a27f"],
    "black": ["#1a0d14", "#622344", "#9a4467", "#3c1328"],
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

# Silhuetas simples e "gordinhas"; o contorno de 2px é adicionado por render_piece.
# Tudo fica entre x 5..26 e y 2..27 para o contorno caber no quadro de 32x32.

def base(d):
    d.rectangle([9, 21, 22, 23], fill=1)
    d.rectangle([7, 24, 24, 27], fill=1)


def pawn(d, det):
    d.ellipse([11, 4, 20, 13], fill=1)
    d.ellipse([9, 14, 22, 17], fill=1)
    d.rectangle([13, 12, 18, 14], fill=1)
    d.polygon([(13, 17), (18, 17), (21, 21), (10, 21)], fill=1)
    base(d)
    det.line([(10, 18), (21, 18)], fill=1)


def knight(d, det):
    pts = [(15, 3), (17, 6), (19, 2), (21, 6), (24, 9), (26, 14), (26, 19), (24, 21),
           (10, 21), (11, 18), (15, 14), (14, 12), (10, 14), (6, 14), (5, 12), (6, 9),
           (10, 6), (13, 5)]
    d.polygon([(x, y + 1) for x, y in pts], fill=1)
    base(d)
    det.rectangle([12, 9, 13, 10], fill=1)   # olho


def bishop(d, det):
    d.ellipse([14, 2, 17, 5], fill=1)
    d.polygon([(15, 5), (16, 5), (21, 10), (21, 13), (10, 13), (10, 10)], fill=1)
    d.ellipse([10, 8, 21, 16], fill=1)
    d.ellipse([9, 16, 22, 19], fill=1)
    d.polygon([(13, 19), (18, 19), (21, 21), (10, 21)], fill=1)
    base(d)
    det.line([(19, 9), (16, 12)], fill=1)    # fenda da mitra
    det.line([(10, 17), (21, 17)], fill=1)


def rook(d, det):
    d.rectangle([8, 3, 23, 10], fill=1)
    d.rectangle([12, 3, 13, 5], fill=0)      # ameias
    d.rectangle([18, 3, 19, 5], fill=0)
    d.polygon([(10, 11), (21, 11), (20, 20), (11, 20)], fill=1)
    base(d)
    det.line([(9, 10), (22, 10)], fill=1)


def queen(d, det):
    for x in (7, 24):
        d.ellipse([x - 2, 3, x + 1, 6], fill=1)
    d.ellipse([14, 2, 17, 5], fill=1)
    d.polygon([(6, 6), (12, 10), (15, 5), (16, 5), (19, 10), (25, 6), (22, 14), (9, 14)], fill=1)
    d.polygon([(10, 14), (21, 14), (18, 18), (13, 18)], fill=1)
    d.ellipse([9, 17, 22, 20], fill=1)
    base(d)
    det.line([(9, 14), (22, 14)], fill=1)
    det.line([(10, 18), (21, 18)], fill=1)


def king(d, det):
    d.rectangle([14, 2, 17, 10], fill=1)
    d.rectangle([10, 4, 21, 6], fill=1)
    d.polygon([(11, 10), (20, 10), (23, 13), (21, 17), (10, 17), (8, 13)], fill=1)
    d.ellipse([9, 16, 22, 19], fill=1)
    d.polygon([(12, 19), (19, 19), (21, 21), (10, 21)], fill=1)
    base(d)
    det.line([(10, 17), (21, 17)], fill=1)


ORDER = [pawn, knight, bishop, rook, queen, king]  # = tipos 1..6 no jogo


def render_piece(fn, pal):
    return render_sprite(fn, S, pal[0], {1: pal[1:]})


def render_sprite(fn, size, ink, materials):
    """O índice da máscara escolhe o material (0 = transparente).
    A silhueta inteira define o contorno de 2px e a direção da luz.
    """
    mask = Image.new("L", (size, size), 0)
    det = Image.new("1", (size, size), 0)
    fn(ImageDraw.Draw(mask), ImageDraw.Draw(det))
    m = mask.load()
    dt = det.load()
    inside = lambda x, y: 0 <= x < size and 0 <= y < size and m[x, y]
    outline = rgba(ink)
    colors = {k: tuple(rgba(h) for h in shades) for k, shades in materials.items()}
    # anel 1: 8 vizinhos; anel 2: 4 vizinhos do anel 1 (fica arredondado)
    ring1 = {(x, y) for y in range(size) for x in range(size) if not inside(x, y)
             and any(inside(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))}
    ring2 = {(x + dx, y + dy) for x, y in ring1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
             if 0 <= x + dx < size and 0 <= y + dy < size and not inside(x + dx, y + dy)} - ring1
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    o = out.load()
    for x, y in ring1 | ring2:
        o[x, y] = outline
    for y in range(size):
        for x in range(size):
            if not inside(x, y):
                continue
            if dt[x, y]:
                o[x, y] = outline
                continue
            base, light, shade = colors[m[x, y]]
            dl = 0
            while inside(x - dl - 1, y):
                dl += 1
            dr = 0
            while inside(x + dr + 1, y):
                dr += 1
            run = dl + dr + 1
            if run >= 5 and dr <= max(1, run // 4):
                col = shade
            elif dl <= max(0, run // 6) or (not inside(x, y - 1) and dl < run // 2):
                col = light
            else:
                col = base
            if not inside(x, y + 1):
                col = shade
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


def finish(src):
    """Mesmo acabamento das peças para um desenho pequeno: luz em cima/à esquerda,
    sombra embaixo/à direita e contorno de 2px arredondado (desenho já com margem)."""
    w, h = src.size
    out = src.copy()
    o = out.load()
    s = src.load()
    filled = lambda x, y: 0 <= x < w and 0 <= y < h and s[x, y][3] > 0
    ink = rgba(PALETTES["white"][0])
    for y in range(h):
        for x in range(w):
            if not filled(x, y) or s[x, y] == ink:
                continue
            r, g, b, a = s[x, y]
            k = 1.0
            if not filled(x, y + 1):
                k = 0.72
            elif not filled(x + 1, y):
                k = 0.85
            elif not filled(x, y - 1) or not filled(x - 1, y):
                k = 1.2
            o[x, y] = (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), a)
    ring1 = {(x, y) for y in range(h) for x in range(w) if not filled(x, y)
             and any(filled(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))}
    ring2 = {(x + dx, y + dy) for x, y in ring1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
             if 0 <= x + dx < w and 0 <= y + dy < h and not filled(x + dx, y + dy)} - ring1
    for x, y in ring1 | ring2:
        o[x, y] = ink
    return out


def guilt_token():
    """Ficha de culpa (30x12): disco vermelho-escuro em perspectiva, como uma mancha
    de vinho que não sai."""
    img = Image.new("RGBA", (30, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([2, 3, 27, 10], fill=rgba("#3e0c1c"))      # espessura do disco
    d.ellipse([2, 2, 27, 8], fill=rgba("#7a2034"))       # face
    d.ellipse([6, 3, 23, 7], fill=rgba("#5c1528"))       # aro interno
    d.ellipse([9, 4, 20, 6], fill=rgba("#6c1b2f"))
    d.line([(7, 3), (11, 3)], fill=rgba("#9a4256"))      # brilho fraco
    return finish(img)


def guilt_cloud():
    """Nuvem carregada (26x16) que paira sobre a peça culpada: sem rosto, pesada e
    escura; a garoa é desenhada no jogo."""
    img = Image.new("RGBA", (26, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    body, top, under = rgba("#4b4252"), rgba("#6a5f70"), rgba("#30283a")
    d.ellipse([2, 7, 9, 13], fill=body)
    d.ellipse([5, 3, 13, 11], fill=body)
    d.ellipse([11, 2, 19, 10], fill=body)
    d.ellipse([16, 6, 23, 13], fill=body)
    d.rectangle([5, 10, 20, 13], fill=body)
    for x0, y0, x1 in ((8, 4, 10), (14, 3, 16), (4, 8, 5), (18, 7, 19)):
        d.line([(x0, y0), (x1, y0)], fill=top)
    d.line([(4, 13), (21, 13)], fill=under)
    d.line([(7, 12), (18, 12)], fill=under)
    return finish(img)


def guilt_drop():
    """Pingo de garoa (3x5)."""
    img = Image.new("RGBA", (6, 8), (0, 0, 0, 0))
    for y, c in enumerate(["#c9d4e6", "#a9b8d0", "#8fa0bd"]):
        img.putpixel((1, y + 1), rgba(c))
    return img


def icons():
    """Folha 64x48: ficha de culpa antiga (0,0 28x9), lágrima (30,0 7x10), X (40,0 11x11),
    sombra (0,16 24x7), brilho (30,16 7x7); culpa nova: ficha (0,32 30x12),
    nuvem (32,32 26x16), pingo (58,32 6x8)."""
    img = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
    img.paste(guilt_token(), (0, 32))
    img.paste(guilt_cloud(), (32, 32))
    img.paste(guilt_drop(), (58, 32))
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
