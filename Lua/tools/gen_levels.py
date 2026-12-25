#!/usr/bin/env python3
"""
Genera los niveles de "Lua y la Ultima Chispa" -> game/data/rooms.json
y una previsualizacion del diseno.

Leyenda:
  '#' roca   '=' plataforma atravesable   '^' pinchos   'X' muro falso   '.' vacio
  'B' farol  'T' tablilla  'v' vasija  'm' mota  'M' recuerdo
  'W' alas de polvo  'D' paso de bruma  'H' mascara extra
  'N' PNJ    'P' aparicion
  '1' cascaron  '2' polilla  '3' espina  '4' guardian  '5' jefe
"""
import json, os

OUT = os.environ.get("LUA_DATA_DIR") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "data"))
os.makedirs(OUT, exist_ok=True)

class Room:
    def __init__(self, rid, name, zone, w, h, subtitle="", music="", arena=False, npc=""):
        self.id, self.name, self.zone = rid, name, zone
        self.w, self.h = w, h
        self.grid = [["." for _ in range(w)] for _ in range(h)]
        self.subtitle, self.music, self.arena, self.npc = subtitle, music, arena, npc
        self.exits = []

    def solid(self, x, y, w, h):
        for j in range(y, min(y + h, self.h)):
            for i in range(x, min(x + w, self.w)):
                if 0 <= i < self.w and 0 <= j < self.h:
                    self.grid[j][i] = "#"
        return self

    def plat(self, x, y, w):
        for i in range(x, x + w):
            if 0 <= i < self.w and 0 <= y < self.h:
                self.grid[y][i] = "="
        return self

    def spike(self, x, y, w):
        for i in range(x, x + w):
            if 0 <= i < self.w and 0 <= y < self.h:
                self.grid[y][i] = "^"
        return self

    def clear(self, x, y, w, h):
        for j in range(y, y + h):
            for i in range(x, x + w):
                if 0 <= i < self.w and 0 <= j < self.h:
                    self.grid[j][i] = "."
        return self

    def put(self, x, y, ch):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.grid[y][x] = ch
        return self

    def pit(self, x, w, floor_row):
        """hondonada con pinchos: siempre queda suelo solido debajo"""
        self.solid(x, self.h - 1, w, 1)
        self.clear(x, floor_row, w, self.h - 1 - floor_row)
        self.spike(x, floor_row, w)
        return self

    def ceiling(self, base=2, amp=0.8, freq=0.55, seed=0):
        """Techo rocoso ondulado con estalactitas."""
        import math as _m
        for x in range(self.w):
            t = base + int(round(_m.sin(x * freq + seed) * amp + _m.sin(x * 0.21 + seed * 2) * amp * 0.6))
            t = max(1, t)
            self.solid(x, 0, 1, t)
            # estalactita ocasional
            if (x * 7 + seed * 13) % 11 == 0:
                self.solid(x, t, 1, 1 + ((x + seed) % 2))
        return self

    def frame(self, floor_top=None, ceiling=True, ceil_base=2, ceil_amp=1.0, ceil_seed=0):
        if ceiling:
            self.ceiling(ceil_base, ceil_amp, 0.55, ceil_seed)
        self.solid(0, 0, 1, self.h)
        self.solid(self.w - 1, 0, 1, self.h)
        if floor_top is not None:
            self.solid(0, floor_top, self.w, self.h - floor_top)
        return self

    def portal(self, side, r0, r1, target, open_hole=True):
        """Abre el hueco y registra la salida (siempre sincronizados)."""
        if not open_hole:
            self.exits.append({"side": side, "r0": r0, "r1": r1, "to": target})
            return self
        if side == "left":
            self.clear(0, r0, 1, r1 - r0 + 1)
        elif side == "right":
            self.clear(self.w - 1, r0, 1, r1 - r0 + 1)
        elif side == "up":
            self.clear(r0, 0, r1 - r0 + 1, 3)
        elif side == "down":
            self.clear(r0, self.h - 2, r1 - r0 + 1, 2)
        self.exits.append({"side": side, "r0": r0, "r1": r1, "to": target})
        return self

    def to_dict(self):
        rows = ["".join(r) for r in self.grid]
        w = max(len(r) for r in rows)
        rows = [r.ljust(w, ".") for r in rows]
        return {"id": self.id, "name": self.name, "zone": self.zone,
                "w": len(rows[0]), "h": len(rows), "subtitle": self.subtitle,
                "music": self.music, "arena": self.arena, "npc": self.npc,
                "exits": self.exits, "map": rows}

ROOMS = []

# =====================================================================
# ZONA 1 - CUNA DE CENIZA
# =====================================================================
r = Room("cuna_a", "Cuna de Ceniza", "cuna", 30, 14,
         subtitle="El mundo se detuvo hace nueve inviernos", music="music_cuna", npc="cenizo")
r.frame(floor_top=12, ceil_seed=3)
r.put(3, 11, "P")
r.put(6, 11, "B")
r.put(10, 11, "N")
r.plat(13, 9, 3)
r.plat(17, 7, 3)
r.plat(21, 9, 3)
r.plat(24, 6, 4)
r.put(14, 11, "T")
r.put(22, 11, "T")
r.put(18, 6, "m")
r.put(25, 5, "M")
r.put(12, 11, "v"); r.put(11, 11, "v")
r.put(27, 11, "1")
r.put(19, 11, "1")
r.portal("right", 10, 11, "cuna_b")
ROOMS.append(r)

r = Room("cuna_b", "El Patio Quieto", "cuna", 34, 14,
         subtitle="Los patios donde los ninos jugaban a no moverse", music="music_cuna")
r.frame(floor_top=12, ceil_seed=6)
r.portal("left", 10, 11, "cuna_a")
r.portal("right", 10, 11, "cuna_c")
r.pit(13, 3, 12)          # pozo con pinchos
r.npc = "polilla"         # mercader de encargos
r.grid[11][16] = "N"
r.pit(23, 3, 12)
r.plat(9, 9, 3)
r.plat(13, 8, 4)
r.plat(18, 9, 3)
r.plat(24, 7, 4)
r.plat(29, 9, 3)
r.put(3, 11, "P")
r.put(10, 11, "1")
r.put(20, 11, "1")
r.put(26, 6, "3")
r.put(25, 6, "m"); r.put(28, 6, "m")
r.put(17, 7, "m")
r.plat(24, 4, 3)
r.put(30, 3, "M")
r.put(5, 11, "v"); r.put(6, 11, "v")
r.put(21, 11, "v")
r.put(7, 11, "1")
ROOMS.append(r)

r = Room("cuna_c", "El Pozo de Ceniza", "cuna", 24, 26,
         subtitle="Donde la ceniza cae hacia arriba", music="music_cuna")
r.frame(floor_top=None, ceiling=False)
r.npc = "ferro"            # herrero que forjo el farol
r.grid[10][13] = "N"
r.solid(0, 24, 24, 2)
r.portal("left", 22, 23, "cuna_b")
r.portal("right", 2, 3, "cuna_d")
r.spike(3, 23, 18)
r.plat(3, 21, 4)
r.plat(9, 19, 4)
r.plat(15, 17, 4)
r.plat(8, 15, 4)
r.plat(2, 13, 4)
r.plat(13, 11, 4)
r.plat(18, 9, 4)
r.plat(10, 7, 4)
r.plat(2, 5, 5)
r.put(17, 8, "2")
r.put(10, 14, "2")
r.put(4, 20, "2")
r.put(6, 20, "m"); r.put(11, 18, "m"); r.put(16, 16, "m")
r.put(19, 4, "m")
r.put(3, 21, "P")
r.put(3, 4, "v")
ROOMS.append(r)

r = Room("cuna_d", "El Guardian del Patio", "cuna", 30, 16,
         subtitle="Alguien sigue cuidando las puertas", music="music_boss", arena=True)
r.frame(floor_top=14, ceil_seed=9)
r.portal("left", 12, 13, "cuna_c")
r.portal("right", 12, 13, "jardin_a")
r.plat(8, 10, 4)
r.plat(14, 8, 4)
r.plat(20, 10, 4)
r.put(4, 13, "P")
r.put(3, 13, "B")
r.put(6, 13, "T")
r.put(22, 13, "4")
r.put(17, 7, "m"); r.put(24, 9, "m")
r.put(12, 7, "v")
ROOMS.append(r)

# =====================================================================
# ZONA 2 - LOS JARDINES AHOGADOS
# =====================================================================
r = Room("jardin_a", "Los Jardines Ahogados", "jardin", 30, 14,
         subtitle="Aqui el agua sigue moviendose: alguien canta", music="music_jardin", npc="liria")
r.frame(floor_top=12, ceil_seed=12)
r.portal("left", 10, 11, "cuna_d")
r.portal("right", 10, 11, "jardin_b")
r.put(3, 11, "P")
r.put(20, 11, "N")
r.put(24, 11, "B")
r.plat(8, 9, 4)
r.plat(14, 7, 4)
r.plat(22, 8, 3)
r.plat(26, 5, 3)
r.put(9, 8, "m"); r.put(15, 6, "m")
r.put(27, 4, "M")
r.put(12, 11, "2")
r.put(6, 11, "v")
r.put(17, 11, "T")
r.put(11, 11, "1")
ROOMS.append(r)

r = Room("jardin_b", "Los Estanques Quietos", "jardin", 34, 16,
         subtitle="El agua recuerda a los que se ahogaron", music="music_jardin")
r.frame(floor_top=14, ceil_seed=15)
r.portal("left", 12, 13, "jardin_a")
r.portal("right", 12, 13, "jardin_c")
r.pit(12, 3, 14)
r.pit(22, 3, 14)
r.put(3, 13, "P")
r.plat(10, 11, 4)
r.plat(16, 9, 4)
r.plat(23, 11, 4)
r.plat(28, 9, 3)
r.plat(5, 8, 4)
r.put(6, 7, "M")
r.put(18, 8, "m"); r.put(29, 8, "m")
r.put(14, 13, "3")
r.put(26, 13, "3")
r.put(8, 13, "2")
r.put(31, 13, "2")
r.put(17, 13, "T")
r.put(20, 13, "v")
# suelo falso -> sala secreta
r.put(30, 14, "X"); r.put(31, 14, "X")
r.put(30, 15, "X"); r.put(31, 15, "X")
r.portal("down", 30, 31, "secret_a", False)
ROOMS.append(r)

r = Room("secret_a", "El Jardin Secreto", "jardin", 20, 14,
         subtitle="Nadie ha regado esto en cien anos", music="music_jardin")
r.frame(floor_top=12, ceil_seed=18)
r.portal("up", 16, 17, "jardin_b")
r.put(16, 11, "P")
r.put(3, 11, "H")
r.plat(13, 9, 4)
r.plat(8, 7, 4)
r.plat(3, 5, 4)
r.plat(14, 4, 4)
r.put(9, 6, "m"); r.put(4, 4, "m"); r.put(15, 3, "m")
r.put(16, 3, "M")
r.put(6, 11, "v"); r.put(7, 11, "v")
r.plat(16, 9, 2)
r.plat(16, 6, 2)
r.plat(16, 3, 2)
ROOMS.append(r)

r = Room("jardin_c", "La Cancion de Liria", "jardin", 34, 16,
         subtitle="Sube hasta la flor que aun canta", music="music_jardin")
r.frame(floor_top=14, ceil_seed=21)
r.portal("left", 12, 13, "jardin_b")
r.portal("right", 6, 7, "jardin_d")
r.put(3, 13, "P")
r.put(4, 13, "B")
r.plat(8, 11, 3)
r.plat(13, 9, 3)
r.plat(18, 11, 3)
r.plat(23, 9, 3)
r.plat(28, 8, 4)
r.plat(22, 5, 3)
r.plat(16, 4, 3)
r.plat(10, 6, 3)
r.put(30, 7, "W")
r.put(25, 9, "3")
r.put(9, 10, "2")
r.put(19, 10, "2")
r.put(17, 3, "M")
r.put(11, 5, "m"); r.put(29, 7, "m")
r.put(31, 4, "M")
r.solid(33, 8, 1, 6)
ROOMS.append(r)

r = Room("jardin_d", "La Cascada", "jardin", 24, 28,
         subtitle="El unico sonido que no se ha detenido", music="music_jardin")
r.frame(floor_top=None, ceiling=False)
r.solid(0, 26, 24, 2)
r.portal("left", 24, 25, "jardin_c")
r.spike(5, 25, 16)
r.plat(3, 23, 4)
r.plat(9, 21, 4)
r.plat(15, 19, 4)
r.plat(7, 17, 4)
r.plat(2, 15, 4)
r.plat(11, 13, 4)
r.plat(17, 11, 4)
r.plat(9, 9, 4)
r.plat(3, 7, 4)
r.plat(14, 5, 4)
r.plat(19, 2, 4)
r.put(1, 24, "P")
r.put(10, 20, "2"); r.put(16, 18, "2"); r.put(4, 14, "2")
r.put(12, 12, "3")
r.put(4, 6, "m"); r.put(18, 10, "m"); r.put(15, 4, "m")
r.put(10, 8, "M")
r.portal("up", 20, 21, "sal_a")
ROOMS.append(r)

# =====================================================================
# ZONA 3 - LAS GALERIAS DE SAL
# =====================================================================
r = Room("sal_a", "La Sal Silenciosa", "sal", 30, 16,
         subtitle="Aqui los ecos repiten lo que nadie dijo", music="music_sal", npc="brasa")
r.frame(floor_top=14, ceil_seed=24)
r.portal("down", 4, 5, "jardin_d")
r.portal("right", 12, 13, "sal_b")
r.put(6, 13, "P")
r.put(12, 13, "N")
r.put(9, 13, "B")
r.plat(16, 11, 4)
r.plat(22, 9, 4)
r.plat(26, 7, 3)
r.put(5, 12, "T")
r.put(18, 10, "m"); r.put(23, 8, "m")
r.put(20, 13, "v"); r.put(21, 13, "v")
r.put(26, 13, "3")
r.put(15, 13, "1")
r.put(27, 6, "D")
ROOMS.append(r)

r = Room("sal_b", "El Puente Roto", "sal", 38, 14,
         subtitle="Un puente para cruzarlo corriendo", music="music_sal")
r.frame(floor_top=12, ceil_seed=27)
r.portal("left", 10, 11, "sal_a")
r.portal("right", 10, 11, "sal_d")
r.pit(11, 4, 12)
r.pit(19, 4, 12)
r.pit(29, 3, 12)
r.put(3, 11, "P")
r.plat(12, 9, 3)
r.plat(20, 9, 3)
r.plat(27, 8, 3)
r.plat(33, 7, 3)
r.put(3, 11, "P")
r.put(14, 11, "3")
r.put(24, 11, "3")
r.put(7, 11, "2")
r.put(35, 6, "m")
r.put(34, 6, "M")
r.put(16, 11, "T")
r.put(2, 11, "v")
# losa falsa -> La Grieta
r.put(5, 12, "X"); r.put(6, 12, "X")
r.put(5, 13, "X"); r.put(6, 13, "X")
r.portal("down", 5, 6, "sal_c", False)
ROOMS.append(r)

r = Room("sal_c", "La Grieta", "sal", 22, 20,
         subtitle="Alguien conto aqui su historia dos veces", music="music_sal")
r.frame(floor_top=18, ceil_seed=30)
r.npc = "hilo"             # nino fantasma: guarda el recuerdo 16
r.grid[12][13] = "N"
r.portal("up", 4, 5, "sal_b")
r.put(8, 17, "P")
r.plat(6, 15, 4)
r.plat(12, 13, 4)
r.plat(5, 11, 4)
r.plat(13, 9, 4)
r.plat(7, 7, 4)
r.plat(3, 3, 3)
r.put(4, 2, "m")
r.put(8, 6, "M")
r.put(14, 8, "m"); r.put(6, 10, "m")
r.put(16, 17, "v"); r.put(17, 17, "v")
r.put(10, 17, "3")
ROOMS.append(r)

r = Room("sal_d", "El Eco", "sal", 30, 16,
         subtitle="El segundo guardian no recuerda su nombre", music="music_boss", arena=True)
r.frame(floor_top=14, ceil_seed=33)
r.portal("left", 12, 13, "sal_b")
r.portal("right", 12, 13, "sal_e")
r.plat(7, 11, 4)
r.plat(13, 9, 4)
r.plat(19, 11, 4)
r.plat(25, 9, 3)
r.put(3, 13, "P")
r.put(2, 13, "B")
r.put(24, 13, "4")
r.put(8, 10, "m"); r.put(20, 10, "m")
r.put(15, 8, "M")
r.put(11, 13, "1")
r.put(28, 13, "v")
ROOMS.append(r)

r = Room("sal_e", "El Descenso", "sal", 24, 26,
         subtitle="La sal se vuelve ceniza", music="music_corazon")
r.frame(floor_top=None, ceiling=False)
r.solid(0, 24, 24, 2)
r.portal("left", 22, 23, "sal_d")
r.portal("down", 3, 4, "corazon_a")
r.spike(6, 23, 14)
r.plat(4, 21, 4)
r.plat(10, 19, 4)
r.plat(16, 17, 4)
r.plat(9, 15, 4)
r.plat(2, 13, 4)
r.plat(12, 11, 4)
r.plat(18, 9, 4)
r.plat(8, 7, 4)
r.plat(3, 5, 4)
r.put(1, 22, "P")
r.put(13, 10, "m")
r.put(5, 4, "v")
ROOMS.append(r)

# =====================================================================
# ZONA 4 - EL CORAZON DE CENIZA
# =====================================================================
r = Room("corazon_a", "El Corazon de Ceniza", "corazon", 32, 16,
         subtitle="Donde el mundo guarda lo que no se atreve a decir", music="music_corazon")
r.frame(floor_top=14, ceil_seed=36)
r.portal("up", 3, 4, "sal_e")
r.portal("right", 12, 13, "corazon_b")
r.put(6, 13, "P")
r.plat(10, 11, 4)
r.plat(16, 9, 5)
r.plat(23, 11, 4)
r.put(17, 8, "M")
r.put(24, 10, "M")
r.put(12, 13, "T")
r.put(27, 13, "v"); r.put(28, 13, "v")
ROOMS.append(r)

r = Room("corazon_b", "El Corazon de Ceniza", "corazon", 32, 16,
         subtitle="Late. Muy despacio.", music="music_boss", arena=True)
r.frame(floor_top=14, ceil_seed=39)
r.portal("left", 12, 13, "corazon_a")
r.plat(6, 10, 5)
r.plat(13, 8, 6)
r.plat(21, 10, 5)
r.put(3, 13, "P")
r.put(24, 12, "5")
r.put(6, 9, "m"); r.put(23, 9, "m")
ROOMS.append(r)

# =====================================================================
def main():
    data = {"tile": 16, "start": "cuna_a", "rooms": [x.to_dict() for x in ROOMS]}
    ids = {x.id for x in ROOMS}
    mem = tab = 0
    problems = []
    for x in ROOMS:
        d = x.to_dict()
        for side, tgt in [(e["side"], e["to"]) for e in d["exits"]]:
            if tgt not in ids:
                problems.append("%s -> %s inexistente" % (x.id, tgt))
        for row in d["map"]:
            mem += row.count("M"); tab += row.count("T")
        if not any("P" in row for row in d["map"]):
            problems.append("%s sin punto de aparicion" % x.id)
        # comprueba simetria de portales
        for e in d["exits"]:
            tgt = next(y for y in ROOMS if y.id == e["to"])
            opp = {"left": "right", "right": "left", "up": "down", "down": "up"}[e["side"]]
            if not any(t["side"] == opp and t["to"] == x.id for t in tgt.exits):
                problems.append("%s: %s->%s sin retorno" % (x.id, e["side"], e["to"]))
    with open(os.path.join(OUT, "rooms.json"), "w") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
    print("Salas:", len(ROOMS), "| recuerdos:", mem, "| tablillas:", tab)
    for p in problems:
        print("  !", p)
    try:
        render(ROOMS)
    except Exception as ex:
        print("preview fallo:", ex)

def render(rooms, scale=1.0):
    from PIL import Image, ImageDraw
    S = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "game", "assets", "sprites"))
    zones = ("cuna", "jardin", "sal", "corazon")
    tiles = {z: Image.open(os.path.join(S, "tiles_%s.png" % z)).convert("RGBA") for z in zones}
    bgs = {}
    for z in zones:
        b = Image.open(os.path.join(S, "bg_%s_0.png" % z)).convert("RGBA")
        for l in (1, 2):
            b = Image.alpha_composite(b, Image.open(os.path.join(S, "bg_%s_%d.png" % (z, l))).convert("RGBA"))
        bgs[z] = b
    colors = {"1": (255, 120, 90), "2": (255, 200, 120), "3": (255, 90, 200), "4": (60, 90, 255),
              "5": (255, 0, 40), "M": (150, 210, 255), "m": (255, 214, 130), "B": (255, 240, 180),
              "T": (210, 210, 210), "v": (180, 160, 200), "W": (200, 220, 255), "D": (127, 232, 216),
              "H": (255, 150, 190), "N": (140, 255, 180), "P": (255, 255, 255), "X": (200, 60, 60),
              "^": (230, 70, 70), "=": (110, 150, 130)}
    ims = []
    for x in rooms:
        d = x.to_dict(); W, H = d["w"] * 16, d["h"] * 16
        im = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        b = bgs[d["zone"]]
        for yy in range(0, H, b.height):
            for xx in range(0, W, b.width):
                im.alpha_composite(b.crop((0, 0, min(b.width, W - xx), min(b.height, H - yy))), (xx, yy))
        dr = ImageDraw.Draw(im, "RGBA")
        g = d["map"]
        for y, row in enumerate(g):
            for xx, ch in enumerate(row):
                if ch == "#":
                    m = 0
                    up = g[y - 1][xx] if y > 0 else "#"
                    dn = g[y + 1][xx] if y < len(g) - 1 else "#"
                    lf = g[y][xx - 1] if xx > 0 else "#"
                    rt = g[y][xx + 1] if xx < len(row) - 1 else "#"
                    if up != "#": m |= 1
                    if rt != "#": m |= 2
                    if dn != "#": m |= 4
                    if lf != "#": m |= 8
                    src = (m % 4 * 16, m // 4 * 16, m % 4 * 16 + 16, m // 4 * 16 + 16)
                    im.alpha_composite(tiles[d["zone"]].crop(src), (xx * 16, y * 16))
                elif ch in "=^X":
                    dr.rectangle([xx * 16, y * 16, xx * 16 + 15, y * 16 + 15], fill=colors[ch] + (150,))
                elif ch != ".":
                    dr.ellipse([xx * 16 + 2, y * 16 + 2, xx * 16 + 13, y * 16 + 13], fill=colors.get(ch, (255, 255, 255)) + (255,))
        dr.rectangle([0, 0, W - 1, H - 1], outline=(255, 255, 255, 70))
        dr.text((4, 2), "%s %dx%d" % (d["id"], d["w"], d["h"]), fill=(255, 255, 255, 230))
        ims.append(im)
    colw = max(i.width for i in ims) + 12
    rowh = max(i.height for i in ims) + 14
    cols = 2
    rows = (len(ims) + cols - 1) // cols
    out = Image.new("RGBA", (colw * cols, rowh * rows), (16, 16, 24, 255))
    for i, im in enumerate(ims):
        out.alpha_composite(im, ((i % cols) * colw, (i // cols) * rowh))
    p = os.path.join(os.path.dirname(__file__), "preview_levels.png")
    out.convert("RGB").save(p)
    print("preview ->", p, out.size)

if __name__ == "__main__":
    main()
