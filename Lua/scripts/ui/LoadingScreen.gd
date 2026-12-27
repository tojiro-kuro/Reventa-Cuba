extends CanvasLayer
class_name LoadingScreen
## Pantalla de viaje entre salas y de inicio de partida.
## No hay cargas falsas: la sala cambia mientras la pantalla esta cubierta.
## - Cambio de zona: la chispa de Lua cruza la pantalla, florece y aparece la tarjeta de zona.
## - Misma zona: destello corto de la chispa y vuelta al mundo.

signal finished

const ZONE_NAMES := {
	"cuna": "LA CUNA", "jardin": "LOS JARDINES", "sal": "LA SAL", "corazon": "EL CORAZÓN",
}
const ZONE_COLORS := {
	"cuna": Color("#ffd479"), "jardin": Color("#7fe8d8"),
	"sal": Color("#e6e0cf"), "corazon": Color("#ff6b5e"),
}
const TIPS := [
	"Cada faro que enciendes recuerda tu paso.",
	"Un banco es descanso: vuelve cuando la luz baje.",
	"La ceniza no pesa. Lo que pesa es lo olvidado.",
	"Escucha: cada zona tiene su propio silencio.",
	"Cenizo recuerda cosas que tú aún no sabes.",
	"Un eco repite lo último que alguien dijo.",
	"Liria canta cuando el jardín la necesita.",
	"Brasa no habla mucho, pero siempre te mira.",
	"Lo que brilla en el suelo no siempre es seguro.",
	"Volver atrás también es avanzar.",
]
const ROOMS_PATH := "res://data/rooms.json"
const P0 := Vector2(-14, 146)
const CTRL := Vector2(118, 22)
const P_FULL := Vector2(192, 98)
const P_SHORT := Vector2(402, 118)

static var _rooms_cache: Dictionary = {}

var zone := "cuna"
var title := ""
var sub := ""
var full := true
var accent := Color.WHITE
var tip := ""
var t := 0.0
var dur := 0.9
var cover_t := 0.35
var travel_len := 0.3
var covered := false
var flared := false
var on_cover: Callable
var canvas: Control
var bg_tex: Texture2D
var glow_tex: Texture2D
var trail: Array = []   # [Vector2 pos, float nacimiento]
var sparks: Array = []  # [Vector2 pos, Vector2 vel, float edad, float vida, float tam]
var motes: Array = []   # [x, y, velocidad, alfa, fase]
var rng := RandomNumberGenerator.new()


## Datos de una sala (zona, nombre, subtitulo) leidos de data/rooms.json.
static func info_for(rid: String) -> Dictionary:
	if _rooms_cache.is_empty():
		var f := FileAccess.open(ROOMS_PATH, FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if data is Dictionary:
				for r in data.get("rooms", []):
					_rooms_cache[str(r.get("id", ""))] = r
	return _rooms_cache.get(rid, {})


func _ready() -> void:
	layer = 30
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_all)
	add_child(canvas)
	rng.randomize()
	glow_tex = Art.proto("particle.png")
	for i in 36:
		motes.append([rng.randf() * 384.0, rng.randf() * 216.0, rng.randf_range(3.0, 10.0),
			rng.randf_range(0.25, 0.8), rng.randf() * TAU])
	set_process(false)


## Inicia la pantalla. `cover` se llama cuando la pantalla esta completamente oscura.
func play(z: String, ttl: String, subtitle: String, is_full: bool, cover: Callable) -> void:
	zone = z
	title = ttl
	sub = subtitle
	full = is_full
	accent = ZONE_COLORS.get(z, Color.WHITE)
	bg_tex = Art.bg(z, 0)
	tip = TIPS[rng.randi() % TIPS.size()]
	dur = 3.2 if full else 0.9
	cover_t = 0.6 if full else 0.35
	travel_len = 0.6 if full else 0.3
	on_cover = cover
	covered = false
	flared = false
	t = 0.0
	trail.clear()
	sparks.clear()
	set_process(true)


func _travel_end() -> float:
	return 0.05 + travel_len


func _ease_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


## Curva cuadratica: la chispa sale desde la izquierda y llega al centro (o sale por la derecha).
func _path_pos(p: float) -> Vector2:
	var end := P_FULL if full else P_SHORT
	var a := P0.lerp(CTRL, p)
	var b := CTRL.lerp(end, p)
	return a.lerp(b, p)


func _process(delta: float) -> void:
	t += delta
	var te := _travel_end()
	if t >= 0.05 and t < te + 0.05:
		var p := clampf((t - 0.05) / travel_len, 0.0, 1.0)
		var pos := _path_pos(p)
		trail.append([pos, t])
		if t < te:
			for i in 2:
				sparks.append([pos + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)),
					Vector2(rng.randf_range(-24, 4), rng.randf_range(-34, -6)),
					0.0, rng.randf_range(0.45, 0.95), rng.randf_range(1.5, 3.5)])
	if full and not flared and t >= te:
		flared = true
		var c := _path_pos(1.0)
		for i in 28:
			var a := rng.randf() * TAU
			var sp := rng.randf_range(60.0, 210.0)
			sparks.append([c, Vector2(cos(a), sin(a)) * sp, 0.0, rng.randf_range(0.5, 1.2), rng.randf_range(1.5, 4.0)])
	for s in sparks:
		s[2] = float(s[2]) + delta
		var pv: Vector2 = s[0] + (s[1] as Vector2) * delta
		s[0] = pv
		var vv: Vector2 = (s[1] as Vector2) * 0.95
		vv.y -= 6.0 * delta
		s[1] = vv
	sparks = sparks.filter(func(s): return float(s[2]) < float(s[3]))
	trail = trail.filter(func(e): return t - float(e[1]) < 0.55)
	for m in motes:
		m[1] = float(m[1]) - float(m[2]) * delta
		m[0] = float(m[0]) + sin(t * 0.8 + float(m[4])) * 0.3 * delta
		if float(m[1]) < -4.0:
			m[1] = 220.0
			m[0] = rng.randf() * 384.0
	if not covered and t >= cover_t:
		covered = true
		if on_cover.is_valid():
			on_cover.call()
	if t >= dur:
		set_process(false)
		canvas.queue_redraw()
		finished.emit()
		return
	canvas.queue_redraw()


# ---------------------------------------------------------------- dibujo

func _draw_all() -> void:
	var fade_in := clampf(t / 0.3, 0.0, 1.0)
	var fade_out := clampf((t - (dur - 0.5)) / 0.5, 0.0, 1.0)
	var dark := fade_in * (1.0 - fade_out)
	var card := 0.0
	if full:
		card = clampf((t - 0.85) / 0.45, 0.0, 1.0) * (1.0 - fade_out)
	var pulse := 0.8 + 0.2 * sin(t * 2.4)
	var acc := Color(accent.r, accent.g, accent.b)

	# 1) oscuridad
	if dark > 0.0:
		canvas.draw_rect(Rect2(0, 0, 384, 216), Color(0.015, 0.012, 0.03, dark))

	# 2) tarjeta de zona: fondo de la zona desenfocado, velo y halo
	if card > 0.0 and bg_tex:
		var r := Rect2(0, 0, 384, 216)
		for off in [Vector2(-1.2, 0), Vector2(1.2, 0), Vector2(0, -1.2), Vector2(0, 1.2)]:
			canvas.draw_texture_rect(bg_tex, Rect2(off, Vector2(384, 216)), false, Color(1, 1, 1, card * 0.22))
		canvas.draw_texture_rect(bg_tex, r, false, Color(1, 1, 1, card * 0.55))
		canvas.draw_rect(r, Color(0.02, 0.015, 0.04, card * 0.5))
		canvas.draw_rect(Rect2(0, 150, 384, 66), Color(0, 0, 0, card * 0.35))
		_soft_ellipse(Vector2(192, 98), 170.0, 58.0, Color(acc.r, acc.g, acc.b, card * 0.38 * pulse), 10)
		_rays(card, acc)

	# 3) ceniza que sube
	for m in motes:
		var ma: float = float(m[3]) * (0.5 + 0.5 * sin(t * 2.0 + float(m[4])))
		ma *= maxf(dark, card) * 0.9
		if ma > 0.0:
			canvas.draw_rect(Rect2(float(m[0]), float(m[1]), 1.5, 1.5), Color(1.0, 0.95, 0.85, ma))

	# 4) texto y ornamentos
	if card > 0.0:
		var half := 150.0 * _ease_out((t - 0.95) / 0.55)
		_rule(62.0, half, Color(acc.r, acc.g, acc.b, card))
		_rule(134.0, half, Color(acc.r, acc.g, acc.b, card))
		_centered(Ui.font_main, ZONE_NAMES.get(zone, ""), 78.0, 8,
			Color(acc.r, acc.g, acc.b, card * _ease_out((t - 1.05) / 0.4)))
		_title_letters(card, acc)
		_centered(Ui.font_soft, sub, 124.0, 16,
			Color(Ui.PALE.r, Ui.PALE.g, Ui.PALE.b, card * _ease_out((t - 1.75) / 0.45)))
		var ta := card * _ease_out((t - 2.0) / 0.45)
		_centered(Ui.font_main, "CONSEJO", 158.0, 8, Color(acc.r, acc.g, acc.b, ta * 0.9))
		_centered(Ui.font_soft, tip, 176.0, 16, Color(Ui.WHITE.r, Ui.WHITE.g, Ui.WHITE.b, ta))
		_progress(card, acc)

	# 5) rastro, chispas y cabeza de la chispa
	var te := _travel_end()
	var n := trail.size()
	for i in range(1, n):
		var a0: Vector2 = trail[i - 1][0]
		var a1: Vector2 = trail[i][0]
		var age := t - float(trail[i][1])
		var al := clampf(1.0 - age / 0.55, 0.0, 1.0)
		var wd := 0.8 + 2.4 * float(i) / float(n)
		canvas.draw_line(a0, a1, Color(acc.r, acc.g, acc.b, al * 0.35), wd * 3.0)
		canvas.draw_line(a0, a1, Color(1.0, 0.92, 0.7, al * 0.9), wd)
	for s in sparks:
		var k := clampf(1.0 - float(s[2]) / float(s[3]), 0.0, 1.0)
		var sz := float(s[4]) * (0.6 + 0.4 * k) * 2.0
		var sp: Vector2 = s[0]
		canvas.draw_texture_rect(glow_tex, Rect2(sp - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false,
			Color(1.0, 0.85, 0.5, k))
	if t >= 0.05 and t < te:
		var hp := _path_pos(clampf((t - 0.05) / travel_len, 0.0, 1.0))
		_soft_ellipse(hp, 16.0, 16.0, Color(acc.r, acc.g, acc.b, 0.75), 6)
		_soft_ellipse(hp, 4.0, 4.0, Color(1.0, 0.97, 0.88, 1.0), 3)

	# 6) floracion al llegar al centro (solo cambio de zona)
	if full and flared:
		var u := clampf((t - te) / 0.6, 0.0, 1.0)
		var c := _path_pos(1.0)
		var rad := 14.0 + 170.0 * _ease_out(u)
		canvas.draw_arc(c, rad, 0.0, TAU, 56, Color(1.0, 0.92, 0.7, (1.0 - u) * 0.7), 2.0)
		canvas.draw_arc(c, rad * 0.6, 0.0, TAU, 40, Color(acc.r, acc.g, acc.b, (1.0 - u) * 0.5), 1.0)
		_soft_ellipse(c, 60.0 * (1.0 - u * 0.5), 60.0 * (1.0 - u * 0.5), Color(acc.r, acc.g, acc.b, (1.0 - u) * 0.9), 8)


## Halo circular/elíptico con bordes suaves (sin el cuadrado de la textura).
func _soft_ellipse(c: Vector2, rx: float, ry: float, col: Color, layers: int) -> void:
	if col.a <= 0.0:
		return
	for i in layers:
		var k := 1.0 - float(i) / float(layers)
		var pts := PackedVector2Array()
		for j in 28:
			var ang := TAU * float(j) / 28.0
			pts.append(c + Vector2(cos(ang) * rx * k, sin(ang) * ry * k))
		canvas.draw_colored_polygon(pts, Color(col.r, col.g, col.b, col.a * 1.6 / float(layers)))


func _rays(a: float, acc: Color) -> void:
	for i in 5:
		var ang := -0.5 + i * 0.25 + sin(t * 0.25 + i) * 0.04
		var dir := Vector2(sin(ang), cos(ang))
		var perp := Vector2(-dir.y, dir.x)
		var p0 := Vector2(192, -10)
		canvas.draw_colored_polygon(PackedVector2Array([
			p0 + perp * 4.0, p0 - perp * 4.0,
			p0 + dir * 260.0 - perp * 60.0, p0 + dir * 260.0 + perp * 60.0,
		]), Color(acc.r, acc.g, acc.b, 0.05 * a))


func _rule(y: float, half: float, col: Color) -> void:
	if half < 2.0 or col.a <= 0.0:
		return
	canvas.draw_line(Vector2(192 - half, y), Vector2(192 + half, y), Color(col.r, col.g, col.b, col.a * 0.5), 1.0)
	canvas.draw_line(Vector2(192 - half * 0.35, y), Vector2(192 + half * 0.35, y), col, 1.0)
	for sx in [-1.0, 1.0]:
		var c := Vector2(192 + sx * half, y)
		canvas.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), col)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(192, y - 2), Vector2(194, y), Vector2(192, y + 2), Vector2(190, y)]), col)


func _fit_size(f: Font, s: String, size: int, max_w: float) -> int:
	var sz := size
	while sz > 8 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
		sz -= 1
	return sz


func _centered(f: Font, s: String, y: float, size: int, col: Color) -> void:
	if col.a <= 0.0 or s == "":
		return
	var sz := _fit_size(f, s, size, 352.0)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var p := Vector2(192.0 - w * 0.5, y)
	canvas.draw_string(f, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, col.a * 0.7))
	canvas.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## Titulo de sala: cada letra aparece con un pequeño ascenso.
func _title_letters(a: float, acc: Color) -> void:
	var f: Font = Ui.font_title
	var sz := 12
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if w > 352.0:
		sz = 9
		w = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var x0 := 192.0 - w * 0.5
	var col := acc.lerp(Color(1, 0.97, 0.9), 0.35)
	for i in title.length():
		var ch := title.substr(i, 1)
		if ch == " ":
			continue
		var la := clampf((t - 1.15 - i * 0.035) * 5.0, 0.0, 1.0)
		if la <= 0.0:
			continue
		var pre := f.get_string_size(title.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var p := Vector2(x0 + pre, 104.0 + (1.0 - la) * 5.0)
		canvas.draw_string(f, p + Vector2(1, 1), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, a * la * 0.85))
		canvas.draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(col.r, col.g, col.b, a * la))


func _progress(a: float, acc: Color) -> void:
	var p := clampf((t - 1.0) / (dur - 1.6), 0.0, 1.0)
	var x0 := 124.0
	var w := 136.0
	var y := 200.0
	canvas.draw_rect(Rect2(x0, y, w, 2), Color(0.1, 0.1, 0.18, a))
	canvas.draw_rect(Rect2(x0, y, w * p, 2), Color(acc.r, acc.g, acc.b, a))
	var head := Vector2(x0 + w * p, y + 1.0)
	canvas.draw_texture_rect(glow_tex, Rect2(head - Vector2(6, 6), Vector2(12, 12)), false,
		Color(acc.r, acc.g, acc.b, a * 0.8))
