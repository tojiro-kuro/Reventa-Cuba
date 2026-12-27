#!/usr/bin/env python3
"""Lua v5: frenado natural + anclajes de la lampara para el halo de luz.
- Fila 14 "skid": 3 cuadros de frenado con los pies deslizando y polvo.
- player_anchors.json: por cada cuadro, donde esta la lampara (x, y), hacia donde
  se inclina la luz (aim, -1 izquierda .. 1 derecha) y cuanta energia tiene.
  El juego usa esto para que el halo siga la lampara y se incline hacia donde mira.
Salida: assets/sprites/player.png (12 col x 15 filas) y player_anchors.json
"""
import json, os
from PIL import Image, ImageDraw
import gen_lua_v2 as v2
import gen_lua_v3 as v3
import gen_lua_v4 as v4
from gen_lua_v2 import CW, CH, CX, GROUND

COLS = 12
ROWS = v4.ROWS + ["skid"]
FIDGET_AIM = [-1, -1, 1, 1, 0, 0, 1, 0]   # hacia donde mira/inclina la luz en cada cuadro

def skid_frames():
    return [
        dict(bob=0, lean=-2, wave=2, feet=[(CX + 4, GROUND), (CX - 1, GROUND)], hand=(CX + 9, 18), back_hand=(CX - 6, 21)),
        dict(bob=0, lean=-3, wave=3, feet=[(CX + 6, GROUND), (CX + 1, GROUND)], hand=(CX + 10, 19), back_hand=(CX - 7, 20)),
        dict(bob=0, lean=-1, wave=1, feet=[(CX + 3, GROUND), (CX - 2, GROUND)], hand=(CX + 8, 20)),
    ]

def lantern_anchor(P, name):
    bob = P.get("bob", 0)
    hand = P.get("hand", (CX + 7, 17 + bob))
    cx, cy = hand[0], hand[1] + 4
    lit = P.get("lantern_on", True)
    energy = 0.0 if not lit else 0.45 + (0.15 if P.get("glow", 10) > 10 else 0.0)
    if P.get("focus"):
        energy = 0.8
    aim = P.get("aim", 0)
    return [cx, cy, aim, round(energy, 2)]

def main():
    F = v3.frames_def()
    F["idle"] = v4.idle_frames()
    F["fidget"] = v4.fidget_frames()
    for i, P in enumerate(F["fidget"]):
        P["aim"] = FIDGET_AIM[i]
    F["skid"] = skid_frames()
    sheet = Image.new("RGBA", (CW * COLS, CH * len(ROWS)), (0, 0, 0, 0))
    anchors = []
    for r, name in enumerate(ROWS):
        row_anchors = []
        for c, P in enumerate(F[name][:COLS]):
            cell = v3.render_cell(P, name, c)
            if name == "skid" and c < 2:
                d = ImageDraw.Draw(cell, "RGBA")
                d.point([(CX - 6 + c * 2, 30), (CX - 4 + c * 2, 31), (CX - 8, 28)], fill=(200, 210, 230, 170))
            sheet.paste(cell, (c * CW, r * CH), cell)
            row_anchors.append(lantern_anchor(P, name))
        # rellena columnas vacias para que el indice coincida con hframes
        while len(row_anchors) < COLS:
            row_anchors.append([CX, 20, 0, 0.0])
        anchors.append(row_anchors)
    out = v3.OUT
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, "player.png"))
    with open(os.path.join(out, "player_anchors.json"), "w") as f:
        json.dump({"cell": 32, "rows": anchors}, f)
    # retrato (40x40) con el cuadro idle: marco de la interfaz + la figura centrada
    from PIL import Image as _I
    frame_idle = sheet.crop((0, 0, CW, CH))
    port = _I.new("RGBA", (40, 40), (16, 20, 34, 255))
    pd = ImageDraw.Draw(port)
    pd.rectangle([0, 0, 39, 39], outline=(90, 102, 136, 255), width=2)
    port.alpha_composite(frame_idle.resize((CW, CH), _I.NEAREST), (4, 4))
    port.save(os.path.join(out, "portrait_lua.png"))
    print("->", sheet.size, "filas:", len(ROWS), "anclajes:", sum(len(r) for r in anchors))

if __name__ == "__main__":
    main()
