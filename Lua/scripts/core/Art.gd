extends Node
## Acceso centralizado a los recursos graficos y a las animaciones de los sprites.

const BASE := "res://assets/sprites/"

## cell = tamano de celda, anims = nombre -> [fila, numero de cuadros, fps]
const SHEETS := {
	"player": {"file": "player.png", "cell": Vector2i(32, 32), "anims": {
		"idle": [0, 12, 4], "fidget": [13, 8, 6], "run": [1, 8, 12], "jump": [2, 3, 12], "fall": [3, 2, 9],
		"wall": [4, 1, 1], "dash": [5, 3, 16], "attack": [6, 4, 18], "up": [7, 3, 15],
		"down": [8, 3, 15], "hurt": [9, 2, 10], "focus": [10, 4, 8], "death": [11, 6, 8],
		"land": [12, 2, 18], "skid": [14, 3, 14]}},
	"walker": {"file": "enemy_walker.png", "cell": Vector2i(20, 16),
		"anims": {"walk": [0, 6, 8], "idle": [1, 6, 6], "hurt": [2, 2, 8]}},
	"flyer": {"file": "enemy_flyer.png", "cell": Vector2i(20, 16),
		"anims": {"fly": [0, 6, 10], "idle": [1, 4, 5]}},
	"spitter": {"file": "enemy_spitter.png", "cell": Vector2i(20, 20),
		"anims": {"idle": [0, 6, 6], "shoot": [1, 4, 10], "hurt": [2, 1, 1]}},
	"guardian": {"file": "enemy_guardian.png", "cell": Vector2i(32, 32),
		"anims": {"idle": [1, 6, 6], "walk": [0, 6, 10], "hurt": [2, 2, 8]}},
	"boss": {"file": "boss_heart.png", "cell": Vector2i(64, 64),
		"anims": {"idle": [0, 6, 6], "rage": [0, 6, 12]}},
	"bench": {"file": "bench.png", "cell": Vector2i(24, 32), "anims": {"off": [0, 1, 1], "on": [0, 3, 6]}},
	"tablet": {"file": "tablet.png", "cell": Vector2i(16, 20), "anims": {"idle": [0, 1, 1]}},
	"vase": {"file": "vase.png", "cell": Vector2i(12, 14), "anims": {"idle": [0, 1, 1], "broken": [0, 2, 1]}},
	"mota": {"file": "mota.png", "cell": Vector2i(8, 8), "anims": {"spin": [0, 4, 10]}},
	"memory": {"file": "memory.png", "cell": Vector2i(16, 16), "anims": {"idle": [0, 4, 6]}},
	"wings": {"file": "upgrade_wings.png", "cell": Vector2i(16, 16), "anims": {"idle": [0, 1, 1]}},
	"dashup": {"file": "upgrade_dash.png", "cell": Vector2i(16, 16), "anims": {"idle": [0, 1, 1]}},
	"projectile": {"file": "projectile.png", "cell": Vector2i(12, 8), "anims": {"fly": [0, 2, 16]}},
	"spike": {"file": "spike.png", "cell": Vector2i(16, 16), "anims": {"idle": [0, 1, 1]}},
	"gate": {"file": "gate.png", "cell": Vector2i(16, 32), "anims": {"idle": [0, 1, 1]}},
	"particle": {"file": "particle.png", "cell": Vector2i(8, 8), "anims": {"idle": [0, 1, 1]}},
	"portrait_lua": {"file": "portrait_lua.png", "cell": Vector2i(40, 40), "anims": {"idle": [0, 1, 1]}},
	"portrait_cenizo": {"file": "portrait_cenizo.png", "cell": Vector2i(40, 40), "anims": {"idle": [0, 1, 1]}},
	"portrait_liria": {"file": "portrait_liria.png", "cell": Vector2i(40, 40), "anims": {"idle": [0, 1, 1]}},
	"portrait_brasa": {"file": "portrait_brasa.png", "cell": Vector2i(40, 40), "anims": {"idle": [0, 1, 1]}},
	"portrait_heart": {"file": "portrait_heart.png", "cell": Vector2i(40, 40), "anims": {"idle": [0, 1, 1]}},
	"npc_cenizo": {"file": "npc_cenizo.png", "cell": Vector2i(24, 32), "anims": {"idle": [0, 8, 4]}},
	"npc_liria": {"file": "npc_liria.png", "cell": Vector2i(24, 24), "anims": {"idle": [0, 8, 4]}},
	"npc_brasa": {"file": "npc_brasa.png", "cell": Vector2i(24, 28), "anims": {"idle": [0, 8, 4]}},
	"npc_polilla": {"file": "npc_polilla.png", "cell": Vector2i(24, 30), "anims": {"idle": [0, 8, 4]}},
	"npc_ferro": {"file": "npc_ferro.png", "cell": Vector2i(24, 30), "anims": {"idle": [0, 8, 4]}},
	"npc_hilo": {"file": "npc_hilo.png", "cell": Vector2i(16, 24), "anims": {"idle": [0, 8, 4]}},
	"mask": {"file": "mask.png", "cell": Vector2i(12, 12), "anims": {"idle": [0, 2, 1], "empty": [0, 2, 1]}},
}

var _cache: Dictionary = {}

func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path)
	if t:
		_cache[path] = t
	return t

func sheet_tex(name: String) -> Texture2D:
	return tex(BASE + SHEETS[name]["file"])

## Crea un Sprite2D configurado para una hoja de animacion.
func sprite(sheet_name: String, centered := true) -> Sprite2D:
	var s := Sprite2D.new()
	var def: Dictionary = SHEETS[sheet_name]
	s.texture = sheet_tex(sheet_name)
	var cell: Vector2i = def["cell"]
	if s.texture:
		s.hframes = max(1, int(s.texture.get_width() / cell.x))
		s.vframes = max(1, int(s.texture.get_height() / cell.y))
	s.centered = centered
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return s

## Coloca el cuadro de una animacion. t = segundos acumulados.
func set_anim(spr: Sprite2D, sheet_name: String, anim: String, t: float) -> void:
	var def: Dictionary = SHEETS[sheet_name]
	var anims: Dictionary = def["anims"]
	if not anims.has(anim):
		return
	var a: Array = anims[anim]
	var frames: int = a[1]
	var fps: float = a[2]
	var col: int = 0
	if frames > 1:
		col = int(t * fps) % frames
	var row: int = a[0]
	spr.frame = row * spr.hframes + col

func anim_finished(spr: Sprite2D, sheet_name: String, anim: String, t: float) -> bool:
	var a: Array = SHEETS[sheet_name]["anims"][anim]
	return t * float(a[2]) >= float(a[1])

func tileset(zone: String) -> Texture2D:
	return tex(BASE + "tiles_" + zone + ".png")

func tilebg(zone: String) -> Texture2D:
	return tex(BASE + "tilebg_" + zone + ".png")

func bg(zone: String, layer: int) -> Texture2D:
	return tex(BASE + "bg_" + zone + "_%d.png" % layer)

func proto(path: String) -> Texture2D:
	return tex(BASE + path)
