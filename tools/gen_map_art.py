#!/usr/bin/env python3
"""Gera a folha de arte do mapa da campanha: assets/sprites/map.png

Uso: python3 tools/gen_map_art.py   (precisa de Pillow)

As construções coloridas usam o mesmo contorno e sombreado das peças.
Layout em pixels:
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

from gen_art import PALETTES, render_sprite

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


# Cada região usa três tons (cor, luz e sombra) e o mesmo contorno das peças.
IVORY, WOOD, RED, GOLD, TEAL, TILE, STONE, SLATE, MOSS, FLAME, PLUM = range(1, 12)
MATERIALS = {
    IVORY: PALETTES["white"][1:],
    WOOD: ("#ac6140", "#e5985d", "#713947"),
    RED: (C["red"], "#ff8180", C["red_d"]),
    GOLD: (C["gold"], "#fff1a0", C["gold_d"]),
    TEAL: ("#419da9", "#82d7d4", "#305574"),
    TILE: ("#ce573c", "#ff9961", "#8e3341"),
    STONE: ("#b6a6c7", "#e1d4e4", "#837399"),
    SLATE: ("#776387", "#aa93b5", "#513c63"),
    MOSS: ("#64967b", "#a3c69a", "#3f645f"),
    FLAME: ("#ff8535", "#ffbb50", "#db4135"),
    PLUM: PALETTES["black"][1:],
}


# Os desenhos de 52px terminam em y=45, sobre o anel da rota.
def pedestal(d, color, left=7, right=44, bottom=45):
    d.rectangle((left + 3, bottom - 6, right - 3, bottom - 4), color)
    d.rectangle((left, bottom - 3, right, bottom), color)


def arch(det, x, y, bottom, width=8):
    det.ellipse((x, y, x + width - 1, y + width - 1), 1)
    det.rectangle((x, y + width // 2, x + width - 1, bottom), 1)


def pennant(d, x, y, color=RED):
    d.rectangle((x, y, x + 2, y + 12), WOOD)
    d.polygon([(x + 3, y), (x + 14, y + 3), (x + 3, y + 6)], color)


def battle(d, det):
    pennant(d, 24, 5, GOLD)
    d.polygon([(6, 41), (23, 16), (28, 16), (45, 41)], RED)
    det.polygon([(19, 41), (25, 26), (26, 26), (32, 41)], 1)
    pedestal(d, WOOD, 5, 46)


def elite(d, det):
    pennant(d, 24, 3)
    d.rectangle((12, 15, 39, 26), STONE)
    for x in (18, 29):
        d.rectangle((x, 15, x + 4, 19), 0)
    d.polygon([(15, 27), (36, 27), (34, 39), (17, 39)], SLATE)
    det.line((13, 26, 38, 26), 1)
    d.rectangle((24, 30, 27, 35), GOLD)
    pedestal(d, STONE, 10, 41)


def chapel(d, det):
    d.rectangle((24, 3, 27, 14), GOLD)
    d.rectangle((20, 6, 31, 8), GOLD)
    d.polygon([(13, 24), (24, 13), (27, 13), (38, 24)], TEAL)
    d.rectangle((15, 24, 36, 39), IVORY)
    d.polygon([(9, 31), (15, 26), (36, 26), (42, 31), (42, 39), (9, 39)], IVORY)
    det.ellipse((23, 21, 28, 26), 1)
    arch(det, 22, 30, 39)
    pedestal(d, STONE)


def shop(d, det):
    d.rectangle((10, 22, 13, 36), WOOD)
    d.rectangle((38, 22, 41, 36), WOOD)
    # As listras acompanham a abertura do toldo.
    d.polygon([(6, 19), (12, 9), (39, 9), (45, 19)], RED)
    for x in (6, 14, 22, 30, 38):
        d.ellipse((x, 16, x + 7, 24), RED)
    for x, top in ((14, 18), (30, 28)):
        d.polygon([(x, 19), (top, 9), (top + 5, 9), (x + 7, 19)], IVORY)
        d.ellipse((x, 16, x + 7, 24), IVORY)
    d.rectangle((8, 34, 43, 36), GOLD)
    d.rectangle((11, 37, 40, 39), WOOD)
    det.line((11, 36, 40, 36), 1)
    pedestal(d, WOOD)


def grave(d, det):
    d.ellipse((13, 10, 38, 33), STONE)
    d.rectangle((13, 22, 38, 39), STONE)
    det.rectangle((24, 17, 27, 33), 1)
    det.rectangle((19, 22, 32, 25), 1)
    det.line((14, 39, 37, 39), 1)
    pedestal(d, MOSS, 8, 43)


def tavern(d, det):
    d.rectangle((33, 9, 38, 22), SLATE)
    d.rectangle((32, 7, 39, 10), STONE)
    d.polygon([(5, 25), (23, 10), (26, 10), (45, 25)], TILE)
    d.rectangle((10, 25, 40, 39), IVORY)
    det.line((7, 25, 43, 25), 1)
    d.rectangle((15, 29, 21, 35), PLUM)
    d.rectangle((16, 30, 20, 34), GOLD)
    arch(det, 28, 29, 39)
    pedestal(d, WOOD)


def fortress(d, det):
    pennant(d, 32, 4)
    d.rectangle((22, 16, 45, 55), SLATE)
    for x in (27, 37):
        d.rectangle((x, 16, x + 3, 20), 0)
    det.line((23, 26, 44, 26), 1)
    d.rectangle((32, 30, 35, 36), GOLD)
    for x in (7, 45):
        d.rectangle((x, 28, x + 15, 37), STONE)
        for dx in (4, 10):
            d.rectangle((x + dx, 28, x + dx + 1, 31), 0)
        d.rectangle((x + 2, 38, x + 13, 55), STONE)
        det.line((x + 1, 37, x + 14, 37), 1)
    arch(det, 28, 42, 55, 12)
    pedestal(d, PLUM, 6, 61, 61)


def camp(d, det):
    d.polygon([(17, 4), (23, 11), (24, 16), (27, 12), (29, 20), (25, 26),
               (10, 26), (7, 20), (10, 12), (13, 16)], FLAME)
    d.polygon([(14, 24), (17, 16), (21, 24)], GOLD)
    d.rectangle((5, 27, 30, 30), WOOD)
    det.line((9, 26, 26, 26), 1)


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
        sheet.paste(render_sprite(fn, 52, C["ink"], MATERIALS), (52 * i, 0))
    sheet.paste(render_sprite(fortress, 68, C["ink"], MATERIALS), (0, 52))
    sheet.paste(render_sprite(camp, 36, C["ink"], MATERIALS), (68, 52))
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
