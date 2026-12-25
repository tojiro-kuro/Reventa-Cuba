#!/usr/bin/env python3
"""NPC v1: ciclo de reposo de 8 cuadros con personalidad, misma celda que antes.
Parte del primer cuadro de cada hoja actual y le aplica transformaciones:
respiracion (desplazamiento de 1 px), parpadeo sobre los ojos detectados,
pulso de la lampara y un gesto propio de cada personaje.
Salida: assets/sprites/npc_*.png (8 columnas, una fila)."""
import os
from PIL import Image
import numpy as np
import gen_lua_v2 as v2

OUT = v2.OUT
SKIN = (222, 210, 196, 255)

# celda, ojos (x,y) y lampara (x,y, radio) por NPC
SPEC = {
    "npc_cenizo":  dict(cell=(24, 32), eyes=[(10, 9), (13, 9)], lamp=(19, 22, 9), gesture="lamp"),
    "npc_liria":   dict(cell=(24, 24), eyes=[(11, 8)], lamp=(12, 12, 10), gesture="sing"),
    "npc_brasa":   dict(cell=(24, 28), eyes=[(9, 9), (13, 9)], lamp=(11, 10, 9), gesture="ember"),
    "npc_polilla": dict(cell=(24, 30), eyes=[(10, 8), (13, 8)], lamp=(6, 18, 7), gesture="satchel"),
    "npc_ferro":   dict(cell=(24, 30), eyes=[(10, 7), (13, 7)], lamp=(20, 20, 8), gesture="hammer"),
    "npc_hilo":    dict(cell=(16, 24), eyes=[(6, 7), (9, 7)], lamp=(8, 14, 6), gesture="fade"),
}
BOB = [0, 0, -1, -1, 0, 0, 0, -1]
BLINK = {5}
GLOW = [0.55, 0.65, 0.75, 0.85, 0.7, 0.6, 0.55, 0.65]

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "base")   # hojas originales de 2 cuadros (no se sobrescriben)

def base_cell(name, cell):
    im = Image.open(os.path.join(BASE, f"{name}.png")).convert("RGBA")
    return im.crop((0, 0, cell[0], cell[1]))

def shift(im, dy):
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (0, dy), im)
    return out

def paint(im, xy, col):
    im.putpixel(xy, col)

def frame(name, spec, i):
    cell = spec["cell"]
    base = base_cell(name, cell)
    f = shift(base, BOB[i])
    if i in BLINK:
        for (x, y) in spec["eyes"]:
            paint(f, (x, y + BOB[i]), SKIN)
            if name == "npc_hilo":
                paint(f, (x, y + BOB[i]), (110, 120, 140, 255))
    # pulso de lampara
    lx, ly, lr = spec["lamp"]
    v2.glow(f, lx, ly + BOB[i], lr, (255, 214, 130), GLOW[i])
    g = spec["gesture"]
    if g == "ember" and i in (2, 6):
        for x in (9, 10, 13, 14):
            paint(f, (x, 9 + BOB[i]), (255, 210, 150, 255))
    if g == "hammer" and i in (3, 4):
        # chispas al golpear el yunque
        for (x, y) in [(15, 22), (14, 21), (17, 21)]:
            paint(f, (x, y), (255, 214, 130, 255))
    if g == "fade":
        a = np.asarray(f).copy()
        a[..., 3] = (a[..., 3] * (0.75 + 0.25 * abs(np.sin(np.pi * i / 8)))).astype(np.uint8)
        f = Image.fromarray(a, "RGBA")
    if g == "sing" and i in (2, 3, 6):
        paint(f, (12, 11 + BOB[i]), (60, 40, 60, 255))
    return f

def main():
    print("NPCs v1:")
    for name, spec in SPEC.items():
        cell = spec["cell"]
        sheet = Image.new("RGBA", (cell[0] * 8, cell[1]), (0, 0, 0, 0))
        for i in range(8):
            sheet.paste(frame(name, spec, i), (i * cell[0], 0), frame(name, spec, i))
        sheet.save(os.path.join(OUT, f"{name}.png"))
        print("  ->", name, sheet.size)

if __name__ == "__main__":
    main()
