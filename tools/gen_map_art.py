#!/usr/bin/env python3
"""Gera a folha de arte do mapa da campanha: assets/sprites/map.png

Uso: python3 tools/gen_map_art.py   (precisa de Pillow)

Layout (em pixels; cada desenho ganha 2px de contorno em volta, como as peças):
  y 0   construções 52x52: luta, elite, capela, mercado, cemitério, taverna (x = 52*i)
  y 52  fortaleza do chefe 68x68 (x 0), acampamento 36x36 (x 68)
  y 52  ícones 16x16 a partir de x 104: ouro, caveira, espada, culpa
  y 72  cenário 20x20 a partir de x 104: árvore, pinheiro, arbusto, pedras, capim, flores, árvore seca, toco
  y 92  relíquias 20x20 a partir de x 104: rosário, água benta, moeda, estandarte, mortalha, ferradura
  y 120 personagens 32x32: Ermo, o Peão Bruxo (x 0)
  y 120 ícones do menu 16x16 a partir de x 32: campanha, partida, como jogar, configurações, sair
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")

C = {
    "ink": "#1a0d14", "plum": "#3a1a2a", "wine": "#5e2537", "rose_d": "#8a3a4c", "rose": "#b45a6b",
    "rose_l": "#d98b95", "cream": "#f3e2c3", "cream_l": "#fff4dc", "cream_d": "#d9bf9a", "red": "#e0405a",
    "red_d": "#a42a44", "gold": "#ffd75e", "gold_d": "#d99a2b", "stone": "#b9a6ae", "stone_l": "#d8ccd0",
    "stone_d": "#8e7a84", "stone_dd": "#6e5a66", "wood": "#8a5a3c", "wood_l": "#a8744c", "wood_d": "#6b4030",
    "blue": "#7fb6e0", "blue_d": "#4f7fae", "enemy": "#622344", "enemy_l": "#9a4467", "enemy_d": "#3c1328",
    "earth": "#4a2230", "earth_l": "#5e2a3a",
}


def rgba(h, a=255):
    if isinstance(h, tuple):
        return h
    h = C.get(h, h).lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Spr:
    """Desenho num quadro pequeno; depois `outline()` adiciona contorno de 1px."""

    def __init__(self, w, h):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.w, self.h = w, h

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle([x0, y0, x1, y1], fill=rgba(c))

    def poly(self, pts, c):
        self.d.polygon(pts, fill=rgba(c))

    def ell(self, x0, y0, x1, y1, c):
        self.d.ellipse([x0, y0, x1, y1], fill=rgba(c))

    def line(self, pts, c, w=1):
        self.d.line(pts, fill=rgba(c), width=w)

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img.putpixel((x, y), rgba(c))

    def outline(self):
        """Mesmo acabamento das peças: borda com luz em cima/à esquerda e sombra
        embaixo/à direita, e contorno grosso de 2px arredondado. Devolve o desenho
        com 2px de margem em cada lado (fica 4px maior)."""
        w, h = self.w + 4, self.h + 4
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out.paste(self.img, (2, 2))
        o = out.load()
        src = out.copy().load()
        filled = lambda x, y: 0 <= x < w and 0 <= y < h and src[x, y][3] > 0
        ink = rgba("ink")
        for y in range(h):
            for x in range(w):
                if not filled(x, y) or src[x, y] == ink:
                    continue
                r, g, b, a = src[x, y]
                k = 1.0
                if not filled(x, y + 1):
                    k = 0.72
                elif not filled(x + 1, y):
                    k = 0.84
                elif not filled(x, y - 1) or not filled(x - 1, y):
                    k = 1.18
                o[x, y] = (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), a)
        # anel 1: 8 vizinhos; anel 2: 4 vizinhos do anel 1 (fica arredondado)
        ring1 = {(x, y) for y in range(h) for x in range(w) if not filled(x, y)
                 and any(filled(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))}
        ring2 = {(x + dx, y + dy) for x, y in ring1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                 if 0 <= x + dx < w and 0 <= y + dy < h and not filled(x + dx, y + dy)} - ring1
        for x, y in ring1 | ring2:
            o[x, y] = ink
        return out

    def plain(self):
        """Sem contorno (capim, flores), só com a mesma margem."""
        out = Image.new("RGBA", (self.w + 4, self.h + 4), (0, 0, 0, 0))
        out.paste(self.img, (2, 2))
        return out


# ------------------------------------------------------------------ construções 48x48

def battle():
    s = Spr(48, 48)
    # tenda do inimigo
    s.poly([(9, 43), (24, 13), (39, 43)], "enemy")
    s.poly([(9, 43), (24, 13), (22, 43)], "enemy_l")
    s.poly([(30, 43), (24, 13), (39, 43)], "enemy_d")
    s.poly([(19, 43), (24, 29), (29, 43)], "ink")
    s.line([(24, 29), (24, 43)], "enemy_d")
    # mastro e bandeira
    s.line([(24, 4), (24, 13)], "wood_d")
    s.poly([(25, 4), (33, 6), (25, 9)], "red")
    s.line([(25, 8), (31, 6)], "red_d")
    # escudo encostado e lança fincada
    s.line([(43, 22), (43, 44)], "wood_d")
    s.poly([(42, 22), (43, 18), (44, 22)], "stone_l")
    s.ell(34, 33, 43, 43, "red_d")
    s.ell(34, 32, 42, 41, "red")
    s.ell(37, 35, 39, 37, "gold")
    # pedrinhas
    s.rect(5, 42, 7, 43, "stone_d")
    return s.outline()


def elite():
    s = Spr(48, 48)
    s.rect(14, 14, 33, 44, "stone")
    s.rect(14, 14, 17, 44, "stone_l")
    s.rect(30, 14, 33, 44, "stone_d")
    for y in range(18, 44, 5):           # tijolos
        s.line([(14, y), (33, y)], "stone_d")
        off = 0 if (y // 5) % 2 else 3
        for x in range(16 + off, 33, 6):
            s.line([(x, y), (x, y + 4)], "stone_d")
    s.rect(11, 9, 36, 14, "stone")       # ameias
    s.rect(11, 9, 13, 14, "stone_l")
    for x in (15, 22, 29):
        s.d.rectangle([x, 9, x + 2, 10], fill=(0, 0, 0, 0))
    s.rect(22, 21, 25, 28, "ink")        # seteira
    s.rect(23, 22, 24, 23, "gold_d")
    s.rect(20, 35, 27, 44, "wood_d")     # porta
    s.ell(20, 32, 27, 39, "wood_d")
    s.line([(23, 34), (23, 44)], "ink")
    # estandarte negro pendurado
    s.rect(30, 16, 35, 26, "enemy")
    s.poly([(30, 26), (35, 26), (32, 29)], "enemy")
    s.rect(32, 19, 33, 21, "red")
    s.line([(24, 1), (24, 9)], "wood_d")
    s.poly([(25, 1), (32, 3), (25, 6)], "red")
    return s.outline()


def chapel():
    s = Spr(48, 48)
    # nave
    s.rect(8, 26, 39, 44, "cream")
    s.rect(33, 26, 39, 44, "cream_d")
    s.poly([(5, 27), (13, 18), (35, 18), (43, 27)], "wine")
    s.poly([(5, 27), (13, 18), (20, 18), (14, 27)], "rose_d")
    # torre
    s.rect(18, 12, 29, 44, "cream")
    s.rect(26, 12, 29, 44, "cream_d")
    s.poly([(17, 13), (23, 3), (24, 3), (30, 13)], "wine")
    s.poly([(17, 13), (23, 3), (23, 13)], "rose_d")
    # cruz dourada
    s.line([(23, 0), (23, 3)], "gold")
    s.line([(21, 1), (25, 1)], "gold")
    # rosácea
    s.ell(20, 16, 27, 23, "blue")
    s.ell(22, 18, 25, 21, "gold")
    s.px(21, 17, "cream_l")
    # porta em arco
    s.rect(20, 35, 27, 44, "wood_d")
    s.ell(20, 31, 27, 38, "wood_d")
    s.line([(23, 33), (23, 44)], "wood")
    # vitrais laterais
    for x in (11, 34):
        s.rect(x, 31, x + 2, 37, "blue")
        s.px(x + 1, 30, "blue")
        s.px(x + 1, 33, "gold")
    return s.outline()


def shop():
    s = Spr(48, 48)
    # postes
    s.rect(8, 16, 10, 44, "wood_d")
    s.rect(37, 16, 39, 44, "wood_d")
    # toldo listrado com borda em ondas
    s.poly([(4, 18), (10, 9), (37, 9), (43, 18)], "cream")
    for i, x in enumerate(range(4, 44, 6)):
        if i % 2 == 0:
            s.poly([(x, 18), (x + 6, 18), (min(x + 8, 37) if x + 8 > 10 else 10, 9),
                    (max(x + 2, 10) if x + 2 < 37 else 37, 9)], "red")
    for x in range(4, 43, 6):
        s.ell(x, 16, x + 6, 21, "red" if (x // 6) % 2 == 0 else "cream")
    s.line([(10, 9), (37, 9)], "cream_l")
    # balcão
    s.rect(6, 31, 41, 44, "wood")
    s.rect(6, 31, 41, 32, "wood_l")
    for x in (14, 23, 32):
        s.line([(x, 33), (x, 44)], "wood_d")
    # mercadorias: moedas, pote, maçãs, peça
    s.ell(9, 26, 18, 31, "gold_d")
    s.ell(10, 25, 17, 29, "gold")
    s.px(12, 26, "cream_l")
    s.ell(20, 22, 28, 31, "cream_d")   # saco de farinha
    s.rect(22, 21, 26, 23, "cream_d")
    s.line([(22, 24), (26, 24)], "wood")
    for x in (30, 34, 32):
        y = 26 if x == 32 else 28
        s.ell(x, y, x + 3, y + 3, "red")
        s.px(x + 1, y, "cream_l")
    return s.outline()


def grave():
    s = Spr(48, 48)
    s.ell(3, 37, 44, 47, "earth")
    s.ell(8, 37, 30, 43, "earth_l")
    # lápide grande
    s.rect(17, 18, 30, 41, "stone")
    s.ell(17, 13, 30, 25, "stone")
    s.rect(17, 18, 19, 41, "stone_l")
    s.rect(28, 18, 30, 41, "stone_d")
    s.rect(23, 18, 24, 31, "stone_dd")
    s.rect(20, 22, 27, 23, "stone_dd")
    # cruz de madeira
    s.rect(7, 22, 9, 41, "wood")
    s.rect(4, 26, 12, 28, "wood")
    s.line([(7, 22), (7, 41)], "wood_l")
    # lápide pequena
    s.rect(34, 28, 41, 42, "stone_d")
    s.ell(34, 25, 41, 32, "stone_d")
    s.rect(34, 28, 35, 42, "stone")
    # vela acesa
    s.rect(24, 40, 26, 44, "cream")
    s.px(25, 38, "gold")
    s.px(25, 39, "red")
    # capim
    for x in (13, 32, 44):
        s.line([(x, 44), (x - 1, 41)], "rose_d")
        s.line([(x + 1, 44), (x + 2, 41)], "rose_d")
    return s.outline()


def tavern():
    s = Spr(48, 48)
    s.rect(7, 23, 38, 44, "cream_d")
    s.rect(33, 23, 38, 44, "#c2a682")
    for x in (7, 22, 38):                    # enxaimel
        s.line([(x, 23), (x, 44)], "wood_d")
    s.line([(7, 30), (38, 30)], "wood_d")
    s.line([(8, 31), (21, 43)], "wood_d")
    s.rect(31, 6, 35, 18, "stone_d")          # chaminé
    s.rect(31, 6, 32, 18, "stone")
    s.poly([(3, 24), (23, 9), (24, 9), (44, 24)], "rose_d")
    s.poly([(3, 24), (23, 9), (23, 24)], "rose")
    for y in (14, 19):                        # telhas
        s.line([(12 if y == 19 else 18, y), (36 if y == 19 else 29, y)], "wine")
    # janelas acesas
    for x in (10, 28):
        s.rect(x, 33, x + 6, 39, "gold")
        s.rect(x, 33, x + 6, 34, "cream_l")
        s.line([(x + 3, 33), (x + 3, 39)], "wood_d")
        s.line([(x, 36), (x + 6, 36)], "wood_d")
    s.rect(18, 34, 23, 44, "wood")            # porta
    s.line([(22, 39), (22, 39)], "gold")
    # placa com caneca
    s.line([(38, 25), (45, 25)], "wood_d")
    s.rect(40, 27, 46, 34, "wood_l")
    s.rect(41, 29, 43, 32, "gold")
    s.px(44, 30, "gold")
    s.px(41, 28, "cream_l")
    return s.outline()


def fortress():
    s = Spr(64, 64)
    # muralha
    s.rect(8, 30, 55, 60, "stone_d")
    s.rect(8, 30, 55, 32, "stone")
    for x in range(8, 56, 6):
        s.rect(x, 26, x + 3, 30, "stone_d")
    for y in range(36, 60, 6):
        s.line([(8, y), (55, y)], "stone_dd")
    # torre central
    s.rect(22, 14, 41, 44, "stone")
    s.rect(22, 14, 25, 44, "stone_l")
    s.rect(38, 14, 41, 44, "stone_d")
    for x in range(21, 42, 5):
        s.rect(x, 10, x + 2, 14, "stone")
    # torres laterais com telhado vermelho
    for x0 in (2, 48):
        s.rect(x0 + 2, 16, x0 + 13, 60, "stone")
        s.rect(x0 + 2, 16, x0 + 4, 60, "stone_l")
        s.rect(x0 + 11, 16, x0 + 13, 60, "stone_d")
        s.poly([(x0, 17), (x0 + 7, 3), (x0 + 8, 3), (x0 + 15, 17)], "red_d")
        s.poly([(x0, 17), (x0 + 7, 3), (x0 + 7, 17)], "red")
        s.rect(x0 + 6, 24, x0 + 8, 29, "ink")
        s.rect(x0 + 6, 25, x0 + 8, 26, "gold_d")
    # portão
    s.rect(26, 44, 37, 60, "ink")
    s.ell(26, 39, 37, 50, "ink")
    for x in (28, 31, 34):
        s.line([(x, 44), (x, 60)], "stone_dd")
    s.line([(26, 52), (37, 52)], "stone_dd")
    # estandartes vermelhos
    for x in (14, 44):
        s.rect(x, 33, x + 5, 44, "red")
        s.poly([(x, 44), (x + 5, 44), (x + 2, 47)], "red")
        s.rect(x + 2, 36, x + 3, 39, "gold")
    # bandeira dourada
    s.line([(31, 0), (31, 10)], "wood_d")
    s.poly([(32, 0), (41, 2), (32, 5)], "gold")
    s.rect(23, 20, 26, 25, "ink")
    s.rect(37, 20, 40, 25, "ink")
    return s.outline()


def camp():
    s = Spr(32, 32)
    s.ell(5, 24, 26, 30, "earth")
    s.line([(8, 27), (23, 23)], "wood", 2)
    s.line([(8, 23), (23, 27)], "wood_d", 2)
    s.poly([(10, 25), (13, 14), (16, 19), (18, 10), (21, 25)], "red")
    s.poly([(12, 25), (15, 18), (17, 21), (18, 15), (20, 25)], "gold")
    s.poly([(14, 25), (16, 21), (18, 25)], "cream_l")
    return s.outline()


# ------------------------------------------------------------------ ícones 12x12

def coin():
    s = Spr(12, 12)
    s.ell(1, 1, 10, 10, "gold_d")
    s.ell(1, 0, 10, 9, "gold")
    s.ell(3, 2, 8, 7, "gold_d")
    s.ell(4, 3, 7, 6, "gold")
    s.px(3, 2, "cream_l")
    s.px(2, 3, "cream_l")
    return s.outline()


def skull():
    s = Spr(12, 12)
    s.ell(1, 0, 10, 8, "cream")
    s.rect(3, 7, 8, 10, "cream")
    s.rect(3, 3, 4, 5, "ink")
    s.rect(7, 3, 8, 5, "ink")
    s.px(5, 6, "ink")
    s.px(6, 6, "ink")
    s.px(4, 10, "cream_d")
    s.px(6, 10, "cream_d")
    s.rect(8, 1, 9, 6, "cream_d")
    return s.outline()


def sword():
    s = Spr(12, 12)
    s.line([(3, 8), (10, 1)], "stone_l", 2)
    s.line([(4, 8), (10, 2)], "stone_d")
    s.line([(1, 6), (5, 10)], "gold", 2)
    s.line([(1, 10), (2, 9)], "wood")
    return s.outline()


def guilt():
    s = Spr(12, 12)
    s.ell(2, 4, 9, 11, "red")
    s.poly([(2, 7), (5, 0), (6, 0), (9, 7)], "red")
    s.ell(4, 6, 6, 8, "#ffd1d8")
    return s.outline()


# ------------------------------------------------------------------ cenário 16x16

def tree():
    s = Spr(16, 16)
    s.rect(7, 10, 8, 15, "wood_d")
    s.ell(2, 2, 13, 11, "wine")
    s.ell(2, 1, 11, 9, "rose_d")
    s.ell(4, 2, 8, 5, "rose")
    return s.outline()


def pine():
    s = Spr(16, 16)
    s.rect(7, 12, 8, 15, "wood_d")
    s.poly([(2, 13), (7, 5), (8, 5), (13, 13)], "wine")
    s.poly([(3, 9), (7, 1), (8, 1), (12, 9)], "rose_d")
    s.poly([(4, 8), (7, 2), (7, 8)], "rose")
    return s.outline()


def bush():
    s = Spr(16, 16)
    s.ell(1, 8, 9, 15, "wine")
    s.ell(6, 7, 14, 15, "rose_d")
    s.ell(7, 8, 10, 10, "rose")
    s.px(4, 10, "red")
    s.px(11, 12, "red")
    return s.outline()


def rocks():
    s = Spr(16, 16)
    s.ell(2, 8, 10, 15, "stone_d")
    s.ell(2, 8, 8, 13, "stone")
    s.ell(9, 11, 14, 15, "stone_dd")
    s.px(4, 9, "stone_l")
    return s.outline()


def grass():
    s = Spr(16, 16)
    for x, h in ((3, 5), (5, 7), (7, 4), (10, 6), (12, 4)):
        s.line([(x, 15), (x + (1 if x % 2 else -1), 15 - h)], "rose_d")
    return s.plain()


def flowers():
    s = Spr(16, 16)
    for x, y, c in ((3, 9, "gold"), (8, 7, "cream"), (12, 10, "rose_l")):
        s.line([(x, y + 1), (x, 15)], "rose_d")
        s.px(x, y, c)
        s.px(x - 1, y, c)
        s.px(x + 1, y, c)
        s.px(x, y - 1, c)
    return s.plain()


def dead_tree():
    s = Spr(16, 16)
    s.line([(8, 15), (8, 4)], "wood_d", 2)
    s.line([(8, 8), (3, 4)], "wood_d")
    s.line([(9, 6), (13, 2)], "wood_d")
    s.line([(4, 5), (3, 2)], "wood_d")
    return s.outline()


def stump():
    s = Spr(16, 16)
    s.rect(4, 10, 11, 15, "wood")
    s.ell(4, 8, 11, 12, "wood_l")
    s.ell(6, 9, 9, 11, "cream_d")
    s.rect(4, 10, 5, 15, "wood_d")
    return s.outline()


# ------------------------------------------------------------------ relíquias 16x16

def r_rosario():
    s = Spr(16, 16)
    for i, (x, y) in enumerate([(2, 6), (3, 2), (7, 0), (11, 2), (12, 6)]):
        s.ell(x - 1, y, x + 2, y + 3, "rose_l" if i % 2 else "cream")
    s.line([(3, 9), (6, 11)], "gold_d")
    s.line([(12, 9), (9, 11)], "gold_d")
    s.rect(6, 9, 9, 15, "gold")
    s.rect(4, 11, 11, 12, "gold")
    return s.outline()


def r_agua():
    s = Spr(16, 16)
    s.rect(6, 1, 9, 2, "wood")
    s.rect(6, 3, 9, 5, "cream")
    s.ell(2, 5, 13, 15, "cream")
    s.ell(3, 8, 12, 15, "blue")
    s.ell(4, 9, 7, 11, "cream_l")
    s.rect(7, 10, 8, 14, "gold")
    s.rect(6, 11, 9, 11, "gold")
    return s.outline()


def r_moeda():
    s = Spr(16, 16)
    s.ell(1, 2, 14, 15, "gold_d")
    s.ell(1, 1, 14, 13, "gold")
    s.ell(4, 4, 11, 10, "gold_d")
    s.rect(7, 4, 8, 10, "gold")
    s.px(3, 3, "cream_l")
    s.px(2, 5, "cream_l")
    return s.outline()


def r_estandarte():
    s = Spr(16, 16)
    s.rect(2, 0, 3, 15, "wood")
    s.rect(4, 1, 13, 9, "red")
    s.poly([(4, 9), (13, 9), (13, 12), (8, 10), (4, 12)], "red")
    s.rect(7, 3, 10, 6, "gold")
    s.px(2, 0, "gold")
    return s.outline()


def r_mortalha():
    s = Spr(16, 16)
    s.ell(2, 1, 13, 12, "cream")
    s.rect(2, 7, 13, 13, "cream")
    for x in (2, 6, 10):
        s.poly([(x, 13), (x + 4, 13), (x + 2, 15)], "cream")
    s.rect(5, 5, 6, 7, "ink")
    s.rect(9, 5, 10, 7, "ink")
    s.rect(11, 3, 12, 11, "cream_d")
    return s.outline()


def r_ferradura():
    s = Spr(16, 16)
    s.ell(1, 3, 14, 15, "stone")
    s.d.ellipse([4, 6, 11, 13], fill=(0, 0, 0, 0))
    s.d.rectangle([4, 10, 11, 15], fill=(0, 0, 0, 0))
    s.rect(1, 12, 3, 15, "stone")
    s.rect(12, 12, 14, 15, "stone")
    for x, y in ((2, 8), (13, 8), (4, 4), (11, 4)):
        s.px(x, y, "stone_dd")
    s.rect(1, 9, 2, 13, "stone_l")
    return s.outline()


# ------------------------------------------------------------------ personagens 28x28 (32 com contorno)

def ermo():
    """Ermo, o Peão Bruxo: um peão de capuz e manto rasgado, com cajado."""
    s = Spr(28, 28)
    cloak, cloak_d, cloak_l = "#4f3f60", "#3a2c48", "#6b5a7c"
    # cajado (atrás da mão) com a pedra pálida em cima
    s.rect(23, 5, 23, 27, "wood_d")
    s.rect(22, 5, 22, 26, "wood")
    s.ell(20, 0, 25, 5, "#c9b8ff")
    s.rect(22, 1, 23, 2, "#f1ecff")
    # base do peão, gasta
    s.rect(3, 24, 21, 27, "#3e3048")
    s.rect(4, 24, 20, 24, "#56456a")
    # manto, mais largo embaixo, com a barra rasgada
    s.poly([(8, 12), (17, 12), (21, 24), (3, 24)], cloak)
    for x0, x1 in ((4, 7), (9, 12), (14, 17)):
        s.poly([(x0, 24), (x1, 24), ((x0 + x1) // 2, 20)], cloak_d)
    s.rect(10, 18, 12, 20, cloak_l)          # remendo
    s.px(11, 19, cloak_d)
    s.rect(8, 15, 17, 16, "#8a6a4a")         # corda na cintura
    s.px(16, 17, "#8a6a4a")
    s.px(16, 18, "#8a6a4a")
    # capuz com ponta e o rosto no escuro, só os olhos
    s.ell(6, 2, 19, 15, cloak)
    s.poly([(10, 4), (13, 0), (16, 4)], cloak)
    s.rect(7, 4, 8, 11, cloak_l)
    s.ell(9, 6, 16, 13, "#140a12")
    s.px(11, 9, "#d8e6ff")
    s.px(14, 9, "#d8e6ff")
    # mão pálida segurando o cajado
    s.rect(20, 14, 23, 16, "stone_l")
    s.px(20, 16, "stone")
    return s.outline()


# ------------------------------------------------------------------ ícones do menu 12x12 (16 com contorno)

def m_campaign():
    """Bandeira no mastro."""
    s = Spr(12, 12)
    s.rect(1, 0, 2, 11, "wood")
    s.px(1, 0, "gold")
    s.px(2, 0, "gold")
    s.poly([(3, 1), (11, 1), (9, 4), (11, 7), (3, 7)], "red")
    s.rect(3, 1, 10, 2, "#f0647a")
    s.rect(5, 3, 6, 5, "gold")
    return s.outline()


def m_play():
    """Duas espadas cruzadas."""
    s = Spr(12, 12)
    for flip in (False, True):
        pts = [(1, 1), (8, 8)] if not flip else [(10, 1), (3, 8)]
        s.line(pts, "stone_l", 2)
        gx, gy = (8, 8) if not flip else (3, 8)
        s.rect(gx - 1, gy - 1, gx + 1, gy + 1, "gold")
        hx, hy = (10, 10) if not flip else (1, 10)
        s.rect(min(gx, hx), min(gy, hy) + 1, max(gx, hx), max(gy, hy), "wood")
    return s.outline()


def m_help():
    """Livro fechado com fecho dourado."""
    s = Spr(12, 12)
    s.rect(2, 0, 11, 11, "cream")
    s.rect(1, 0, 10, 10, "wine")
    s.rect(1, 0, 2, 10, "rose_d")
    s.rect(4, 3, 8, 4, "gold")
    s.rect(10, 4, 11, 6, "gold_d")
    return s.outline()


def m_settings():
    """Engrenagem de pedra."""
    s = Spr(12, 12)
    s.ell(1, 1, 10, 10, "stone")
    for x0, y0, x1, y1 in ((5, 0, 6, 11), (0, 5, 11, 6)):
        s.rect(x0, y0, x1, y1, "stone")
    for x, y in ((1, 1), (9, 1), (1, 9), (9, 9)):
        s.rect(x, y, x + 1, y + 1, "stone")
    s.ell(3, 3, 8, 8, "stone_l")
    s.ell(4, 4, 7, 7, "ink")
    return s.outline()


def m_quit():
    """Porta de madeira em arco."""
    s = Spr(12, 12)
    s.ell(1, 0, 10, 8, "wood")
    s.rect(1, 4, 10, 11, "wood")
    s.rect(5, 1, 5, 11, "wood_d")
    s.rect(3, 2, 3, 11, "wood_l")
    s.rect(8, 6, 8, 7, "gold")
    return s.outline()


def main():
    sheet = Image.new("RGBA", (312, 152), (0, 0, 0, 0))
    for i, fn in enumerate([battle, elite, chapel, shop, grave, tavern]):
        sheet.paste(fn(), (52 * i, 0))
    sheet.paste(fortress(), (0, 52))
    sheet.paste(camp(), (68, 52))
    for i, fn in enumerate([coin, skull, sword, guilt]):
        sheet.paste(fn(), (104 + 16 * i, 52))
    for i, fn in enumerate([tree, pine, bush, rocks, grass, flowers, dead_tree, stump]):
        sheet.paste(fn(), (104 + 20 * i, 72))
    for i, fn in enumerate([r_rosario, r_agua, r_moeda, r_estandarte, r_mortalha, r_ferradura]):
        sheet.paste(fn(), (104 + 20 * i, 92))
    sheet.paste(ermo(), (0, 120))
    for i, fn in enumerate([m_campaign, m_play, m_help, m_settings, m_quit]):
        sheet.paste(fn(), (32 + 16 * i, 120))
    sheet.save(os.path.join(ROOT, "map.png"))
    return sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)


if __name__ == "__main__":
    os.makedirs(ROOT, exist_ok=True)
    main().save("/tmp/claude-0/s/442567454382/scratchpad/map_preview.png") if os.environ.get("PREVIEW") else main()
    print("map.png gerado em", os.path.normpath(ROOT))
