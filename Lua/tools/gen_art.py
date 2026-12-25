#!/usr/bin/env python3
"""
Generador de arte pixel-art para "Lua y la Ultima Chispa".
Todo es procedural y determinista (sin dependencias externas de imagenes).
Estilo: siluetas petreas frias + acentos de luz calida.
"""
import math, random, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "sprites")
OUT = os.path.abspath(OUT)
os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- utilidades
def new(w, h, col=(0, 0, 0, 0)):
    return Image.new("RGBA", (w, h), col)

def rgb(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def shade(c, f):
    return (max(0, min(255, int(c[0] * f))), max(0, min(255, int(c[1] * f))),
            max(0, min(255, int(c[2] * f))), c[3] if len(c) > 3 else 255)

def rect(d, x, y, w, h, c):
    if w <= 0 or h <= 0:
        return
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

def glow(img, cx, cy, r, col, strength=1.0):
    """halo radial suave con composicion alfa correcta (over)"""
    W, H = img.size
    a = np.asarray(img).astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    g = np.clip(1.0 - d / max(float(r), 1.0), 0.0, 1.0) ** 2.2 * strength * 0.60
    src = np.array(col[:3], dtype=np.float32) / 255.0
    srcA = g[..., None].astype(np.float32)
    rgb = a[..., :3] * (1 - srcA) + src * srcA
    alpha = a[..., 3:] * (1 - srcA) + srcA
    out = np.concatenate([rgb, alpha], axis=2)
    img.paste(Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), 'RGBA'))

def noise_dither(d, x, y, w, h, base, alt, prob, rnd):
    for j in range(h):
        for i in range(w):
            if rnd.random() < prob:
                d.point((x + i, y + j), fill=alt)

def save(img, name):
    p = os.path.join(OUT, name)
    img.save(p)
    print("  ->", os.path.basename(p), img.size)

# ---------------------------------------------------------------- paletas
INK      = rgb("#0b0e1a")
SKY_DARK = rgb("#0d1122")

PAL = {
    "cuna": dict(
        base=rgb("#39446b"), body=rgb("#2c3557"), rim=rgb("#5c6d9e"),
        accent=rgb("#7d8a5e"), accent2=rgb("#a8b077"), deep=rgb("#161b2e"),
        sky_top=rgb("#0e1226"), sky_bot=rgb("#2b2a44"), far=rgb("#1b2138"),
        mid=rgb("#232b48"), near=rgb("#2b3354"), fog=rgb("#39405f"),
    ),
    "jardin": dict(
        base=rgb("#2b514a"), body=rgb("#20403a"), rim=rgb("#4f8a77"),
        accent=rgb("#5fa86b"), accent2=rgb("#8fd18a"), deep=rgb("#0f1f1f"),
        sky_top=rgb("#0a1a22"), sky_bot=rgb("#1d4640"), far=rgb("#123029"),
        mid=rgb("#173d34"), near=rgb("#1c4a3f"), fog=rgb("#2c6b62"),
    ),
    "sal": dict(
        base=rgb("#7f90aa"), body=rgb("#6a7a95"), rim=rgb("#cfdcec"),
        accent=rgb("#e6eefa"), accent2=rgb("#ffffff"), deep=rgb("#2c3547"),
        sky_top=rgb("#141b29"), sky_bot=rgb("#3b4a63"), far=rgb("#26303f"),
        mid=rgb("#2f3b4e"), near=rgb("#3a4860"), fog=rgb("#6e8098"),
    ),
    "corazon": dict(
        base=rgb("#4d2e3c"), body=rgb("#3a2430"), rim=rgb("#8d5262"),
        accent=rgb("#c25a52"), accent2=rgb("#ff8a6b"), deep=rgb("#150b12"),
        sky_top=rgb("#12060c"), sky_bot=rgb("#3a1420"), far=rgb("#220d16"),
        mid=rgb("#2c1019"), near=rgb("#38141f"), fog=rgb("#5c2430"),
    ),
}

GOLD  = rgb("#ffd479"); GOLD2 = rgb("#ffab40"); GOLD3 = rgb("#d67c2d")
WHITE = rgb("#f4f7ff"); EMBER = rgb("#ff6b5e"); CYAN = rgb("#7fe8d8")
SKIN  = rgb("#f7e3c6"); CLOAK = rgb("#39466f"); CLOAK2 = rgb("#55689b")

# ---------------------------------------------------------------- tilesets
def make_tileset(zone):
    """Atlas 4x4 de tiles 16x16. bit0=arriba libre, bit1=derecha, bit2=abajo, bit3=izquierda"""
    p = PAL[zone]
    rnd = random.Random(hash(zone) & 0xffff)
    atlas = new(64, 64)
    for m in range(16):
        tx, ty = (m % 4) * 16, (m // 4) * 16
        t = new(16, 16)
        d = ImageDraw.Draw(t)
        rect(d, 0, 0, 16, 16, p["base"])
        # variacion interna
        noise_dither(d, 0, 0, 16, 16, p["base"], p["body"], 0.30, rnd)
        noise_dither(d, 0, 0, 16, 16, p["base"], p["rim"], 0.05, rnd)
        # grietas
        if m % 3 == 0:
            cx = rnd.randint(3, 12)
            for k in range(rnd.randint(2, 5)):
                d.point((cx + (k % 2), 2 + k * 2), fill=p["body"])
        up, right, down, left = m & 1, m & 2, m & 4, m & 8
        # borde oscuro exterior
        if up:   rect(d, 0, 0, 16, 1, shade(p["body"], 0.55))
        if down: rect(d, 0, 15, 16, 1, shade(p["deep"], 0.9))
        if left: rect(d, 0, 0, 1, 16, shade(p["body"], 0.6))
        if right: rect(d, 15, 0, 1, 16, shade(p["deep"], 0.9))
        # borde iluminado interior
        if up:    rect(d, 0, 1, 16, 1, p["rim"])
        if left:  rect(d, 1, 0, 1, 16, shade(p["rim"], 0.92))
        if right: rect(d, 14, 0, 1, 16, shade(p["rim"], 0.75))
        # capa de acento (musgo / sal / ceniza) en superficies superiores
        if up:
            for i in range(16):
                h = rnd.choice([2, 2, 3, 3, 4])
                rect(d, i, 0, 1, h, p["accent"] if rnd.random() > 0.35 else p["accent2"])
            rect(d, 0, 0, 16, 1, p["accent2"])
            if zone == "jardin":
                # hierbecillas colgando
                for i in range(0, 16, 3):
                    rect(d, i + rnd.randint(0, 1), 4, 1, rnd.randint(2, 4), p["accent"])
            if zone == "sal":
                for i in range(2):
                    cx = rnd.randint(2, 13)
                    rect(d, cx, 0, 1, rnd.randint(3, 6), p["accent2"])
        if down:
            rect(d, 0, 14, 16, 1, shade(p["rim"], 0.6))
        atlas.paste(t, (tx, ty))
    save(atlas, "tiles_%s.png" % zone)

def make_tile_bg(zone):
    """Tile decorativo de fondo (interior de paredes), 16x16"""
    p = PAL[zone]
    rnd = random.Random(7)
    t = new(16, 16)
    d = ImageDraw.Draw(t)
    rect(d, 0, 0, 16, 16, shade(p["body"], 0.80))
    noise_dither(d, 0, 0, 16, 16, shade(p["body"], 0.80), shade(p["body"], 0.95), 0.2, rnd)
    for _ in range(3):
        x, y = rnd.randint(0, 14), rnd.randint(0, 14)
        rect(d, x, y, rnd.randint(2, 4), 1, shade(p["body"], 0.6))
    save(t, "tilebg_%s.png" % zone)

# ---------------------------------------------------------------- fondos
def make_bg(zone):
    p = PAL[zone]
    W, H = 512, 216
    for layer in range(3):
        im = new(W, H)
        d = ImageDraw.Draw(im, "RGBA")
        if layer == 0:
            for y in range(H):
                f = y / (H - 1)
                c = [int(p["sky_top"][i] * (1 - f) + p["sky_bot"][i] * f) for i in range(3)]
                rect(d, 0, y, W, 1, (c[0], c[1], c[2], 255))
            rnd = random.Random(11)
            for _ in range(120):
                x, y = rnd.randint(0, W - 1), rnd.randint(0, int(H * 0.65))
                a = rnd.randint(50, 170)
                rect(d, x, y, 1, 1, (255, 245, 220, a))
        elif layer == 1:
            rnd = random.Random(hash(zone) % 999)
            base = p["far"]
            for i in range(12):
                x = i * 48 + rnd.randint(-8, 8)
                w = rnd.randint(22, 44)
                h = rnd.randint(50, 120)
                top = H - h
                if zone in ("cuna", "corazon"):
                    d.polygon([(x, H), (x + w // 2, top), (x + w, H)], fill=base)
                elif zone == "jardin":
                    tw = rnd.randint(3, 6)
                    rect(d, x + w // 2, top, tw, h, base)
                    d.ellipse([x + w // 2 - rnd.randint(8, 16), top - 12,
                               x + w // 2 + rnd.randint(8, 16), top + 6], fill=base)
                else:
                    d.polygon([(x, H), (x + w // 2, top), (x + w // 2 + 4, H)], fill=base)
        else:
            rnd = random.Random(hash(zone) % 321)
            base = p["near"]
            for i in range(10):
                x = i * 60 + rnd.randint(-10, 10)
                w = rnd.randint(30, 60)
                h = rnd.randint(30, 80)
                top = H - h
                if zone == "jardin":
                    d.ellipse([x, top, x + w, top + h], fill=base)
                    rect(d, x + w // 2 - 2, top + h // 2, 4, h, base)
                else:
                    d.polygon([(x, H), (x + w // 2, top), (x + w, H)], fill=base)
            # niebla
            for y in range(H - 40, H):
                a = int(60 * (y - (H - 40)) / 40)
                rect(d, 0, y, W, 1, (p["fog"][0], p["fog"][1], p["fog"][2], a))
        # desplazamiento horizontal perfecto: no hace falta, se repite con mirror
        save(im, "bg_%s_%d.png" % (zone, layer))

# ---------------------------------------------------------------- personajes
def _o(d, x, y, w, h, col, oc=INK):
    """rect con contorno de 1px"""
    rect(d, x - 1, y - 1, w + 2, h + 2, oc)
    rect(d, x, y, w, h, col)


def draw_cloak_figure(im, ox, oy, bob, leg, lantern_dy, cloak, cloak2, skin,
                      eyes_col, lantern_on, scarf=0, focus=0, hurt=False):
    """Lua: figura encapuchada de ~11x20 px con farol, centrada en ox+12"""
    d = ImageDraw.Draw(im, "RGBA")
    cx = ox + 12
    top = oy + 4 + bob
    dark = shade(cloak, 0.55)
    # bufanda (detras, a la izquierda)
    for i in range(3):
        rect(d, cx - 6 - scarf - i, top + 6 + i, 3, 1, cloak2)
        rect(d, cx - 6 - scarf - i, top + 7 + i, 3, 1, dark)
    # piernas
    for sgn, lx in ((1, -3), (-1, 1)):
        lx2 = lx + (leg * sgn if leg else 0)
        _o(d, cx + lx2, oy + 17, 2, 3, shade(cloak, 0.8), oc=INK)
        rect(d, cx + lx2 - 1, oy + 20, 4, 1, INK)
    # cuerpo: capa que se abre
    _o(d, cx - 4, top + 8, 8, 6, cloak)
    _o(d, cx - 5, top + 13, 10, 5, cloak)
    rect(d, cx - 5, top + 13, 10, 1, cloak2)
    rect(d, cx - 2, top + 9, 1, 8, dark)
    rect(d, cx + 2, top + 9, 1, 8, dark)
    # capucha
    rect(d, cx - 4, top + 1, 8, 2, INK)
    _o(d, cx - 3, top + 1, 6, 3, cloak2, oc=INK)
    _o(d, cx - 4, top + 3, 8, 5, cloak, oc=INK)
    rect(d, cx - 4, top + 3, 8, 1, cloak2)
    # cara
    rect(d, cx - 2, top + 4, 4, 3, skin)
    rect(d, cx - 2, top + 4, 4, 1, shade(skin, 0.86))
    # ojos
    ec = eyes_col if not focus else WHITE
    rect(d, cx - 2, top + 5, 1, 1, ec)
    rect(d, cx + 1, top + 5, 1, 1, ec)
    if hurt:
        rect(d, cx - 2, top + 4, 4, 3, EMBER)
    # brazo + farol (derecha)
    lx = cx + 4
    ly = top + 10 + lantern_dy
    rect(d, lx - 1, top + 9, 2, 2, cloak2)
    rect(d, lx, ly, 1, 2, GOLD3)
    _o(d, lx - 2, ly + 2, 5, 6, GOLD3, oc=INK)
    core = GOLD if lantern_on else shade(GOLD3, 0.55)
    rect(d, lx - 1, ly + 3, 3, 4, core)
    rect(d, lx - 1, ly + 3, 3, 1, shade(core, 1.25))
    if lantern_on:
        glow(im, lx, ly + 5, 13, (255, 214, 130), 1.0)
        rect(d, lx - 1, ly + 4, 2, 2, (255, 250, 226, 255))
    if focus:
        glow(im, cx, oy + 13, 15, (255, 226, 170), 0.6)


def make_player():
    CW, CH = 24, 24
    cols = 6
    rows = ["idle", "run", "jump", "fall", "wall", "dash", "atk_side", "atk_up",
            "atk_down", "hurt", "focus", "death"]
    sheet = new(CW * cols, CH * len(rows))
    def put(row, idx, img):
        sheet.paste(img, (idx * CW, row * CH))

    # idle: 4 frames
    for i in range(4):
        im = new(CW, CH)
        draw_cloak_figure(im, 0, 0, bob=[0, 0, 1, 0][i], leg=0,
                          lantern_dy=[0, 1, 1, 0][i], cloak=CLOAK, cloak2=CLOAK2, skin=SKIN,
                          eyes_col=INK, lantern_on=True, scarf=[0, 1, 2, 1][i])
        put(0, i, im)
    # run: 6 frames
    for i in range(6):
        im = new(CW, CH)
        leg = [1, 2, 1, -1, -2, -1][i]
        draw_cloak_figure(im, 0, 0, bob=[0, 1, 0, 0, 1, 0][i], leg=leg,
                          lantern_dy=[1, 2, 1, 1, 2, 1][i], cloak=CLOAK, cloak2=CLOAK2,
                          skin=SKIN, eyes_col=INK, lantern_on=True, scarf=[1, 2, 3, 2, 3, 2][i])
        put(1, i, im)
    # jump
    im = new(CW, CH)
    draw_cloak_figure(im, 0, 0, bob=-1, leg=-1, lantern_dy=-1, cloak=CLOAK, cloak2=CLOAK2,
                      skin=SKIN, eyes_col=INK, lantern_on=True, scarf=3)
    put(2, 0, im)
    # fall
    im = new(CW, CH)
    draw_cloak_figure(im, 0, 0, bob=1, leg=1, lantern_dy=2, cloak=CLOAK, cloak2=CLOAK2,
                      skin=SKIN, eyes_col=INK, lantern_on=True, scarf=4)
    put(3, 0, im)
    # wall slide
    im = new(CW, CH)
    draw_cloak_figure(im, 0, 0, bob=1, leg=0, lantern_dy=1, cloak=CLOAK, cloak2=CLOAK2,
                      skin=SKIN, eyes_col=INK, lantern_on=True, scarf=0)
    d = ImageDraw.Draw(im, "RGBA")
    rect(d, 1, 4, 1, 12, CLOAK2)
    put(4, 0, im)
    # dash: 2 frames (estela)
    for i in range(2):
        im = new(CW, CH)
        draw_cloak_figure(im, -2, 0, bob=0, leg=2, lantern_dy=0, cloak=CLOAK, cloak2=CLOAK2,
                          skin=SKIN, eyes_col=INK, lantern_on=True, scarf=5)
        d = ImageDraw.Draw(im, "RGBA")
        for k in range(3):
            rect(d, 16 + k * 2, 8 + k, 3, 1, (127, 232, 216, 120 - k * 35))
        put(5, i, im)
    # ataque lateral: 3 frames
    for i in range(3):
        im = new(CW, CH)
        draw_cloak_figure(im, 0, 0, bob=0, leg=1 if i else 0, lantern_dy=1, cloak=CLOAK,
                          cloak2=CLOAK2, skin=SKIN, eyes_col=INK, lantern_on=True, scarf=2)
        d = ImageDraw.Draw(im, "RGBA")
        if i == 0:
            rect(d, 17, 8, 4, 1, WHITE)
        elif i == 1:
            d.arc([2, -2, 30, 26], 296, 64, fill=GOLD, width=3)
            d.arc([4, 0, 28, 24], 300, 60, fill=(255, 255, 255, 150), width=1)
        else:
            d.arc([6, 2, 26, 22], 310, 50, fill=(255, 236, 180, 110), width=2)
        put(6, i, im)
    # ataque arriba
    for i in range(2):
        im = new(CW, CH)
        draw_cloak_figure(im, 0, 0, bob=0, leg=0, lantern_dy=1, cloak=CLOAK, cloak2=CLOAK2,
                          skin=SKIN, eyes_col=INK, lantern_on=True, scarf=1)
        d = ImageDraw.Draw(im, "RGBA")
        if i:
            d.arc([2, -18, 26, 10], 190, 350, fill=GOLD, width=3)
        put(7, i, im)
    # ataque abajo
    for i in range(2):
        im = new(CW, CH)
        draw_cloak_figure(im, 0, 0, bob=0, leg=1, lantern_dy=1, cloak=CLOAK, cloak2=CLOAK2,
                          skin=SKIN, eyes_col=INK, lantern_on=True, scarf=1)
        d = ImageDraw.Draw(im, "RGBA")
        if i:
            d.arc([-2, 14, 22, 40], 10, 170, fill=GOLD, width=3)
        put(8, i, im)
    # hurt
    im = new(CW, CH)
    draw_cloak_figure(im, 0, 0, bob=1, leg=2, lantern_dy=2, cloak=CLOAK, cloak2=CLOAK2,
                      skin=SKIN, eyes_col=INK, lantern_on=True, scarf=3, hurt=True)
    put(9, 0, im)
    # focus (canalizando): 4 frames
    for i in range(4):
        im = new(CW, CH)
        draw_cloak_figure(im, 0, 0, bob=[0, 0, 1, 0][i], leg=0, lantern_dy=4, cloak=CLOAK,
                          cloak2=CLOAK2, skin=SKIN, eyes_col=WHITE, lantern_on=True,
                          scarf=1, focus=1)
        glow(im, 12, 14, 9 + i * 2, (255, 226, 170), 0.55)
        put(10, i, im)
    # death: 6 frames
    for i in range(6):
        im = new(CW, CH)
        draw_cloak_figure(im, 0, i, bob=0, leg=1, lantern_dy=3, cloak=CLOAK, cloak2=CLOAK2,
                          skin=SKIN, eyes_col=INK, lantern_on=(i < 3), scarf=2)
        d = ImageDraw.Draw(im, "RGBA")
        for k in range(i + 2):
            a = 160 - k * 22
            rect(d, 4 + k * 3, 2 + (k * 2) % 8, 1, 1, (255, 220, 150, max(20, a)))
        put(11, i, im)
    save(sheet, "player.png")

# ---------------------------------------------------------------- enemigos
def make_enemies():
    # Cascaron (escarabajo caminante) 4 frames + hurt : celda 20x16
    CW, CH = 20, 16
    sheet = new(CW * 5, CH)
    for i in range(5):
        im = new(CW, CH)
        d = ImageDraw.Draw(im, "RGBA")
        bob = [0, 1, 0, 0, 0][i]
        body = (44, 52, 74, 255) if i < 4 else (150, 60, 60, 255)
        rect(d, 3, 5 + bob, 12, 7, body)
        rect(d, 3, 5 + bob, 12, 2, shade(body, 1.5))
        rect(d, 2, 7 + bob, 2, 4, shade(body, 0.8))
        # patas
        for k in range(3):
            off = [0, 1, 0, -1, 0][i]
            rect(d, 5 + k * 4, 12 + bob, 1, 2 + off, INK)
        # ojos
        rect(d, 13, 7 + bob, 2, 1, EMBER)
        glow(im, 14, 7 + bob, 5, (255, 120, 90), 0.6)
        # pinzas
        rect(d, 14, 9 + bob, 2, 1, shade(body, 1.3))
        sheet.paste(im, (i * CW, 0))
    save(sheet, "enemy_walker.png")

    # Polilla (voladora) celda 20x16, 4 frames
    sheet = new(CW * 4, CH)
    for i in range(4):
        im = new(CW, CH)
        d = ImageDraw.Draw(im, "RGBA")
        w = [4, 6, 4, 2][i]
        rect(d, 9 - w, 5, w * 2, 4, (58, 70, 104, 255))
        rect(d, 9 - w, 5, w * 2, 1, (96, 116, 160, 255))
        rect(d, 8, 6, 3, 6, (34, 41, 62, 255))
        rect(d, 9, 9, 1, 2, EMBER)
        glow(im, 9, 10, 5, (255, 120, 90), 0.55)
        rect(d, 8, 4, 1, 2, (150, 170, 210, 255))
        sheet.paste(im, (i * CW, 0))
    save(sheet, "enemy_flyer.png")

    # Espina (torreta que dispara) celda 20x20, 3 frames
    sheet = new(CW * 3, 20)
    for i in range(3):
        im = new(CW, 20)
        d = ImageDraw.Draw(im, "RGBA")
        rect(d, 5, 8, 10, 11, (52, 60, 84, 255))
        rect(d, 5, 8, 10, 2, (88, 102, 136, 255))
        d.polygon([(5, 8), (9, 2), (12, 2), (15, 8)], fill=(66, 76, 104, 255))
        rect(d, 9, 5, 3, 3, EMBER if i > 0 else (120, 60, 60, 255))
        if i > 0:
            glow(im, 10, 6, 7, (255, 140, 90), 0.8)
        sheet.paste(im, (i * 20, 0))
    save(sheet, "enemy_spitter.png")

    # Guardian (miniboss) celda 32x32, 6 frames
    CW, CH = 32, 32
    sheet = new(CW * 6, CH)
    for i in range(6):
        im = new(CW, CH)
        d = ImageDraw.Draw(im, "RGBA")
        bob = [0, 1, 0, -1, 0, 2][i]
        body = (48, 56, 80, 255)
        # torso grande
        rect(d, 8, 8 + bob, 16, 16, body)
        rect(d, 8, 8 + bob, 16, 2, (86, 100, 134, 255))
        # hombros
        rect(d, 4, 10 + bob, 4, 8, shade(body, 0.85))
        rect(d, 24, 10 + bob, 4, 8, shade(body, 0.85))
        # cabeza
        rect(d, 12, 2 + bob, 8, 7, (40, 48, 70, 255))
        rect(d, 13, 5 + bob, 2, 2, EMBER); rect(d, 17, 5 + bob, 2, 2, EMBER)
        glow(im, 16, 6 + bob, 8, (255, 110, 80), 0.55)
        # piernas
        rect(d, 10, 24, 3, 6, shade(body, 0.7))
        rect(d, 19, 24, 3, 6, shade(body, 0.7))
        rect(d, 9, 29, 5, 2, INK); rect(d, 18, 29, 5, 2, INK)
        # grietas luminosas
        for k in range(3):
            rect(d, 12 + k * 4, 12 + bob + k, 1, 3, (120, 90, 80, 255))
        if i >= 4:
            rect(d, 8, 8 + bob, 16, 16, (90, 60, 60, 255))
        sheet.paste(im, (i * CW, 0))
    save(sheet, "enemy_guardian.png")

    # JEFE: Corazon de Ceniza, celda 64x64, 6 frames
    CW = CH = 64
    sheet = new(CW * 6, CH)
    for i in range(6):
        im = new(CW, CH)
        d = ImageDraw.Draw(im, "RGBA")
        pulse = [0, 1, 2, 1, 0, -1][i]
        stone = (52, 34, 42, 255)
        heat = (120 + i * 10, 46, 48, 255)
        # masa del corazon
        d.ellipse([10 - pulse, 14 - pulse, 54 + pulse, 58 + pulse], fill=stone)
        d.ellipse([16, 20, 30, 40], fill=(66, 42, 50, 255))
        d.ellipse([34, 20, 48, 40], fill=(66, 42, 50, 255))
        # grietas incandescentes
        for k in range(7):
            x = 18 + k * 4
            rect(d, x, 30 + (k % 3) * 6, 2, 4 + (k % 2) * 4, heat)
        # nucleo
        glow(im, 32, 36, 22 + i, (255, 120, 80), 0.5)
        d2 = ImageDraw.Draw(im, "RGBA")
        rect(d2, 29, 33, 6, 6, (255, 200, 140, 255))
        rect(d2, 30, 31 + (i % 2), 4, 4, (255, 246, 220, 255))
        # ojos
        rect(d2, 22, 30, 4, 2, (255, 230, 180, 255))
        rect(d2, 38, 30, 4, 2, (255, 230, 180, 255))
        # raices / cadenas
        for k in range(4):
            rect(d2, 6 + k * 2, 44 + k * 3, 3, 2, (40, 26, 32, 255))
            rect(d2, 55 - k * 2, 44 + k * 3, 3, 2, (40, 26, 32, 255))
        sheet.paste(im, (i * CW, 0))
    save(sheet, "boss_heart.png")

# ---------------------------------------------------------------- props
def make_props():
    # Farol / banco (checkpoint) 24x32, 3 frames
    sheet = new(24 * 3, 32)
    for i in range(3):
        im = new(24, 32)
        d = ImageDraw.Draw(im, "RGBA")
        rect(d, 8, 10, 2, 18, GOLD3)          # poste
        rect(d, 5, 28, 8, 2, shade(GOLD3, 0.7))
        rect(d, 5, 8, 8, 2, GOLD3)            # base del farol
        rect(d, 6, 3, 6, 5, GOLD3)
        lit = 190 if i == 1 else 255
        rect(d, 7, 4, 4, 3, (255, 246, 214, lit))
        if i > 0:
            glow(im, 9, 6, 14 + i * 3, (255, 210, 130), 0.9)
            d2 = ImageDraw.Draw(im, "RGBA")
            rect(d2, 7, 4, 4, 3, (255, 250, 230, 255))
        # cadena / decoracion
        rect(d, 4, 14, 2, 1, shade(GOLD3, 0.6))
        rect(d, 12, 20, 2, 1, shade(GOLD3, 0.6))
        sheet.paste(im, (i * 24, 0))
    save(sheet, "bench.png")

    # Tablilla / cartel 16x20
    im = new(16, 20)
    d = ImageDraw.Draw(im, "RGBA")
    rect(d, 6, 12, 3, 7, (70, 62, 58, 255))
    rect(d, 2, 3, 12, 10, (96, 86, 78, 255))
    rect(d, 2, 3, 12, 1, (140, 128, 116, 255))
    for k in range(3):
        rect(d, 4, 6 + k * 2, 8 - k, 1, (54, 48, 44, 255))
    save(im, "tablet.png")

    # Vasija rompible 12x14, 2 frames (entera / rota)
    sheet = new(24, 14)
    im = new(12, 14)
    d = ImageDraw.Draw(im, "RGBA")
    d.polygon([(3, 2), (9, 2), (11, 6), (9, 12), (3, 12), (1, 6)], fill=(92, 82, 92, 255))
    rect(d, 3, 2, 6, 1, (128, 116, 128, 255))
    rect(d, 5, 0, 2, 2, (110, 98, 108, 255))
    rect(d, 5, 6, 2, 2, (60, 52, 60, 255))
    sheet.paste(im, (0, 0))
    # rota
    im2 = new(12, 14)
    d = ImageDraw.Draw(im2, "RGBA")
    rect(d, 2, 10, 8, 2, (84, 74, 84, 255))
    rect(d, 3, 7, 2, 3, (96, 86, 96, 255))
    rect(d, 8, 8, 2, 2, (96, 86, 96, 255))
    sheet.paste(im2, (12, 0))
    save(sheet, "vase.png")

    # Mota (moneda) 8x8, 4 frames
    sheet = new(32, 8)
    for i in range(4):
        im = new(8, 8)
        d = ImageDraw.Draw(im, "RGBA")
        w = [2, 3, 4, 3][i]
        rect(d, 4 - w // 2, 3, w, 3, GOLD)
        rect(d, 4 - w // 2, 3, w, 1, (255, 246, 214, 255))
        glow(im, 4, 4, 6, (255, 214, 130), 0.9)
        sheet.paste(im, (i * 8, 0))
    save(sheet, "mota.png")

    # Recuerdo (fragmento de lore) 16x16, 4 frames
    sheet = new(64, 16)
    for i in range(4):
        im = new(16, 16)
        d = ImageDraw.Draw(im, "RGBA")
        d.polygon([(8, 1 + i % 2), (13, 6), (8, 15 - i % 2), (3, 6)], fill=(150, 200, 255, 255))
        d.polygon([(8, 4), (11, 7), (8, 12), (5, 7)], fill=(230, 245, 255, 255))
        glow(im, 8, 8, 11, (150, 210, 255), 0.9)
        sheet.paste(im, (i * 16, 0))
    save(sheet, "memory.png")

    # Ala de polvo (upgrade) 16x16
    im = new(16, 16)
    d = ImageDraw.Draw(im, "RGBA")
    d.polygon([(8, 6), (1, 2), (2, 9), (8, 10)], fill=(200, 220, 255, 255))
    d.polygon([(8, 6), (15, 2), (14, 9), (8, 10)], fill=(200, 220, 255, 255))
    rect(d, 7, 6, 2, 8, (240, 250, 255, 255))
    glow(im, 8, 8, 11, (170, 200, 255), 0.9)
    save(im, "upgrade_wings.png")

    # Paso de bruma (dash) 16x16
    im = new(16, 16)
    d = ImageDraw.Draw(im, "RGBA")
    for k in range(3):
        rect(d, 1 + k * 2, 4 + k * 3, 10 - k * 3, 1, (127, 232, 216, 220 - k * 50))
    rect(d, 9, 3, 5, 10, (200, 255, 248, 255))
    glow(im, 11, 8, 11, (127, 232, 216), 0.9)
    save(im, "upgrade_dash.png")

    # Corazon / mascara de vida 12x12
    def heart(col, inner):
        im = new(12, 12)
        d = ImageDraw.Draw(im, "RGBA")
        d.ellipse([1, 2, 6, 7], fill=col); d.ellipse([5, 2, 10, 7], fill=col)
        d.polygon([(1, 5), (10, 5), (6, 11)], fill=col)
        d.ellipse([3, 4, 5, 6], fill=inner)
        return im
    sheet = new(24, 12)
    sheet.paste(heart((255, 236, 214, 255), (255, 255, 255, 255)), (0, 0))
    sheet.paste(heart((70, 62, 78, 255), (40, 34, 46, 255)), (12, 0))
    save(sheet, "mask.png")

    # Orbe de alma 20x20 marco
    im = new(20, 20)
    d = ImageDraw.Draw(im, "RGBA")
    d.ellipse([1, 1, 18, 18], outline=(120, 132, 168, 255), width=2)
    d.ellipse([3, 3, 16, 16], fill=(18, 22, 36, 255))
    save(im, "soul_orb.png")

    # Particula suave 8x8
    im = new(8, 8)
    d = ImageDraw.Draw(im, "RGBA")
    for r in range(4, 0, -1):
        d.ellipse([4 - r, 4 - r, 3 + r, 3 + r], fill=(255, 255, 255, int(200 / r)))
    save(im, "particle.png")

    # Proyectil (destello) 12x8
    sheet = new(24, 8)
    for i in range(2):
        im = new(12, 8)
        d = ImageDraw.Draw(im, "RGBA")
        d.ellipse([1 + i, 1, 9 + i, 7], fill=(255, 236, 190, 255))
        d.ellipse([3 + i, 2, 8 + i, 6], fill=(255, 255, 255, 255))
        glow(im, 6, 4, 6, (255, 210, 140), 0.9)
        sheet.paste(im, (i * 12, 0))
    save(sheet, "projectile.png")

    # Espina / pincho 16x16
    im = new(16, 16)
    d = ImageDraw.Draw(im, "RGBA")
    for k in range(4):
        d.polygon([(k * 4, 16), (k * 4 + 2, 4), (k * 4 + 4, 16)], fill=(150, 158, 180, 255))
        d.polygon([(k * 4 + 1, 16), (k * 4 + 2, 7), (k * 4 + 3, 16)], fill=(206, 214, 232, 255))
    save(im, "spike.png")

    # Puerta / verja 16x32
    im = new(16, 32)
    d = ImageDraw.Draw(im, "RGBA")
    for k in range(4):
        rect(d, 1 + k * 4, 0, 2, 32, (72, 78, 100, 255))
        rect(d, 1 + k * 4, 0, 1, 32, (104, 112, 140, 255))
    rect(d, 0, 4, 16, 2, (72, 78, 100, 255))
    rect(d, 0, 24, 16, 2, (72, 78, 100, 255))
    save(im, "gate.png")

    # Muro falso / secreto (identico a roca pero con marca) 16x16
    im = new(16, 16)
    d = ImageDraw.Draw(im, "RGBA")
    rect(d, 0, 0, 16, 16, (43, 51, 80, 255))
    noise_dither(d, 0, 0, 16, 16, (43, 51, 80, 255), (35, 42, 68, 255), 0.3, random.Random(3))
    for k in range(4):
        rect(d, 4 + k, 6 + k, 1, 1, (58, 68, 104, 255))
    save(im, "secret_wall.png")

# ---------------------------------------------------------------- retratos
def make_portraits():
    def frame():
        im = new(40, 40)
        d = ImageDraw.Draw(im, "RGBA")
        d.rectangle([0, 0, 39, 39], fill=(16, 20, 34, 255), outline=(90, 102, 136, 255), width=2)
        return im, d

    # Lua
    im, d = frame()
    draw_cloak_figure(im, 2, 6, bob=0, leg=0, lantern_dy=0, cloak=CLOAK, cloak2=CLOAK2,
                      skin=SKIN, eyes_col=INK, lantern_on=True)
    save(im, "portrait_lua.png")

    # Cenizo (viejo farolero, barba, ojos cansados)
    im, d = frame()
    rect(d, 10, 12, 20, 22, (58, 52, 60, 255))       # capa
    rect(d, 12, 8, 16, 14, (66, 58, 66, 255))        # cabeza
    rect(d, 14, 12, 12, 6, (222, 198, 172, 255))     # cara
    rect(d, 15, 14, 2, 2, (30, 24, 30, 255)); rect(d, 23, 14, 2, 2, (30, 24, 30, 255))
    rect(d, 14, 18, 12, 4, (200, 200, 205, 255))     # barba
    rect(d, 8, 6, 4, 8, GOLD3)                        # farol al hombro
    glow(im, 10, 10, 9, (255, 210, 140), 0.8)
    save(im, "portrait_cenizo.png")

    # Liria (polilla cantora, alas claras)
    im, d = frame()
    d.polygon([(20, 30), (4, 10), (10, 34)], fill=(190, 214, 236, 200))
    d.polygon([(20, 30), (36, 10), (30, 34)], fill=(190, 214, 236, 200))
    rect(d, 16, 12, 8, 20, (74, 86, 120, 255))
    rect(d, 17, 9, 6, 6, (222, 210, 196, 255))
    rect(d, 18, 11, 1, 1, (20, 20, 30, 255)); rect(d, 21, 11, 1, 1, (20, 20, 30, 255))
    rect(d, 16, 6, 1, 4, (200, 220, 240, 255)); rect(d, 23, 6, 1, 4, (200, 220, 240, 255))
    glow(im, 20, 20, 14, (150, 200, 255), 0.4)
    save(im, "portrait_liria.png")

    # Brasa (caballero roto, yelmo roto, ascuas)
    im, d = frame()
    rect(d, 8, 16, 24, 20, (60, 56, 64, 255))        # armadura
    rect(d, 12, 8, 16, 12, (78, 72, 82, 255))        # yelmo
    rect(d, 14, 12, 12, 3, (14, 12, 18, 255))        # visor
    rect(d, 16, 13, 2, 2, (255, 130, 90, 255)); rect(d, 22, 13, 2, 2, (255, 130, 90, 255))
    glow(im, 20, 14, 12, (255, 120, 80), 0.5)
    for k in range(3):
        rect(d, 10 + k * 7, 20 + k, 3, 1, (40, 36, 44, 255))
    rect(d, 22, 6, 5, 3, (50, 46, 54, 255))          # cuerno roto
    save(im, "portrait_brasa.png")

    # El Corazon
    im, d = frame()
    d.ellipse([8, 10, 32, 34], fill=(52, 34, 42, 255))
    glow(im, 20, 22, 16, (255, 120, 80), 0.6)
    d = ImageDraw.Draw(im, "RGBA")
    rect(d, 18, 20, 4, 4, (255, 240, 210, 255))
    rect(d, 13, 17, 3, 2, (255, 220, 170, 255)); rect(d, 24, 17, 3, 2, (255, 220, 170, 255))
    save(im, "portrait_heart.png")

# ---------------------------------------------------------------- icono del juego
def make_icon():
    im = new(128, 128)
    d = ImageDraw.Draw(im, "RGBA")
    for y in range(128):
        f = y / 127
        c = [int(13 + 24 * f), int(16 + 20 * f), int(34 + 30 * f)]
        rect(d, 0, y, 128, 1, (c[0], c[1], c[2], 255))
    glow(im, 64, 74, 44, (255, 210, 130), 1.0)
    d = ImageDraw.Draw(im, "RGBA")
    rect(d, 56, 40, 16, 40, GOLD3)      # farol
    rect(d, 60, 46, 8, 24, (255, 246, 214, 255))
    rect(d, 52, 34, 24, 6, GOLD2)
    rect(d, 52, 80, 24, 6, GOLD2)
    save(im, "icon.png")


# ---------------------------------------------------------------- PNJ del mundo
def make_npcs():
    # Cenizo: viejo farolero encorvado, celda 24x32
    sheet = new(48, 32)
    for i in range(2):
        im = new(24, 32)
        d = ImageDraw.Draw(im, "RGBA")
        bob = i
        c1 = (74, 66, 74, 255); c2 = (104, 94, 100, 255)
        # manto
        rect(d, 5, 14 + bob, 14, 15, c1)
        rect(d, 5, 14 + bob, 14, 2, c2)
        rect(d, 3, 18 + bob, 18, 11, c1)
        rect(d, 3, 26 + bob, 18, 3, (52, 46, 52, 255))
        # cabeza y barba
        rect(d, 8, 6 + bob, 8, 8, (222, 198, 172, 255))
        rect(d, 8, 6 + bob, 8, 3, (150, 146, 150, 255))   # pelo cano
        rect(d, 9, 10 + bob, 6, 3, (210, 210, 214, 255))  # barba
        rect(d, 10, 9 + bob, 1, 1, (30, 24, 30, 255))
        rect(d, 13, 9 + bob, 1, 1, (30, 24, 30, 255))
        # farol
        rect(d, 19, 16 + bob, 1, 3, GOLD3)
        rect(d, 18, 19 + bob, 4, 6, GOLD3)
        rect(d, 19, 20 + bob, 2, 4, GOLD)
        glow(im, 19, 22 + bob, 12, (255, 214, 130), 0.9)
        ImageDraw.Draw(im, "RGBA").rectangle([19, 20 + bob, 20, 23 + bob], fill=(255, 248, 226, 255))
        sheet.paste(im, (i * 24, 0))
    save(sheet, "npc_cenizo.png")

    # Liria: polilla grande con alas plegadas, celda 24x24
    sheet = new(48, 24)
    for i in range(2):
        im = new(24, 24)
        d = ImageDraw.Draw(im, "RGBA")
        bob = i
        d.polygon([(12, 20), (2, 6 + bob), (8, 22)], fill=(206, 224, 244, 210))
        d.polygon([(12, 20), (22, 6 + bob), (16, 22)], fill=(206, 224, 244, 210))
        d.polygon([(12, 19), (5, 10 + bob), (9, 21)], fill=(232, 240, 252, 230))
        d.polygon([(12, 19), (19, 10 + bob), (15, 21)], fill=(232, 240, 252, 230))
        rect(d, 10, 10 + bob, 4, 11, (74, 86, 120, 255))
        rect(d, 10, 6 + bob, 4, 5, (222, 210, 196, 255))
        rect(d, 10, 5 + bob, 1, 3, (200, 220, 240, 255))
        rect(d, 13, 5 + bob, 1, 3, (200, 220, 240, 255))
        rect(d, 11, 8 + bob, 1, 1, (20, 20, 30, 255))
        glow(im, 12, 12, 13, (150, 200, 255), 0.5)
        sheet.paste(im, (i * 24, 0))
    save(sheet, "npc_liria.png")

    # Brasa: caballero arrodillado, celda 24x28
    sheet = new(48, 28)
    for i in range(2):
        im = new(24, 28)
        d = ImageDraw.Draw(im, "RGBA")
        bob = i
        armor = (78, 74, 84, 255); dark = (52, 48, 56, 255)
        rect(d, 5, 12 + bob, 14, 12, armor)
        rect(d, 5, 12 + bob, 14, 2, (104, 100, 112, 255))
        rect(d, 7, 4 + bob, 10, 9, (86, 82, 92, 255))
        rect(d, 8, 8 + bob, 8, 3, (14, 12, 18, 255))
        rect(d, 9, 9 + bob, 2, 1, (255, 130, 90, 255))
        rect(d, 13, 9 + bob, 2, 1, (255, 130, 90, 255))
        rect(d, 7, 2 + bob, 3, 3, (60, 56, 64, 255))
        rect(d, 4, 24, 16, 3, dark)
        rect(d, 16, 14 + bob, 3, 10, dark)  # espada clavada
        glow(im, 11, 10 + bob, 10, (255, 120, 80), 0.45)
        sheet.paste(im, (i * 24, 0))
    save(sheet, "npc_brasa.png")

if __name__ == "__main__":
    print("Tiles...")
    for z in PAL:
        make_tileset(z)
        make_tile_bg(z)
    print("Fondos...")
    for z in PAL:
        make_bg(z)
    print("Personajes...")
    make_player()
    make_enemies()
    print("Props...")
    make_props()
    make_portraits()
    make_npcs()
    make_icon()
    print("OK")


# ---------------------------------------------------------------- v2: nuevos personajes
def make_npcs_v2():
    # Polilla, mercader errante: capa violeta, sombrero de ala ancha y mochila con faroles
    sheet = new(48, 30)
    for i in range(2):
        im = new(24, 30)
        d = ImageDraw.Draw(im, "RGBA")
        bob = i
        cape = (92, 62, 120, 255); cape2 = (122, 84, 150, 255)
        rect(d, 5, 13 + bob, 14, 14, cape)
        rect(d, 5, 13 + bob, 14, 2, cape2)
        rect(d, 3, 19 + bob, 18, 9, cape)
        rect(d, 3, 26 + bob, 18, 3, (50, 34, 66, 255))
        rect(d, 7, 2 + bob, 10, 2, (60, 44, 40, 255))        # ala del sombrero
        rect(d, 8, 0 + bob, 8, 3, (74, 54, 48, 255))         # copa
        rect(d, 9, 6 + bob, 6, 5, (222, 198, 172, 255))      # cara
        rect(d, 10, 8 + bob, 1, 1, (30, 24, 30, 255))
        rect(d, 13, 8 + bob, 1, 1, (30, 24, 30, 255))
        rect(d, 4, 14 + bob, 5, 8, (120, 90, 56, 255))       # mochila
        rect(d, 5, 12 + bob, 3, 2, (150, 116, 72, 255))
        rect(d, 5, 17 + bob, 3, 2, (255, 214, 140, 255))     # farolillos
        glow(im, 6, 18 + bob, 7, (255, 200, 150), 0.7)
        d = ImageDraw.Draw(im, "RGBA")
        rect(d, 17, 17 + bob, 4, 2, (200, 170, 230, 255))    # pañuelo
        sheet.paste(im, (i * 24, 0))
    save(sheet, "npc_polilla.png")

    # Ferro, herrero: delantal de cuero, martillo y brasas de la fragua
    sheet = new(48, 30)
    for i in range(2):
        im = new(24, 30)
        d = ImageDraw.Draw(im, "RGBA")
        bob = i
        rect(d, 3, 12 + bob, 18, 16, (70, 58, 52, 255))      # torso
        rect(d, 5, 16 + bob, 14, 12, (112, 74, 52, 255))     # delantal
        rect(d, 5, 16 + bob, 14, 1, (150, 104, 70, 255))
        rect(d, 4, 26, 6, 4, (40, 34, 36, 255))
        rect(d, 14, 26, 6, 4, (40, 34, 36, 255))
        rect(d, 7, 4 + bob, 10, 9, (206, 170, 142, 255))     # cara
        rect(d, 6, 2 + bob, 12, 3, (60, 52, 50, 255))        # pelo oscuro
        rect(d, 8, 10 + bob, 8, 3, (92, 80, 76, 255))        # barba corta
        rect(d, 10, 7 + bob, 1, 1, (30, 24, 30, 255))
        rect(d, 13, 7 + bob, 1, 1, (30, 24, 30, 255))
        rect(d, 19, 12 + bob, 2, 10, (96, 70, 46, 255))      # mango martillo
        rect(d, 17, 8 + bob, 6, 4, (150, 150, 158, 255))     # cabeza martillo
        glow(im, 20, 20 + bob, 10, (255, 120, 60), 0.55)
        sheet.paste(im, (i * 24, 0))
    save(sheet, "npc_ferro.png")

    # Hilo, niño fantasma de la sal: pálido, translúcido, con farol apagado
    sheet = new(32, 24)
    for i in range(2):
        im = new(16, 24)
        d = ImageDraw.Draw(im, "RGBA")
        bob = i
        rect(d, 4, 10 + bob, 8, 10, (150, 176, 196, 170))    # túnica
        rect(d, 5, 5 + bob, 6, 6, (214, 228, 238, 200))      # cara
        rect(d, 4, 3 + bob, 8, 3, (110, 120, 140, 220))      # pelo
        rect(d, 6, 7 + bob, 1, 1, (40, 50, 70, 255))
        rect(d, 9, 7 + bob, 1, 1, (40, 50, 70, 255))
        rect(d, 11, 13 + bob, 2, 4, (120, 140, 160, 200))    # farol apagado
        glow(im, 8, 14 + bob, 6, (170, 210, 255), 0.25)
        sheet.paste(im, (i * 16, 0))
    save(sheet, "npc_hilo.png")


def make_portraits_v2():
    def frame():
        im = new(40, 40)
        d = ImageDraw.Draw(im, "RGBA")
        d.rectangle([0, 0, 39, 39], fill=(16, 20, 34, 255), outline=(90, 102, 136, 255), width=2)
        return im, d

    # Polilla
    im, d = frame()
    rect(d, 9, 14, 22, 22, (92, 62, 120, 255))
    rect(d, 12, 9, 16, 12, (222, 198, 172, 255))
    rect(d, 6, 4, 28, 3, (60, 44, 40, 255))
    rect(d, 12, 0, 16, 6, (74, 54, 48, 255))
    rect(d, 15, 13, 2, 2, (30, 24, 30, 255)); rect(d, 23, 13, 2, 2, (30, 24, 30, 255))
    rect(d, 25, 22, 6, 8, (120, 90, 56, 255))
    glow(im, 28, 26, 9, (255, 200, 150), 0.6)
    save(im, "portrait_polilla.png")

    # Ferro
    im, d = frame()
    rect(d, 8, 22, 24, 16, (70, 58, 52, 255))
    rect(d, 12, 24, 16, 14, (112, 74, 52, 255))
    rect(d, 12, 8, 16, 16, (206, 170, 142, 255))
    rect(d, 10, 4, 20, 6, (60, 52, 50, 255))
    rect(d, 15, 17, 3, 2, (30, 24, 30, 255)); rect(d, 22, 17, 3, 2, (30, 24, 30, 255))
    rect(d, 15, 21, 10, 3, (92, 80, 76, 255))
    glow(im, 30, 14, 10, (255, 120, 60), 0.55)
    save(im, "portrait_ferro.png")

    # Hilo
    im, d = frame()
    rect(d, 13, 22, 14, 14, (150, 176, 196, 170))
    rect(d, 14, 10, 12, 12, (214, 228, 238, 200))
    rect(d, 13, 7, 14, 5, (110, 120, 140, 220))
    rect(d, 16, 14, 2, 2, (40, 50, 70, 255)); rect(d, 22, 14, 2, 2, (40, 50, 70, 255))
    glow(im, 20, 20, 16, (170, 210, 255), 0.35)
    save(im, "portrait_hilo.png")


if __name__ == "__main__" and False:
    pass
