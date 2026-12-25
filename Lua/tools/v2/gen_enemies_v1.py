#!/usr/bin/env python3
"""Enemigos v1: mismas celdas que antes (20x16, 20x20, 32x32) para no tocar hitboxes.
Cada enemigo gana filas de animacion con personalidad:
- walker  (cascaron):  fila 0 walk 6f (patas en oleaje, antenas), fila 1 idle 6f (pinzas, antenas), fila 2 hurt 2f
- flyer   (polilla):   fila 0 fly 6f (alas en ciclo), fila 1 idle 4f (aleteo lento)
- spitter (capullo):   fila 0 idle 6f (respira, luz del nucleo), fila 1 shoot 4f (se hincha y escupe), fila 2 hurt 1f
- guardian (guardian de piedra): fila 0 walk 6f, fila 1 idle 6f (respira, polvo que cae, ojos), fila 2 hurt 2f
Salida: assets/sprites/enemy_*.png
"""
import math, os
from PIL import Image, ImageDraw
import gen_lua_v2 as v2

OUT = v2.OUT
INK = v2.INK; EMBER = v2.rgb("#ff6b5e"); WHITE = v2.rgb("#f4f7ff")
GOLD = v2.rgb("#ffd479"); CYAN = v2.rgb("#7fe8d8")

def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))

def shade(c, f):
    return (min(255, int(c[0] * f)), min(255, int(c[1] * f)), min(255, int(c[2] * f)), c[3])

def rect(d, x, y, w, h, c):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

def limb(d, p0, p1, col):
    d.line([p0, p1], fill=INK, width=3)
    d.line([p0, p1], fill=col, width=1)

def save_sheet(rows, cw, ch, name):
    """rows: lista de filas, cada fila lista de imagenes (cw x ch)."""
    ncols = max(len(r) for r in rows)
    sheet = new(cw * ncols, ch * len(rows))
    for r, row in enumerate(rows):
        for c, im in enumerate(row):
            sheet.paste(im, (c * cw, r * ch), im)
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, name))
    print("  ->", name, sheet.size)

# ------------------------------------------------------------ walker 20x16
def walker_cell(phase=0.0, bob=0, claw=0, ant=0, hurt=False, blink=False):
    im = new(20, 16); d = ImageDraw.Draw(im, "RGBA")
    body = (150, 60, 60, 255) if hurt else (44, 52, 74, 255)
    top = shade(body, 1.5)
    # patas: oleaje de 3 pares, la fase recorre el cuerpo
    for k in range(3):
        a = phase + k * 2.1
        lift = round(max(0.0, math.sin(a)) * 2)
        x = 5 + k * 4
        limb(d, (x, 11 + bob), (x - 1, 15 - lift), shade(body, 0.8))
        limb(d, (x + 1, 11 + bob), (x + 2, 15 - round(max(0.0, -math.sin(a)) * 2)), shade(body, 0.8))
    # caparazon
    rect(d, 3, 5 + bob, 12, 7, body)
    rect(d, 3, 5 + bob, 12, 2, top)
    rect(d, 2, 7 + bob, 2, 4, shade(body, 0.8))
    rect(d, 4, 6 + bob, 1, 1, shade(top, 1.2))
    # antenas que se mueven
    d.line([(7, 5 + bob), (6 + ant, 1 + bob)], fill=INK, width=1)
    d.line([(10, 5 + bob), (11 + ant, 1 + bob)], fill=INK, width=1)
    d.point([(6 + ant, 1 + bob), (11 + ant, 1 + bob)], fill=GOLD)
    # ojos (parpadeo) y pinza que abre/cierra
    if not blink:
        rect(d, 13, 7 + bob, 2, 1, EMBER)
        v2.glow(im, 14, 7 + bob, 5, (255, 120, 90), 0.6)
    else:
        rect(d, 13, 8 + bob, 2, 1, INK)
    rect(d, 14, 9 + bob, 2, 1, shade(body, 1.3))
    d.point([(16, 8 + bob - claw), (16, 10 + bob + claw)], fill=shade(body, 1.4))
    return im

def walker_sheet():
    walk = [walker_cell(phase=i * (2 * math.pi / 6), bob=(1 if i in (1, 4) else 0), ant=(1 if i % 2 else 0)) for i in range(6)]
    idle = [walker_cell(phase=0.0, bob=(1 if i == 3 else 0), claw=[0, 0, 1, 1, 0, 0][i], ant=[0, 1, 1, 0, -1, 0][i],
                        blink=(i == 4)) for i in range(6)]
    hurt = [walker_cell(hurt=True, bob=1, ant=1), walker_cell(hurt=True, bob=0, ant=0)]
    save_sheet([walk, idle, hurt], 20, 16, "enemy_walker.png")

# ------------------------------------------------------------ flyer 20x16
def flyer_cell(flap=0, bob=0, hurt=False):
    im = new(20, 16); d = ImageDraw.Draw(im, "RGBA")
    wing = (206, 224, 244, 210) if not hurt else (255, 180, 170, 220)
    body = (74, 86, 120, 255) if not hurt else (150, 60, 60, 255)
    # alas: altura segun el aleteo (arriba, medio, abajo)
    up = [-6, -2, 1, -2][flap % 4]
    d.polygon([(10, 8 + bob), (1, 4 + bob + up), (4, 10 + bob)], fill=wing, outline=INK)
    d.polygon([(10, 8 + bob), (19, 4 + bob + up), (16, 10 + bob)], fill=wing, outline=INK)
    rect(d, 9, 5 + bob, 3, 7, body)
    rect(d, 9, 3 + bob, 3, 3, (222, 210, 196, 255))
    d.point([(9, 2 + bob), (11, 2 + bob)], fill=INK)
    rect(d, 10, 4 + bob, 1, 1, EMBER if not hurt else INK)
    v2.glow(im, 10, 6 + bob, 6, (150, 200, 255), 0.35)
    return im

def flyer_sheet():
    fly = [flyer_cell(flap=i, bob=[0, 1, 0, -1, 0, 1][i]) for i in range(6)]
    idle = [flyer_cell(flap=[0, 1, 2, 1][i], bob=[0, 0, 1, 0][i]) for i in range(4)]
    save_sheet([fly, idle], 20, 16, "enemy_flyer.png")

# ------------------------------------------------------------ spitter 20x20
def spitter_cell(inflate=1.0, glow_r=5, core=(255, 170, 110), mouth=0, shot=False, hurt=False):
    im = new(20, 20); d = ImageDraw.Draw(im, "RGBA")
    base = (92, 58, 74, 255) if not hurt else (160, 70, 80, 255)
    rx = 6.0 * inflate; ry = 6.5 * inflate
    cx, cy = 10, 11
    d.ellipse([cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1], fill=INK)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=base)
    d.ellipse([cx - rx + 2, cy - ry + 1, cx, cy - ry + 4], fill=shade(base, 1.4))
    # nucleo luminoso que respira
    v2.glow(im, 10, 10, glow_r, core, 0.9)
    rect(d, 9, 9, 2, 2, (255, 240, 200, 255))
    # boca: se abre al escupir
    d.rectangle([8, 14, 11 + mouth, 14 + mouth], fill=INK)
    if shot:
        v2.glow(im, 13, 14, 4, (127, 232, 216), 0.9)
    return im

def spitter_sheet():
    idle = [spitter_cell(inflate=1.0 + 0.04 * math.sin(2 * math.pi * i / 6), glow_r=4 + round(1.2 * math.sin(2 * math.pi * i / 6) + 1.2),
                         core=(255, 170, 110)) for i in range(6)]
    shoot = [spitter_cell(inflate=1.12, glow_r=8, mouth=0),   # se hincha
             spitter_cell(inflate=1.2, glow_r=10, mouth=1),   # maximo
             spitter_cell(inflate=0.92, glow_r=7, mouth=2, shot=True),  # escupe
             spitter_cell(inflate=1.0, glow_r=5)]             # recupera
    hurt = [spitter_cell(hurt=True, inflate=0.95)]
    save_sheet([idle, shoot, hurt], 20, 20, "enemy_spitter.png")

# ------------------------------------------------------------ guardian 32x32
def guardian_cell(step=0, breath=0, eye=1.0, dust=False, hurt=False, pulse=0):
    im = new(32, 32); d = ImageDraw.Draw(im, "RGBA")
    stone = (92, 98, 116, 255) if not hurt else (150, 90, 96, 255)
    dark = shade(stone, 0.65); light = shade(stone, 1.25)
    # piernas (paso)
    lo = 2 if step in (1, 4) else (-1 if step in (2, 5) else 0)
    rect(d, 9, 25, 5, 6 + lo, dark); rect(d, 18, 25, 5, 6 - lo, dark)
    # torso y cabeza
    by = breath
    rect(d, 7, 12 + by, 18, 14, stone)
    rect(d, 7, 12 + by, 18, 2, light)
    rect(d, 5, 13 + by, 3, 10, dark); rect(d, 24, 13 + by, 3, 10, dark)   # brazos
    rect(d, 11, 4 + by, 10, 8, stone); rect(d, 11, 4 + by, 10, 1, light)
    # ojos que laten
    er = 1 + int(pulse)
    v2.glow(im, 13, 8 + by, 5 + int(eye * 2), (255, 140, 90), 0.8 * eye)
    v2.glow(im, 19, 8 + by, 5 + int(eye * 2), (255, 140, 90), 0.8 * eye)
    rect(d, 13, 7 + by, 2, er, EMBER); rect(d, 18, 7 + by, 2, er, EMBER)
    # grietas
    d.line([(14, 16 + by), (16, 20 + by), (15, 24 + by)], fill=INK, width=1)
    if dust:
        for x, y in [(6, 27), (25, 27), (10, 30), (21, 29)]:
            d.point((x, y), fill=(190, 196, 210, 170))
    return im

def guardian_sheet():
    walk = [guardian_cell(step=i, breath=0, eye=0.8) for i in range(6)]
    idle = [guardian_cell(step=0, breath=[0, 0, 1, 1, 0, 0][i], eye=[0.6, 0.8, 1.0, 1.0, 0.8, 0.6][i],
                          dust=(i in (2, 3)), pulse=[0, 0, 1, 1, 0, 0][i]) for i in range(6)]
    hurt = [guardian_cell(hurt=True, breath=1), guardian_cell(hurt=True, breath=0)]
    save_sheet([walk, idle, hurt], 32, 32, "enemy_guardian.png")

def main():
    print("Enemigos v1:")
    walker_sheet(); flyer_sheet(); spitter_sheet(); guardian_sheet()

if __name__ == "__main__":
    main()
