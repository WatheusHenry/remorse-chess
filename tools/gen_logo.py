#!/usr/bin/env python3
"""Gera o logo da tela de início: assets/sprites/logo.png

Uso: python3 tools/gen_logo.py                 (precisa de Pillow)
     python3 tools/gen_logo.py "SEU NOME" saida.png [escala]
                                    qualquer texto (A-Z, 0-9, espaço, - e .) no mesmo estilo;
                                    "PARTE1|PARTE2" pinta a segunda parte em creme (bom para
                                    nomes colados, como WATHEUS|HENRY)

As letras são desenhadas numa grade (1 célula = SCALE pixels de tela), com degradê
em faixas, luz na borda de cima, volume para baixo (extrusão) e contorno grosso,
no mesmo estilo das peças.
"""
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
SCALE = 5
DEPTH = 5        # volume embaixo das letras, em pixels de tela
OUTLINE = 3
GAP = 2          # células entre as letras

LETTERS = {
    "R": ["#####.",
          "##..##",
          "##..##",
          "#####.",
          "##.##.",
          "##..##",
          "##..##"],
    "E": ["#####",
          "##...",
          "##...",
          "####.",
          "##...",
          "##...",
          "#####"],
    "M": ["##...##",
          "###.###",
          "#######",
          "##.#.##",
          "##...##",
          "##...##",
          "##...##"],
    "O": [".####.",
          "##..##",
          "##..##",
          "##..##",
          "##..##",
          "##..##",
          ".####."],
    "S": [".#####",
          "##....",
          "##....",
          ".####.",
          "....##",
          "....##",
          "#####."],
}

# o resto do alfabeto, no mesmo traço duplo (para nomes: tools/gen_itch_art usa no perfil)
_MORE = {
    "A": [".####.", "##..##", "##..##", "######", "##..##", "##..##", "##..##"],
    "B": ["#####.", "##..##", "##..##", "#####.", "##..##", "##..##", "#####."],
    "C": [".#####", "##....", "##....", "##....", "##....", "##....", ".#####"],
    "D": ["#####.", "##..##", "##..##", "##..##", "##..##", "##..##", "#####."],
    "F": ["#####", "##...", "##...", "####.", "##...", "##...", "##..."],
    "G": [".#####", "##....", "##....", "##.###", "##..##", "##..##", ".####."],
    "H": ["##..##", "##..##", "##..##", "######", "##..##", "##..##", "##..##"],
    "I": ["##"] * 7,
    "J": ["....##", "....##", "....##", "....##", "##..##", "##..##", ".####."],
    "K": ["##..##", "##.##.", "####..", "###...", "####..", "##.##.", "##..##"],
    "L": ["##...", "##...", "##...", "##...", "##...", "##...", "#####"],
    "N": ["##...##", "###..##", "####.##", "##.####", "##..###", "##...##", "##...##"],
    "P": ["#####.", "##..##", "##..##", "#####.", "##....", "##....", "##...."],
    "Q": [".####.", "##..##", "##..##", "##..##", "##.###", "##..##", ".##.##"],
    "T": ["######"] + ["..##.."] * 6,
    "U": ["##..##"] * 6 + [".####."],
    "V": ["##..##", "##..##", "##..##", "##..##", "##..##", ".####.", "..##.."],
    "W": ["##...##", "##...##", "##...##", "##.#.##", "#######", "###.###", "##...##"],
    "X": ["##..##", "##..##", ".####.", "..##..", ".####.", "##..##", "##..##"],
    "Y": ["##..##", "##..##", "##..##", ".####.", "..##..", "..##..", "..##.."],
    "Z": ["######", "....##", "...##.", "..##..", ".##...", "##....", "######"],
    "0": [".####.", "##..##", "##.###", "######", "###.##", "##..##", ".####."],
    "1": [".##", "###", ".##", ".##", ".##", ".##", ".##"],
    "2": [".####.", "##..##", "....##", "...##.", "..##..", ".##...", "######"],
    "3": ["#####.", "....##", "....##", ".####.", "....##", "....##", "#####."],
    "4": ["##..##", "##..##", "##..##", "######", "....##", "....##", "....##"],
    "5": ["######", "##....", "#####.", "....##", "....##", "##..##", ".####."],
    "6": [".####.", "##....", "##....", "#####.", "##..##", "##..##", ".####."],
    "7": ["######", "....##", "...##.", "..##..", "..##..", "..##..", "..##.."],
    "8": [".####.", "##..##", "##..##", ".####.", "##..##", "##..##", ".####."],
    "9": [".####.", "##..##", "##..##", ".#####", "....##", "....##", ".####."],
    " ": ["..."] * 7,
    "-": ["....", "....", "....", "####", "....", "....", "...."],
    ".": ["..", "..", "..", "..", "..", "##", "##"],
}
for _k, _v in _MORE.items():
    LETTERS.setdefault(_k, _v)

# uma cor por linha da grade: claro em cima, vinho embaixo
BANDS = ["#ffd6cf", "#ff9aa6", "#f0647a", "#e0405a", "#cf3651", "#b42e48", "#9a2640"]
BANDS_CREAM = ["#fffaf0", "#fff4dc", "#f3e2c3", "#ead3ad", "#d9bf9a", "#c4a57e", "#a88a66"]
INK = (26, 13, 20, 255)
DEPTH_C = [(122, 36, 58, 255), (94, 37, 55, 255), (66, 24, 40, 255)]
LIGHT = (255, 240, 234, 255)


def rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def _clean(text):
    import unicodedata
    out = ""
    for ch in unicodedata.normalize("NFKD", text.upper()):
        if ch in LETTERS:
            out += ch
        elif not unicodedata.combining(ch):
            print("ignorando caractere sem desenho:", repr(ch))
    return out


def main(word="REMORSE", out=None, scale=None):
    global SCALE
    if scale:
        SCALE = scale
    rows = len(BANDS)
    cells = []          # (x, y) das células cheias
    cream_cols = set()  # colunas da grade pintadas de creme (partes pares depois de "|")
    x = 0
    for part, seg in enumerate(word.split("|")):
        for ch in _clean(seg):
            g = LETTERS[ch]
            for gy, line in enumerate(g):
                for gx, c in enumerate(line):
                    if c == "#":
                        cells.append((x + gx, gy))
            if part % 2 == 1:
                cream_cols.update(range(x, x + len(g[0])))
            x += len(g[0]) + GAP
    gw = x - GAP
    pad = OUTLINE + 1
    w = gw * SCALE + pad * 2
    h = rows * SCALE + DEPTH + pad * 2
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    letter = set()
    for cx, cy in cells:
        for yy in range(SCALE):
            for xx in range(SCALE):
                letter.add((pad + cx * SCALE + xx, pad + cy * SCALE + yy))
    # volume: a letra repetida para baixo, escurecendo
    body = set(letter)
    for d in range(1, DEPTH + 1):
        col = DEPTH_C[min(len(DEPTH_C) - 1, (d - 1) * len(DEPTH_C) // DEPTH)]
        for (lx, ly) in letter:
            p = (lx, ly + d)
            if p not in letter and p not in body:
                px[p] = col
                body.add(p)
            elif p not in letter:
                px[p] = col
    # face das letras em faixas + luz na borda de cima e à esquerda
    for (lx, ly) in letter:
        band = min(rows - 1, (ly - pad) // SCALE)
        c = rgb((BANDS_CREAM if (lx - pad) // SCALE in cream_cols else BANDS)[band])
        if (lx, ly - 1) not in letter:
            c = LIGHT
        elif (lx - 1, ly) not in letter and band < 4:
            c = tuple(min(255, int(v * 1.08)) for v in c[:3]) + (255,)
        elif (lx + 1, ly) not in letter:
            c = tuple(int(v * 0.82) for v in c[:3]) + (255,)
        px[lx, ly] = c
    # contorno grosso arredondado em volta de tudo
    filled = set(body)
    ring = set()
    for k in range(OUTLINE):
        nxt = set()
        src = filled | ring
        for (bx, by) in src:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if k % 2 else \
                    ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                q = (bx + dx, by + dy)
                if 0 <= q[0] < w and 0 <= q[1] < h and q not in src:
                    nxt.add(q)
        ring |= nxt
    for q in ring:
        px[q] = INK
    im.save(out or os.path.join(ROOT, "logo.png"))
    return im


if __name__ == "__main__":
    import sys
    if len(sys.argv) >= 3:
        img = main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else None)
        print(sys.argv[2], "gerado:", img.size)
        sys.exit(0)
    os.makedirs(ROOT, exist_ok=True)
    logo = main()
    if os.environ.get("PREVIEW"):
        bg = Image.new("RGBA", logo.size, (58, 26, 42, 255))
        bg.alpha_composite(logo)
        bg.resize((logo.width * 3, logo.height * 3), Image.NEAREST).save(
            "/tmp/claude-0/s/442567454382/scratchpad/logo_preview.png")
    print("logo.png gerado:", logo.size)
