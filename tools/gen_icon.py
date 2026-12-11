#!/usr/bin/env python3
"""Ícone do jogo (assets/sprites/icon.png, 256x256): o rei com uma nuvem de culpa chovendo
em cima, montado com os próprios sprites de pieces.png e icons.png. Uso: python3 tools/gen_icon.py"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..")
SPR = os.path.join(ROOT, "assets", "sprites")
INK, PLUM, WINE, ROSE = (26, 13, 20), (58, 26, 42), (94, 37, 55), (180, 90, 107)
RAIN = (169, 184, 208)


def main():
    pieces = Image.open(os.path.join(SPR, "pieces.png")).convert("RGBA")
    icons = Image.open(os.path.join(SPR, "icons.png")).convert("RGBA")
    king = pieces.crop((5 * 32, 0, 6 * 32, 32)).resize((32 * 5, 32 * 5), Image.NEAREST)
    cloud = icons.crop((32, 32, 58, 48)).resize((26 * 4, 16 * 4), Image.NEAREST)

    im = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, 255, 255), 36, fill=INK)
    d.rounded_rectangle((8, 8, 247, 247), 30, fill=PLUM)
    d.rounded_rectangle((8, 196, 247, 247), 30, fill=WINE)   # chão
    d.rectangle((8, 196, 247, 214), fill=WINE)
    im.alpha_composite(king, (48, 84))
    im.alpha_composite(cloud, (76, 12))
    d = ImageDraw.Draw(im)
    for x, y in [(92, 82), (160, 80)]:   # garoa caindo dos lados da coroa
        d.rectangle((x, y, x + 3, y + 8), fill=RAIN)
    im.save(os.path.join(SPR, "icon.png"))
    print("assets/sprites/icon.png")


if __name__ == "__main__":
    main()
