#!/usr/bin/env python3
"""Lua v2: hoja del jugador a 32x32 con poses reales (no solo desplazamientos).
Cada cuadro define posiciones de piernas, brazos, lampara y capa. Las
animaciones se calculan con fases de ciclo para que correr, saltar y atacar
se lean de verdad a tamano de juego.
Salida: game/assets/sprites/player.png (6 columnas x 12 filas, celda 32x32).
"""
import math, os
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("LUA_SPRITES") or os.path.abspath(os.path.join(HERE, "..", "..", "assets", "sprites"))
CW = CH = 32
COLS = 6
ROWS = ["idle", "run", "jump", "fall", "wall", "dash", "atk_side", "atk_up",
        "atk_down", "hurt", "focus", "death"]

def rgb(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

INK = rgb("#0b0e1a"); GOLD = rgb("#ffd479"); GOLD3 = rgb("#d67c2d")
WHITE = rgb("#f4f7ff"); EMBER = rgb("#ff6b5e"); CYAN = rgb("#7fe8d8")
SKIN = rgb("#f7e3c6"); CLOAK = rgb("#39466f"); CLOAK2 = rgb("#55689b")
CLOAK_DK = rgb("#262f52"); BOOT = rgb("#1a1f33")
# Lua nueva (rediseño): pelo castaño ceniza con un mechon de brasa, capa gris rasgada
HAIR = rgb("#8b7f78"); HAIR2 = rgb("#b3a79c")
CAPE = rgb("#9aa3b8"); CAPE2 = rgb("#c9d0de"); CAPE_DK = rgb("#5a6378")
LEG = rgb("#4d5566"); LEG2 = rgb("#646c7e")

CX = 16       # centro horizontal de la celda
GROUND = 29   # fila de los pies en reposo

def glow(im, cx, cy, r, col, strength=1.0):
    W, H = im.size
    a = np.asarray(im).astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    g = np.clip(1.0 - d / max(float(r), 1.0), 0.0, 1.0) ** 2.2 * strength * 0.6
    src = np.array(col[:3], dtype=np.float32) / 255.0
    sa = g[..., None].astype(np.float32)
    rgb_ = a[..., :3] * (1 - sa) + src * sa
    alpha = a[..., 3:] * (1 - sa) + sa
    out = np.concatenate([rgb_, alpha], axis=2)
    im.paste(Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA"))

def limb(d, p0, p1, w, col):
    d.line([p0, p1], fill=INK, width=w + 2)
    d.line([p0, p1], fill=col, width=w)

def figure(im, P):
    """Dibuja a Lua segun la pose P (dict). Coordenadas absolutas en la celda."""
    d = ImageDraw.Draw(im, "RGBA")
    bob = P.get("bob", 0)
    lean = P.get("lean", 0)
    hip_y = GROUND - 9 + bob
    sh_y = hip_y - 8
    head_y = sh_y - 6
    wave = P.get("wave", 0)
    # capa trasera que ondea
    back = [(CX + lean - 2, sh_y + 1), (CX + lean - 7 - wave, hip_y - 1 + (wave % 2)),
            (CX + lean - 10 - wave, hip_y + 4 + (wave % 2)), (CX + lean - 7, hip_y + 1),
            (CX + lean - 6, hip_y + 5), (CX + lean - 3, hip_y + 4)]
    d.polygon(back, fill=CAPE_DK, outline=INK)
    # marca de polilla en la capa
    for sg in (-1, 1):
        d.polygon([(CX + lean - 4, sh_y + 4), (CX + lean - 4 + sg * 4, sh_y + 1), (CX + lean - 4 + sg * 3, sh_y + 6)],
                  fill=CAPE2)
    # torso
    body = [(CX + lean - 5, sh_y), (CX + lean + 5, sh_y), (CX + 5, hip_y + 1), (CX - 5, hip_y + 1)]
    d.polygon(body, fill=CAPE, outline=INK)
    d.polygon([(CX + lean + 1, sh_y + 1), (CX + lean + 5, sh_y + 1), (CX + 6, hip_y + 2), (CX + 2, hip_y + 2)],
              fill=CAPE2)
    d.line([(CX - 5, hip_y + 1), (CX + 5, hip_y + 1)], fill=GOLD3, width=1)   # cinturon
    # piernas con rodilla, por encima de la capa: se ven en la carrera y el salto
    hips = [(CX + 2, hip_y + 1), (CX - 2, hip_y + 1)]
    feet = P.get("feet", [(CX + 3, GROUND), (CX - 3, GROUND)])
    for i, (hp, ft) in enumerate(zip(hips, feet)):
        col = LEG2 if i == 0 else LEG
        kn = ((hp[0] + ft[0]) // 2 + (1 if ft[0] > hp[0] else -1 if ft[0] < hp[0] else 0),
              (hp[1] + ft[1]) // 2 - 1)
        d.line([hp, kn, ft], fill=INK, width=5, joint="curve")
        d.line([hp, kn, ft], fill=col, width=3, joint="curve")
        d.rectangle([ft[0] - 2, ft[1] - 1, ft[0] + 2, ft[1] + 1], fill=BOOT)
    # brazo trasero
    bh = P.get("back_hand", (CX - 5, sh_y + 6))
    limb(d, (CX + lean - 3, sh_y + 2), bh, 2, CLOAK_DK)
    d.rectangle([bh[0] - 1, bh[1] - 1, bh[0] + 1, bh[1] + 1], fill=SKIN)
    # cabeza: pelo despeinado con un mechon de brasa (sin capucha)
    hx = lean + P.get("head_dx", 0)
    d.ellipse([CX + hx - 6, head_y - 6, CX + hx + 6, head_y + 6], fill=INK)
    d.ellipse([CX + hx - 5, head_y - 5, CX + hx + 5, head_y + 5], fill=HAIR)
    # mechones de punta en la nuca y arriba
    for tx, ty in ((-4, -6), (-1, -7), (2, -6), (-6, -3), (5, -3)):
        d.point((CX + hx + tx, head_y + ty), fill=HAIR2)
    d.rectangle([CX + hx - 2, head_y + 3, CX + hx + 4, head_y + 3], fill=HAIR2)
    d.rectangle([CX + hx - 4, head_y - 2, CX + hx + 4, head_y - 1], fill=HAIR)   # flequillo
    # cara
    d.rectangle([CX + hx - 3, head_y - 1, CX + hx + 3, head_y + 3], fill=SKIN)
    d.line([(CX + hx - 3, head_y - 1), (CX + hx + 3, head_y - 1)], fill=rgb("#dcc3a4"))
    # mechon de brasa que parpadea
    flick = wave % 2
    d.point((CX + hx + 3, head_y - 6), fill=GOLD3)
    d.point((CX + hx + 4, head_y - 7 - flick), fill=EMBER)
    d.point((CX + hx + 3, head_y - 8 - flick), fill=GOLD)
    ec = WHITE if P.get("focus") else INK
    edx = P.get("eye_dx", 0)
    if P.get("blink"):
        d.line([(CX + hx - 2 + edx, head_y + 2), (CX + hx - 2 + edx, head_y + 2)], fill=INK)
        d.line([(CX + hx + 1 + edx, head_y + 2), (CX + hx + 1 + edx, head_y + 2)], fill=INK)
    else:
        d.rectangle([CX + hx - 2 + edx, head_y + 1, CX + hx - 2 + edx, head_y + 1], fill=ec)
        d.rectangle([CX + hx + 1 + edx, head_y + 1, CX + hx + 1 + edx, head_y + 1], fill=ec)
    # cierre de la capa en el cuello (un nudo dorado)
    d.rectangle([CX + lean - 1, sh_y - 1, CX + lean + 1, sh_y], fill=GOLD3, outline=INK)
    # chispa flotando sobre la cabeza
    if P.get("spark", True):
        sx, sy = CX + hx + 9, head_y - 11 + (wave % 2) - (1 if bob < 0 else 0)
        d.point((sx, sy), fill=GOLD)
        glow(im, sx, sy, 5, (255, 190, 110), 0.7)
    # brazo delantero y farol
    fh = P.get("hand", (CX + 7, sh_y + 5))
    limb(d, (CX + lean + 3, sh_y + 2), fh, 2, CAPE)
    d.rectangle([fh[0] - 1, fh[1] - 1, fh[0] + 1, fh[1] + 1], fill=SKIN)
    lx, ly = fh[0], fh[1] + 1
    d.line([(lx, ly - 3), (lx, ly - 1)], fill=GOLD3, width=1)
    d.rectangle([lx - 2, ly, lx + 2, ly + 5], fill=GOLD3, outline=INK)
    if P.get("lantern_on", True):
        d.rectangle([lx - 1, ly + 1, lx + 1, ly + 4], fill=GOLD)
        d.point((lx - 1, ly + 1), fill=WHITE)
        glow(im, lx, ly + 3, P.get("glow", 10), (255, 214, 130), 1.0)
    else:
        d.rectangle([lx - 1, ly + 1, lx + 1, ly + 4], fill=CLOAK_DK)
    if P.get("hurt"):
        # tinte por composicion alfa (dibujar con fill+alpha no mezcla en RGBA)
        tint = Image.new("RGBA", im.size, (0, 0, 0, 0))
        td = ImageDraw.Draw(tint, "RGBA")
        td.rectangle([CX - 6, sh_y, CX + 6, hip_y + 3], fill=(255, 107, 94, 70))
        im.alpha_composite(tint)

def swing_arc(im, box, a0, a1, col, w=2):
    d = ImageDraw.Draw(im, "RGBA")
    d.arc(box, a0, a1, fill=col, width=w)

def fx_dust(im, pts, col):
    d = ImageDraw.Draw(im, "RGBA")
    for x, y in pts:
        d.point((x, y), fill=col)

def run_pose(t):
    """t en [0,1): ciclo de carrera con dos pasos por ciclo."""
    a = 2 * math.pi * t
    f_dx = round(4 * math.cos(a))
    b_dx = round(-4 * math.cos(a))
    f_lift = max(0, round(2 * math.sin(a)))
    b_lift = max(0, round(-2 * math.sin(a)))
    bob = -1 if abs(math.sin(2 * a)) > 0.7 else 0
    hand_dy = round(1.5 * math.sin(a))
    return {
        "feet": [(CX + 3 + f_dx, GROUND - f_lift), (CX - 3 + b_dx, GROUND - b_lift)],
        "bob": bob, "wave": 1 + int(abs(math.sin(a))) * 2,
        "hand": (CX + 7, 22 + hand_dy), "back_hand": (CX - 5, 22 - hand_dy),
    }

def new():
    return Image.new("RGBA", (CW, CH), (0, 0, 0, 0))

def build_frames():
    frames = {r: [] for r in ROWS}
    # idle: respiracion sutil y el farol se balancea
    for i, (bob, hd, wv) in enumerate([(0, 0, 0), (0, 0, 1), (-1, 0, 1), (0, 0, 0)]):
        frames["idle"].append(dict(bob=bob, wave=wv, hand=(CX + 7, 21 + [0, 1, 1, 0][i])))
    # correr: 6 cuadros de ciclo
    for i in range(6):
        frames["run"].append(run_pose(i / 6))
    frames["jump"].append(dict(bob=-2, lean=1, wave=2, feet=[(CX + 4, GROUND - 6), (CX + 0, GROUND - 5)],
                               hand=(CX + 8, 15)))
    frames["fall"].append(dict(bob=0, lean=0, wave=3, feet=[(CX + 6, GROUND - 1), (CX - 5, GROUND - 2)],
                               hand=(CX + 9, 20)))
    frames["wall"].append(dict(bob=0, lean=2, wave=0, feet=[(CX + 4, GROUND), (CX - 1, GROUND - 3)],
                               hand=(CX + 8, 20), back_hand=(CX + 4, 15)))
    frames["dash"].append(dict(bob=1, lean=3, wave=3, feet=[(CX - 6, GROUND - 1), (CX - 9, GROUND - 2)],
                               hand=(CX + 10, 20), back_hand=(CX + 2, 22)))
    frames["dash"].append(dict(bob=0, lean=3, wave=4, feet=[(CX - 7, GROUND - 2), (CX - 11, GROUND)],
                               hand=(CX + 11, 21), back_hand=(CX + 1, 21)))
    # ataque lateral: preparar, golpear, recuperar
    frames["atk_side"].append(dict(bob=0, lean=-1, hand=(CX - 6, 17), back_hand=(CX - 8, 21)))
    frames["atk_side"].append(dict(bob=0, lean=2, hand=(CX + 11, 20), back_hand=(CX - 3, 22)))
    frames["atk_side"].append(dict(bob=0, lean=1, hand=(CX + 9, 27), back_hand=(CX - 4, 22)))
    # ataque arriba
    frames["atk_up"].append(dict(bob=0, hand=(CX + 6, 12)))
    frames["atk_up"].append(dict(bob=-1, lean=1, hand=(CX + 8, 6)))
    # ataque abajo
    frames["atk_down"].append(dict(bob=0, feet=[(CX + 4, GROUND), (CX - 4, GROUND - 1)], hand=(CX + 6, 27)))
    frames["atk_down"].append(dict(bob=1, lean=2, feet=[(CX + 4, GROUND), (CX - 4, GROUND - 1)], hand=(CX + 10, 31)))
    frames["hurt"].append(dict(bob=1, lean=-3, hurt=True, feet=[(CX + 1, GROUND), (CX - 5, GROUND - 1)],
                               hand=(CX + 3, 19), back_hand=(CX - 8, 18)))
    # concentrar: farol en alto y brillo creciente
    for i, (bob, rad) in enumerate([(0, 10), (0, 12), (-1, 14), (0, 16)]):
        frames["focus"].append(dict(bob=bob, focus=True, hand=(CX + 2, 13), glow=rad))
    # muerte: se desploma y el farol se apaga
    for i in range(6):
        frames["death"].append(dict(bob=min(2 + i * 2, 10), lean=-min(i, 5), wave=i % 3,
                                    lantern_on=(i < 3), hurt=(i == 0),
                                    feet=[(CX + 4 + i, GROUND), (CX - 4 + i, GROUND - 1)],
                                    hand=(CX + 4 + i, 24 + i)))
    return frames

def render(name, P):
    im = new()
    figure(im, P)
    return im

def main():
    frames = build_frames()
    sheet = Image.new("RGBA", (CW * COLS, CH * len(ROWS)), (0, 0, 0, 0))
    for r, name in enumerate(ROWS):
        for c, P in enumerate(frames[name][:COLS]):
            im = new()
            if name == "dash":
                # estela: copias tenues hacia atras
                for k in range(3):
                    ghost = new()
                    figure(ghost, dict(P, lean=P.get("lean", 0) - 3 - k * 3))
                    a = np.asarray(ghost).copy()
                    a[..., 3] = (a[..., 3] * (0.35 - k * 0.1)).astype(np.uint8)
                    im.alpha_composite(Image.fromarray(a, "RGBA"))
            figure(im, P)
            d = ImageDraw.Draw(im, "RGBA")
            if name == "atk_side":
                if c == 1:
                    swing_arc(im, [4, 4, 30, 30], 300, 60, GOLD, 2)
                elif c == 2:
                    swing_arc(im, [6, 6, 28, 28], 320, 50, (255, 236, 180, 120), 1)
                else:
                    d.line([(CX + 4, 15), (CX + 9, 14)], fill=(255, 255, 255, 140), width=1)
            if name == "atk_up":
                if c == 1:
                    swing_arc(im, [2, -6, 30, 26], 200, 340, GOLD, 2)
            if name == "atk_down":
                if c == 1:
                    swing_arc(im, [2, 16, 30, 40], 20, 160, GOLD, 2)
            if name == "wall":
                d.line([(CX + 9, 6), (CX + 9, 31)], fill=CLOAK2, width=1)
            if name == "fall":
                d.point([(CX - 9, 10), (CX + 10, 26)], fill=(127, 232, 216, 150))
            if name == "death":
                for k in range(c + 1):
                    d.point((4 + k * 4, 4 + (k * 5) % 14), fill=(255, 220, 150, max(40, 170 - k * 25)))
            sheet.paste(im, (c * CW, r * CH), im)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "player.png")
    sheet.save(path)
    print("->", path, sheet.size)

if __name__ == "__main__":
    main()
