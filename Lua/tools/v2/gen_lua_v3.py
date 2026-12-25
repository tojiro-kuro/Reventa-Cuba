#!/usr/bin/env python3
"""Lua v3: animaciones pulidas sobre el dibujo de v2.
Novedades frente a v2:
- Estiramiento y aplastamiento (squash & stretch) en salto, caida y aterrizaje.
- Mas cuadros por animacion: correr 8, reposo 6, ataques 4/3/3, dash 3, daño 2.
- Fila nueva "land" (aterrizaje).
- Anticipacion antes del salto y del ataque, recuperacion despues.
Depende de gen_lua_v2.py (figure, new, glow, colores). Salida: assets/sprites/player.png
con 8 columnas x 13 filas de 32x32.
"""
import math, os
from PIL import Image, ImageDraw
import gen_lua_v2 as v2
from gen_lua_v2 import figure, new, glow, CW, CH, CX, GROUND, INK, GOLD, GOLD3, CLOAK2

COLS = 8
ROWS = ["idle", "run", "jump", "fall", "wall", "dash", "atk_side", "atk_up",
        "atk_down", "hurt", "focus", "death", "land"]
OUT = os.environ.get("LUA_SPRITES") or v2.OUT

def squash(im, sx, sy):
    """Escala la figura desde los pies (fila inferior fija)."""
    W, H = im.size
    nw = max(1, round(W * sx))
    nh = max(1, round(H * sy))
    scaled = im.resize((nw, nh), Image.NEAREST)
    out = new()
    out.paste(scaled, ((W - nw) // 2, H - nh), scaled)
    return out

def run_pose(t):
    a = 2 * math.pi * t
    f_dx = round(4 * math.cos(a)); b_dx = round(-4 * math.cos(a))
    f_lift = max(0, round(2.2 * math.sin(a))); b_lift = max(0, round(-2.2 * math.sin(a)))
    bob = -1 if abs(math.sin(2 * a)) > 0.75 else 0
    hd = round(1.5 * math.sin(a))
    return {"feet": [(CX + 3 + f_dx, GROUND - f_lift), (CX - 3 + b_dx, GROUND - b_lift)],
            "bob": bob, "wave": 1 + int(abs(math.sin(a)) * 2),
            "hand": (CX + 7, 22 + hd), "back_hand": (CX - 5, 22 - hd)}

def frames_def():
    F = {r: [] for r in ROWS}
    # reposo: 6 cuadros de respiracion (sy ligero) y farol que se balancea
    for i in range(6):
        s = math.sin(2 * math.pi * i / 6)
        F["idle"].append(dict(bob=[0, 0, -1, -1, 0, 0][i], wave=[0, 1, 1, 2, 1, 0][i],
                              hand=(CX + 7, 21 + [0, 1, 1, 1, 0, 0][i]), sy=1 - 0.02 * (1 - s) / 2))
    # correr: 8 cuadros
    for i in range(8):
        F["run"].append(run_pose(i / 8))
    # salto: anticipacion (agachado), impulso (estirado), cima (recogido)
    F["jump"].append(dict(bob=1, sx=1.12, sy=0.88, feet=[(CX + 3, GROUND), (CX - 3, GROUND)], hand=(CX + 7, 22)))
    F["jump"].append(dict(bob=-2, lean=1, wave=2, sx=0.92, sy=1.0, feet=[(CX + 4, GROUND - 7), (CX + 0, GROUND - 6)], hand=(CX + 8, 14)))
    F["jump"].append(dict(bob=-2, lean=1, wave=3, feet=[(CX + 4, GROUND - 6), (CX + 0, GROUND - 5)], hand=(CX + 8, 15)))
    # caida: piernas abiertas, luego estirado
    F["fall"].append(dict(bob=0, wave=3, feet=[(CX + 6, GROUND - 1), (CX - 5, GROUND - 2)], hand=(CX + 9, 20)))
    F["fall"].append(dict(bob=0, wave=4, sx=0.92, sy=1.0, feet=[(CX + 5, GROUND), (CX - 6, GROUND - 1)], hand=(CX + 9, 17)))
    # aterrizaje: aplastado y recuperacion
    F["land"].append(dict(bob=2, sx=1.22, sy=0.78, feet=[(CX + 3, GROUND), (CX - 3, GROUND)], hand=(CX + 7, 24)))
    F["land"].append(dict(bob=1, sx=1.06, sy=0.94, feet=[(CX + 3, GROUND), (CX - 3, GROUND)], hand=(CX + 7, 23)))
    # pared
    F["wall"].append(dict(bob=0, lean=2, feet=[(CX + 4, GROUND), (CX - 1, GROUND - 3)], hand=(CX + 8, 20), back_hand=(CX + 4, 15)))
    # dash: 3 cuadros de estiramiento
    F["dash"].append(dict(bob=1, lean=3, wave=3, feet=[(CX - 6, GROUND - 1), (CX - 9, GROUND - 2)], hand=(CX + 10, 20), back_hand=(CX + 2, 22), sx=0.95, sy=1.0))
    F["dash"].append(dict(bob=0, lean=3, wave=4, feet=[(CX - 7, GROUND - 2), (CX - 11, GROUND)], hand=(CX + 11, 21), back_hand=(CX + 1, 21), sx=0.92, sy=1.0))
    F["dash"].append(dict(bob=1, lean=2, wave=3, feet=[(CX - 5, GROUND - 1), (CX - 8, GROUND - 1)], hand=(CX + 9, 22), back_hand=(CX + 2, 23)))
    # ataque lateral: anticipacion, arco de golpe, impacto, recuperacion
    F["atk_side"].append(dict(bob=1, lean=-2, hand=(CX - 7, 16), back_hand=(CX - 9, 21), sx=1.05, sy=0.96))
    F["atk_side"].append(dict(bob=0, lean=-1, hand=(CX - 5, 14), back_hand=(CX - 8, 20)))
    F["atk_side"].append(dict(bob=0, lean=3, hand=(CX + 11, 20), back_hand=(CX - 3, 22), sx=1.04, sy=0.97))
    F["atk_side"].append(dict(bob=0, lean=1, hand=(CX + 9, 27), back_hand=(CX - 4, 22)))
    # ataque arriba (3) y abajo (3)
    F["atk_up"].append(dict(bob=0, hand=(CX + 5, 15)))
    F["atk_up"].append(dict(bob=-1, lean=1, hand=(CX + 8, 6)))
    F["atk_up"].append(dict(bob=0, hand=(CX + 6, 11)))
    F["atk_down"].append(dict(bob=-1, feet=[(CX + 4, GROUND), (CX - 4, GROUND - 1)], hand=(CX + 4, 19)))
    F["atk_down"].append(dict(bob=1, lean=2, feet=[(CX + 4, GROUND), (CX - 4, GROUND - 1)], hand=(CX + 10, 31)))
    F["atk_down"].append(dict(bob=0, lean=1, feet=[(CX + 4, GROUND), (CX - 4, GROUND - 1)], hand=(CX + 7, 28)))
    # daño: retroceso con tinte, luego recuperacion
    F["hurt"].append(dict(bob=1, lean=-3, hurt=True, feet=[(CX + 1, GROUND), (CX - 5, GROUND - 1)], hand=(CX + 3, 19), back_hand=(CX - 8, 18), sx=0.96, sy=1.0))
    F["hurt"].append(dict(bob=0, lean=-1, feet=[(CX + 2, GROUND), (CX - 4, GROUND)], hand=(CX + 5, 20)))
    # concentrar: 4 cuadros con brillo creciente
    for bob, rad in [(0, 10), (0, 12), (-1, 14), (0, 16)]:
        F["focus"].append(dict(bob=bob, focus=True, hand=(CX + 2, 13), glow=rad))
    # muerte: 6 cuadros de desplome
    for i in range(6):
        F["death"].append(dict(bob=min(2 + i * 2, 10), lean=-min(i, 5), wave=i % 3, lantern_on=(i < 3),
                               hurt=(i == 0), feet=[(CX + 4 + i, GROUND), (CX - 4 + i, GROUND - 1)],
                               hand=(CX + 4 + i, 24 + i)))
    return F

def render_cell(P, name=None, c=0):
    im = new()
    if name == "dash":
        for k in range(3):
            ghost = new()
            figure(ghost, dict(P, lean=P.get("lean", 0) - 3 - k * 3))
            a = ghost.copy()
            alpha = a.split()[3].point(lambda v: int(v * (0.32 - k * 0.09)))
            a.putalpha(alpha)
            im.alpha_composite(a)
    figure(im, P)
    if P.get("sx") or P.get("sy"):
        im = squash(im, P.get("sx", 1.0), P.get("sy", 1.0))
    d = ImageDraw.Draw(im, "RGBA")
    if name == "atk_side":
        if c == 1:
            v2.swing_arc(im, [4, 4, 30, 30], 300, 60, (255, 214, 130, 200), 1)
        elif c == 2:
            v2.swing_arc(im, [2, 2, 30, 30], 296, 64, GOLD, 3)
            v2.swing_arc(im, [4, 4, 28, 28], 304, 56, (255, 255, 255, 170), 1)
        elif c == 3:
            v2.swing_arc(im, [6, 6, 28, 28], 320, 50, (255, 236, 180, 110), 1)
        else:
            d.line([(CX - 10, 12), (CX - 6, 11)], fill=(255, 255, 255, 110), width=1)
    if name == "atk_up" and c == 1:
        v2.swing_arc(im, [2, -6, 30, 26], 200, 340, GOLD, 2)
    if name == "atk_down" and c == 1:
        v2.swing_arc(im, [2, 16, 30, 40], 20, 160, GOLD, 2)
    if name == "wall":
        d.line([(CX + 9, 6), (CX + 9, 31)], fill=CLOAK2, width=1)
    if name == "fall":
        d.point([(CX - 9, 10), (CX + 10, 26)], fill=(127, 232, 216, 150))
    if name == "jump" and c == 0:
        d.point([(CX - 8, 26), (CX + 9, 27)], fill=(200, 210, 230, 130))
    if name == "land" and c == 0:
        d.point([(CX - 9, 30), (CX - 7, 29), (CX + 8, 29), (CX + 10, 30)], fill=(200, 210, 230, 160))
    if name == "death":
        for k in range(c + 1):
            d.point((4 + k * 4, 4 + (k * 5) % 14), fill=(255, 220, 150, max(40, 170 - k * 25)))
    return im

def main():
    F = frames_def()
    sheet = Image.new("RGBA", (CW * COLS, CH * len(ROWS)), (0, 0, 0, 0))
    counts = {}
    for r, name in enumerate(ROWS):
        counts[name] = len(F[name])
        for c, P in enumerate(F[name][:COLS]):
            sheet.paste(render_cell(P, name, c), (c * CW, r * CH))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "player.png")
    sheet.save(path)
    print("->", path, sheet.size, counts)

if __name__ == "__main__":
    main()
