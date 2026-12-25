#!/usr/bin/env python3
"""Lua v4: personalidad en reposo.
- idle: 12 cuadros (3 s). Respira, parpadea una vez, la lampara parpadea,
  la capa ondea y la cabeza se ladea un instante.
- fidget (fila 13): 8 cuadros que se activan tras ~4 s quieta: mira a los
  lados, levanta la lampara, la balancea y vuelve a mirar al frente.
Hereda todo lo demas de v3. Salida: assets/sprites/player.png (12 col x 14 filas).
"""
import math, os
from PIL import Image
import gen_lua_v2 as v2
import gen_lua_v3 as v3
from gen_lua_v2 import CW, CH, CX, GROUND

COLS = 12
ROWS = v3.ROWS + ["fidget"]

def idle_frames():
    out = []
    bob = [0, 0, -1, -1, -1, 0, 0, 0, 0, 0, 0, 0]
    wave = [0, 0, 1, 1, 2, 1, 0, 0, 1, 2, 1, 0]
    hand_dy = [0, 0, 1, 1, 1, 0, 0, -1, -1, -1, 0, 0]
    glow = [10, 10, 11, 9, 10, 11, 10, 10, 9, 10, 11, 10]
    head_dx = [0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0]
    for i in range(12):
        out.append(dict(bob=bob[i], wave=wave[i], hand=(CX + 7, 21 + hand_dy[i]),
                        glow=glow[i], head_dx=head_dx[i], blink=(i == 10),
                        eye_dx=(1 if i in (6, 7) else 0)))
    return out

def fidget_frames():
    return [
        dict(eye_dx=-1, head_dx=-1, hand=(CX + 7, 20), wave=1),
        dict(eye_dx=-1, head_dx=-1, hand=(CX + 7, 20), wave=2),
        dict(eye_dx=1, head_dx=1, hand=(CX + 7, 20), wave=2),
        dict(eye_dx=1, head_dx=1, hand=(CX + 7, 20), wave=1),
        dict(blink=True, head_dx=0, hand=(CX + 7, 21), wave=0),
        dict(hand=(CX + 8, 16), glow=12, wave=1),              # levanta la lampara
        dict(hand=(CX + 9, 19), glow=11, head_dx=1, wave=2),   # la balancea
        dict(hand=(CX + 7, 21), glow=10, wave=1),
    ]

def main():
    F = v3.frames_def()
    F["idle"] = idle_frames()
    F["fidget"] = fidget_frames()
    sheet = Image.new("RGBA", (CW * COLS, CH * len(ROWS)), (0, 0, 0, 0))
    counts = {}
    for r, name in enumerate(ROWS):
        counts[name] = len(F[name])
        for c, P in enumerate(F[name][:COLS]):
            sheet.paste(v3.render_cell(P, name, c), (c * CW, r * CH))
    out = v3.OUT
    os.makedirs(out, exist_ok=True)
    path = os.path.join(out, "player.png")
    sheet.save(path)
    print("->", path, sheet.size, counts)

if __name__ == "__main__":
    main()
