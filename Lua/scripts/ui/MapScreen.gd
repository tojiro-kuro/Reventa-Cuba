class_name MapScreen
extends CanvasLayer
## Mapa del mundo al estilo Silksong / Hollow Knight.
## - Salas con su terreno real, en tres niveles de zoom (tecla R / boton de hombro).
## - Salas visitadas completas; vecinas sin visitar con contorno punteado; salidas
##   hacia lo desconocido marcadas con una flecha.
## - Zonas con su color, su nombre (de Story.EPISODES) y un indicador de progreso.
## - Audio propio: al abrir suena la musica del mapa (la zona se apaga), y cada
##   movimiento, zoom o cierre tiene su sonido.
## - La disposicion sale de las salidas de data/rooms.json: el mapa no puede
##   contradecir las conexiones reales.

signal closed

const ZOOMS := [2.0, 3.0, 4.0]
const VIEW := Vector2(384, 216)
const TOP_H := 20.0
const BOT_H := 38.0
const OPP := {"left": "right", "right": "left", "up": "down", "down": "up"}
const ZONE_COLOR := {
	"cuna": Color("#d9a23f"), "jardin": Color("#7fb47a"),
	"sal": Color("#d8c48a"), "corazon": Color("#c0584c"),
}
const GOLD := Color("#ffd479")

var open := false
var rooms: Dictionary = {}
var visited: Dictionary = {}
var current := ""
var local_pos := Vector2.ZERO      # posicion de Lua dentro de su sala, en px
var bench_room := ""
var bench_pos := Vector2.ZERO      # en px dentro de la sala del banco
var cursor := ""
var layout_pos: Dictionary = {}    # id -> Vector2i, en casillas
var world_rect := Rect2i()
var zoom_i := 1
var _tex: ImageTexture = null
var _cam := Vector2.ZERO           # pantalla del origen del mundo
var _t := 0.0
var _opened_frame := -1
var _prev_music := ""
var _stars: PackedVector2Array = PackedVector2Array()
var _root: Control
var _bg: Control                   # fondo desenfocado (filtro lineal)
var _glow_tex: ImageTexture = null # terreno emborronado, halo bajo las salas
var _cam_target := Vector2.ZERO    # la camara se desliza hacia aqui
var _ripple := 9.0                 # s desde la apertura; onda de revelado
var _ripple_origin := Vector2.ZERO
var _moth := Vector2.ZERO          # polilla compañera (px de pantalla)
var _moth_vel := Vector2.ZERO
## Escala de re menor: cada paso del cursor sube o baja una nota, asi moverse
## por el mapa suena a una melodia corta en la misma tonalidad que la musica.
const SCALE_D := [1.0, 1.1225, 1.1892, 1.3348, 1.4983, 1.5874, 1.7818, 2.0]
var _step := 4
var _prev_amb := ""
var _moth_trail: Array = []        # [pos, edad] de las motas que deja
var _motes: Array = []             # bokeh flotante: [x, y, radio, fase, velocidad]
var _bg_tex: ImageTexture = null
var _marks: Array = []             # detalles animados: [tile_x, tile_y, tipo, fase]

func _ready() -> void:
	layer = 60
	_bg = Control.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_bg)
	_bg.draw.connect(_draw_backdrop)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	_root.draw.connect(_draw_map)
	_bg.visible = false
	_root.visible = false
	set_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		_stars.append(Vector2(rng.randf() * VIEW.x, rng.randf() * VIEW.y))
	for i in 22:
		_motes.append([rng.randf() * VIEW.x, rng.randf() * VIEW.y, 1.2 + rng.randf() * 2.6,
				rng.randf() * TAU, 0.15 + rng.randf() * 0.35])
	_bg_tex = _make_backdrop_tex()

## Fondo: degradado frio, con una luz calida lejana. Se ve desenfocado porque
## se dibuja a baja resolucion con filtro lineal (como los fondos de Hollow Knight).
func _make_backdrop_tex() -> ImageTexture:
	# Lienzo mas ancho que la vista, para el paralaje (se repite en horizontal).
	var w := 120
	var h := 54
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for y in h:
		var t := float(y) / float(h - 1)
		for x in w:
			var c := Color("#070a14").lerp(Color("#121b33"), t * 0.85)
			var d := Vector2(float(x) / w - 0.5, t - 0.42).length()
			c = c.lerp(Color(0.55, 0.42, 0.22), clampf(0.34 - d, 0.0, 0.34) * 0.45)
			img.set_pixel(x, y, c)
	# siluetas lejanas: columnas, estalactitas y arcos apenas visibles
	for i in 11:
		var cx := rng.randi_range(0, w - 1)
		var top := rng.randi_range(0, 8) if rng.randf() < 0.5 else 0
		var len := rng.randi_range(14, 38)
		var half := rng.randi_range(2, 6)
		for y in range(top, mini(h, top + len)):
			var k := 1.0 - float(y - top) / float(len)
			var hw := int(round(half * (0.35 + 0.65 * k)))
			for x in range(cx - hw, cx + hw + 1):
				if x >= 0 and x < w:
					var base := img.get_pixel(x, y)
					img.set_pixel(x, y, base.lerp(Color(0.02, 0.03, 0.06), 0.8))
	# brumas suaves: bandas de luz tenue entre las siluetas
	for i in 5:
		var bx := rng.randi_range(0, w - 1)
		var by := rng.randi_range(18, 40)
		for y in range(maxi(by - 6, 0), mini(by + 6, h)):
			for x in range(bx - 14, bx + 15):
				var xx := posmod(x, w)
				var d2 := Vector2(float(x - bx) / 14.0, float(y - by) / 6.0).length()
				if d2 < 1.0:
					var base2 := img.get_pixel(xx, y)
					img.set_pixel(xx, y, base2.lerp(Color(0.2, 0.22, 0.34), (1.0 - d2) * 0.22))
	return ImageTexture.create_from_image(img)

func _s() -> float:
	return ZOOMS[zoom_i]

# ------------------------------------------------------------------ apertura / cierre
func open_map(all_rooms: Dictionary, seen: Dictionary, cur: String, lp: Vector2,
		b_room: String, b_pos: Vector2) -> void:
	rooms = all_rooms
	visited = seen
	current = cur
	local_pos = lp
	bench_room = b_room
	bench_pos = b_pos
	if layout_pos.is_empty():
		_compute_layout()
	cursor = cur if visited.has(cur) else _first_visited()
	_build_texture()
	_cam = _cam_for(cursor)
	_cam_target = _cam
	_ripple = 0.0
	_ripple_origin = _center_screen(cur) if layout_pos.has(cur) else Vector2(VIEW.x * 0.5, VIEW.y * 0.5)
	_moth = _center_screen(cursor) + Vector2(7, -9)
	_moth_vel = Vector2.ZERO
	_moth_trail.clear()
	open = true
	Touch.map_open = true
	_opened_frame = Engine.get_process_frames()
	_bg.visible = true
	_root.visible = true
	set_process(true)
	_bg.queue_redraw()
	_root.queue_redraw()
	# Audio: la musica de la zona se apaga y suena la del mapa
	_prev_music = Au.current_music()
	Au.sfx("map_open")
	_prev_amb = Au.current_ambience()
	Au.play_ambience("", 0.9)
	Au.play_music("music_mapa", 0.9)

func close_map() -> void:
	if not open:
		return
	open = false
	Touch.map_open = false
	_bg.visible = false
	_root.visible = false
	set_process(false)
	Au.sfx("map_close")
	if _prev_music != "":
		Au.play_music(_prev_music, 1.0)
		Au.play_ambience(_prev_amb, 1.0)
	else:
		Au.stop_music(1.0)
	closed.emit()

func _first_visited() -> String:
	for id in visited.keys():
		if layout_pos.has(id):
			return str(id)
	return current

# ------------------------------------------------------------------ entrada
func _process(delta: float) -> void:
	if not open:
		return
	_t += delta
	_ripple = minf(_ripple + delta, 2.0)
	_cam = _cam.lerp(_cam_target, 1.0 - exp(-delta * 10.0))
	_update_moth(delta)
	_bg.queue_redraw()
	_root.queue_redraw()
	if Engine.get_process_frames() == _opened_frame:
		return
	if Input.is_action_just_pressed("map") or Input.is_action_just_pressed("pause") \
			or Input.is_action_just_pressed("jump"):
		close_map()
		return
	if Input.is_action_just_pressed("map_zoom"):
		zoom_i = (zoom_i + 1) % ZOOMS.size()
		_cam_target = _cam_for(cursor)
		Au.sfx("map_move", 0.8, -4.0)
		return
	if Input.is_action_just_pressed("move_left"):
		_move(Vector2(-1, 0))
	elif Input.is_action_just_pressed("move_right"):
		_move(Vector2(1, 0))
	elif Input.is_action_just_pressed("move_up"):
		_move(Vector2(0, -1))
	elif Input.is_action_just_pressed("move_down"):
		_move(Vector2(0, 1))

func _move(d: Vector2) -> void:
	var from := _center(cursor)
	var best := ""
	var best_s := INF
	for id in visited.keys():
		var sid := str(id)
		if sid == cursor or not layout_pos.has(sid):
			continue
		var v := _center(sid) - from
		var along := v.dot(d)
		if along <= 0.0:
			continue
		var across := absf(v.dot(Vector2(-d.y, d.x)))
		var s := along + across * 2.0
		if s < best_s:
			best_s = s
			best = sid
	if best != "":
		cursor = best
		_cam_target = _cam_for(cursor)
		_step = clampi(_step + (1 if d.x + d.y > 0.0 else -1), 0, SCALE_D.size() - 1)
		Au.sfx("map_move", SCALE_D[_step] / SCALE_D[4], -1.0)

# ------------------------------------------------------------------ disposicion del mundo
func _compute_layout() -> void:
	layout_pos.clear()
	var start := "cuna_a"
	layout_pos[start] = Vector2i(0, 0)
	var queue: Array = [start]
	while queue.size() > 0:
		var a: String = queue.pop_front()
		var A: Dictionary = rooms[a]
		var ap: Vector2i = layout_pos[a]
		for e in A["exits"]:
			var b := str(e["to"])
			if layout_pos.has(b) or not rooms.has(b):
				continue
			var B: Dictionary = rooms[b]
			var side := str(e["side"])
			var rev := _exit_to(B, a, OPP[side])
			var br0 := float(rev["r0"]) if not rev.is_empty() else float(e["r0"])
			var off := int(round(float(e["r0"]) - br0))
			var p := ap
			match side:
				"right": p = Vector2i(ap.x + int(A["w"]), ap.y + off)
				"left": p = Vector2i(ap.x - int(B["w"]), ap.y + off)
				"down": p = Vector2i(ap.x + off, ap.y + int(A["h"]))
				"up": p = Vector2i(ap.x + off, ap.y - int(B["h"]))
			layout_pos[b] = p
			queue.append(b)
	var mn := Vector2i(999999, 999999)
	var mx := Vector2i(-999999, -999999)
	for id in layout_pos:
		var p: Vector2i = layout_pos[id]
		var sz := Vector2i(int(rooms[id]["w"]), int(rooms[id]["h"]))
		mn = Vector2i(mini(mn.x, p.x), mini(mn.y, p.y))
		mx = Vector2i(maxi(mx.x, p.x + sz.x), maxi(mx.y, p.y + sz.y))
	world_rect = Rect2i(mn, mx - mn)

func _exit_to(room_data: Dictionary, to_id: String, side: String) -> Dictionary:
	for f in room_data["exits"]:
		if str(f["to"]) == to_id and str(f["side"]) == side:
			return f
	return {}

func _center(id: String) -> Vector2:
	var p: Vector2i = layout_pos[id]
	var sz := Vector2(float(rooms[id]["w"]), float(rooms[id]["h"]))
	return Vector2(p) + sz * 0.5

func _state(id: String) -> int:
	# 1 = visitada, 2 = vecina sin visitar (contorno), 0 = desconocida
	if visited.has(id):
		return 1
	for v in visited.keys():
		if not rooms.has(str(v)):
			continue
		for e in rooms[str(v)]["exits"]:
			if str(e["to"]) == id:
				return 2
	return 0

func _area() -> Rect2:
	return Rect2(0, TOP_H, VIEW.x, VIEW.y - TOP_H - BOT_H)

func _cam_for(id: String) -> Vector2:
	var area := _area()
	var s := _s()
	var mapw := Vector2(world_rect.size) * s
	var target := area.get_center() - (_center(id) - Vector2(world_rect.position)) * s
	if mapw.x > area.size.x:
		target.x = clampf(target.x, area.end.x - mapw.x, area.position.x)
	else:
		target.x = area.get_center().x - mapw.x * 0.5
	if mapw.y > area.size.y:
		target.y = clampf(target.y, area.end.y - mapw.y, area.position.y)
	else:
		target.y = area.get_center().y - mapw.y * 0.5
	return target

# ------------------------------------------------------------------ textura del mundo
func _build_texture() -> void:
	var W := world_rect.size.x
	var H := world_rect.size.y
	var img := Image.create(maxi(W, 1), maxi(H, 1), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var floor_c := Color(0.09, 0.12, 0.22, 0.94)
	var hazard := Color("#c4574c")
	for id in layout_pos:
		var st := _state(str(id))
		if st != 1:
			continue
		var R: Dictionary = rooms[id]
		var p: Vector2i = layout_pos[id] - world_rect.position
		var rw := int(R["w"])
		var rh := int(R["h"])
		var zc: Color = ZONE_COLOR.get(str(R["zone"]), Color("#c8d2e8"))
		var stone := Color(0.27, 0.31, 0.45).lerp(zc, 0.32)
		var rows: Array = R["map"]
		for y in range(mini(rows.size(), rh)):
			var row := str(rows[y])
			for x in range(mini(row.length(), rw)):
				var ch := row[x]
				var col := floor_c
				if ch == "#" or ch == "X":
					col = stone
					if y == 0 or not _is_solid_char(rows, x, y - 1):
						col = stone.lightened(0.38)    # cara iluminada
					elif not _is_solid_char(rows, x, y + 1):
						col = stone.darkened(0.2)      # sombra inferior
				elif ch == "=":
					col = stone.lightened(0.25)
				elif ch == "^":
					col = hazard
				img.set_pixel(p.x + x, p.y + y, col)
	_add_details(img)
	_make_glow(img)
	_tex = ImageTexture.create_from_image(img)

func _is_solid_char(rows: Array, x: int, y: int) -> bool:
	if y < 0 or y >= rows.size():
		return false
	var row := str(rows[y])
	if x < 0 or x >= row.length():
		return false
	return row[x] == "#" or row[x] == "X"

func _center_screen(id: String) -> Vector2:
	# centro de una sala en pantalla, con la camara ya fijada (destino)
	return _cam_target + (_center(id) - Vector2(world_rect.position)) * _s()

## Polilla compañera: vuela hasta la sala del cursor y deja un rastro de polvo.
func _update_moth(delta: float) -> void:
	var goal := _moth
	if cursor != "" and layout_pos.has(cursor):
		goal = _center_screen(cursor) + Vector2(8.0, -10.0)
	goal += Vector2(sin(_t * 2.3) * 2.5, cos(_t * 1.7) * 1.8)
	var prev := _moth
	_moth = _moth.lerp(goal, 1.0 - exp(-delta * 7.0))
	var v := (_moth - prev) / maxf(delta, 0.0001)
	if v.length() > 25.0 or (_moth_trail.size() > 0 and randf() < 0.3):
		_moth_trail.append([_moth, 0.0])
	for p in _moth_trail:
		p[1] += delta
	while _moth_trail.size() > 0 and float(_moth_trail[0][1]) > 0.7:
		_moth_trail.pop_front()
	while _moth_trail.size() > 16:
		_moth_trail.pop_front()

## Fondo desenfocado: degradado, luz lejana, particulas de bokeh y viñeta.
func _draw_backdrop() -> void:
	var b := _bg
	# paralaje: las siluetas se mueven mas despacio que el mapa
	var bw := VIEW.x * 1.25
	b.draw_rect(Rect2(Vector2.ZERO, VIEW), Color("#070a14"))
	var ox := fposmod(-_cam.x * 0.12, bw)
	# dos mosaicos que cubren [0, VIEW.x) sin huecos para cualquier ox en [0, bw)
	for x0 in [ox - bw, ox]:
		b.draw_texture_rect(_bg_tex, Rect2(x0, -6, bw, VIEW.y + 12), false)
	# capa cercana: mismas siluetas, mas rapidas y apenas visibles
	var ox2 := fposmod(-_cam.x * 0.3, bw)
	for x0 in [ox2 - bw, ox2]:
		b.draw_texture_rect(_bg_tex, Rect2(x0, 10, bw * 1.15, VIEW.y), false, Color(0.7, 0.75, 0.95, 0.22))
	# esporas que flotan en el aire
	for i in 14:
		var sx := fposmod(float(i) * 37.0 + _t * (4.0 + float(i % 4)), VIEW.x)
		var sy := fposmod(float(i) * 23.0 + sin(_t * 0.6 + float(i)) * 6.0, VIEW.y)
		b.draw_circle(Vector2(sx, sy), 0.9, Color(0.75, 0.85, 1.0, 0.18))
	if _glow_tex != null:
		b.draw_texture_rect(_glow_tex, Rect2(_cam, Vector2(world_rect.size) * _s()), false,
				Color(1, 1, 1, 0.85))
	# bokeh: motas grandes y suaves
	for m in _motes:
		var x := fposmod(float(m[0]) + sin(_t * float(m[4]) + float(m[3])) * 14.0, VIEW.x)
		var y := fposmod(float(m[1]) + cos(_t * float(m[4]) * 0.7 + float(m[3])) * 9.0, VIEW.y)
		var r: float = m[2]
		var tw := 0.5 + 0.5 * sin(_t * 1.3 + float(m[3]) * 2.0)
		for k in range(3):
			b.draw_circle(Vector2(x, y), r * (1.0 + k * 1.1), Color(1.0, 0.84, 0.55, 0.035 * tw))
	# onda de revelado desde la posicion de Lua
	var rr := _ripple * 460.0
	if _ripple < 1.4:
		var a := 1.0 - _ripple / 1.4
		b.draw_arc(_ripple_origin, rr, 0.0, TAU, 64, Color(1.0, 0.86, 0.55, 0.45 * a), 2.0)
		b.draw_arc(_ripple_origin, rr * 0.8, 0.0, TAU, 64, Color(1.0, 0.86, 0.55, 0.15 * a), 4.0)
	# viñeta escalonada
	for k in range(8):
		var ins := k * 3.0
		b.draw_rect(Rect2(ins, ins, VIEW.x - ins * 2.0, VIEW.y - ins * 2.0),
				Color(0, 0, 0, 0.06), false, 3.0)

## Texto legible sobre el CRT: sombra oscura de 1 px y posicion alineada a pixel.
func _txt(c: Control, font: Font, pos: Vector2, text: String, align: HorizontalAlignment,
		width: float, size: int, col: Color) -> void:
	var p := Vector2(roundf(pos.x), roundf(pos.y))
	var shadow := Color(0.0, 0.01, 0.03, 0.92)
	c.draw_string(font, p + Vector2(1, 1), text, align, width, size, shadow)
	c.draw_string(font, p, text, align, width, size, col)

func _hash_tile(x: int, y: int, k: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663) ^ k) % 97

## Detalles pequeños del terreno: hierba, goteras, vetas y polvo en el aire.
func _add_details(img: Image) -> void:
	_marks.clear()
	var H := img.get_height()
	for id in layout_pos:
		var sid := str(id)
		if not visited.has(sid):
			continue
		var R: Dictionary = rooms[sid]
		var p: Vector2i = layout_pos[id] - world_rect.position
		var rw := int(R["w"])
		var rh := int(R["h"])
		var rows: Array = R["map"]
		var zone := str(R["zone"])
		var zc: Color = ZONE_COLOR.get(zone, Color("#c8d2e8"))
		var stone := Color(0.27, 0.31, 0.45).lerp(zc, 0.32)
		var k := sid.hash()
		var tuft := zc.lightened(0.35) if zone == "jardin" else stone.lightened(0.55)
		for y in range(mini(rows.size(), rh)):
			var row := str(rows[y])
			for x in range(mini(row.length(), rw)):
				var solid := _is_solid_char(rows, x, y)
				var v := _hash_tile(x, y, k)
				var gx := p.x + x
				var gy := p.y + y
				var air_up := y - 1 >= 0 and not _is_solid_char(rows, x, y - 1)
				var air_dn := gy + 1 < H and not _is_solid_char(rows, x, y + 1)
				if solid:
					# textura base de piedra
					if v >= 58 and v < 62:
						img.set_pixel(gx, gy, stone.lightened(0.14))
					if v >= 62 and v < 64:
						img.set_pixel(gx, gy, stone.darkened(0.12))
					if air_up and v < 20:
						img.set_pixel(gx, gy - 1, tuft)
					# grietas y manchas en la piedra
					if v >= 100 and v < 102:
						img.set_pixel(gx, gy, stone.darkened(0.3))
						if x + 1 < rw and _is_solid_char(rows, x + 1, y):
							img.set_pixel(gx + 1, gy, stone.darkened(0.22))
					elif v >= 102 and v < 104:
						img.set_pixel(gx, gy, stone.lightened(0.08))
					if air_dn and zone == "jardin" and v >= 106 and v < 109:
						img.set_pixel(gx, gy + 1, zc.darkened(0.15))              # musgo colgante
					if air_dn and (zone == "cuna" or zone == "sal") and v == 110 and gy + 1 < H:
						_marks.append([gx, gy + 1, 5, float(v)])                  # gota que cae
					if air_dn and v >= 40 and v < 46:
						img.set_pixel(gx, gy + 1, stone.darkened(0.35))
					# detalles de cada zona
					match zone:
						"cuna":
							if air_dn and v == 3 and x % 3 == 1:
								# farol colgado del techo: brillo dorado y pabilo
								img.set_pixel(gx, gy + 1, Color(1.0, 0.82, 0.45))
								if gy + 2 < H:
									img.set_pixel(gx, gy + 2, Color(0.55, 0.42, 0.3))
								_marks.append([gx, gy + 1, 0, float(v)])
							elif air_up and v >= 88 and v < 91:
								img.set_pixel(gx, gy - 1, stone.lightened(0.45))   # guijarro
						"jardin":
							if air_dn and v >= 80 and v < 84:
								# liana que cuelga
								img.set_pixel(gx, gy + 1, zc.darkened(0.2))
								if gy + 2 < H and v != 81:
									img.set_pixel(gx, gy + 2, zc.darkened(0.35))
							elif air_up and v >= 92 and v < 95:
								img.set_pixel(gx, gy - 1, zc.lightened(0.2))       # hierba alta
								img.set_pixel(gx - 1 if gx > 0 else gx, gy - 1, zc)
						"sal":
							if air_up and v >= 30 and v < 34:
								img.set_pixel(gx, gy - 1, Color(0.95, 0.93, 0.88))   # cristal de sal
								_marks.append([gx, gy - 1, 1, float(v)])
							elif air_dn and v >= 66 and v < 68:
								img.set_pixel(gx, gy + 1, Color(0.8, 0.78, 0.7))     # sal que gotea
						"corazon":
							if air_up and v >= 70 and v < 73:
								img.set_pixel(gx, gy - 1, Color(0.85, 0.3, 0.3))     # cristal rojo
								if gy - 2 >= 0:
									img.set_pixel(gx, gy - 2, Color(0.95, 0.5, 0.45))
								_marks.append([gx, gy - 1, 2, float(v)])
				else:
					if zone == "corazon" and v == 0:
						img.set_pixel(gx, gy, Color(zc.r, zc.g, zc.b, 0.55))   # particula en el aire
					elif zone == "jardin" and v == 1:
						_marks.append([gx, gy, 3, float(v)])                   # luciernaga
					elif zone == "cuna" and v == 2:
						_marks.append([gx, gy, 4, float(v)])                   # polvo de luz

## Halo: terreno emborronado (media de vecinos), para que las salas brillen.
func _make_glow(img: Image) -> void:
	var W := img.get_width()
	var H := img.get_height()
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var r := 0.0
			var g := 0.0
			var b := 0.0
			var a := 0.0
			var n := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx := x + dx
					var yy := y + dy
					if xx < 0 or yy < 0 or xx >= W or yy >= H:
						continue
					var c := img.get_pixel(xx, yy)
					r += c.r * c.a
					g += c.g * c.a
					b += c.b * c.a
					a += c.a
					n += 1
			if a > 0.0:
				out.set_pixel(x, y, Color(r / a, g / a, b / a, minf(a / float(n) * 1.4, 1.0)))
	_glow_tex = ImageTexture.create_from_image(out)

# ------------------------------------------------------------------ dibujo
func _screen_of(tile: Vector2) -> Vector2:
	return _cam + (tile - Vector2(world_rect.position)) * _s()

func _screen_rect(id: String) -> Rect2:
	var R: Dictionary = rooms[id]
	var p := _screen_of(Vector2(layout_pos[id]))
	return Rect2(p, Vector2(float(R["w"]), float(R["h"])) * _s())

func _dashed_rect(r: Rect2, col: Color) -> void:
	var c := _root
	var step := 5.0
	var pts := [r.position, r.position + Vector2(r.size.x, 0), r.position + r.size,
			r.position + Vector2(0, r.size.y), r.position]
	for i in range(4):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var len := a.distance_to(b)
		var dir := (b - a) / maxf(len, 0.001)
		var d := 0.0
		while d < len:
			var e := minf(d + step * 0.6, len)
			c.draw_line(a + dir * d, a + dir * e, col, 1.0)
			d += step

func _draw_map() -> void:
	var c := _root
	var font: Font = Ui.font_main
	var soft: Font = Ui.font_soft
	var s := _s()

	# estrellas lejanas (el fondo lo pinta _bg, desenfocado)
	for i in _stars.size():
		var tw := 0.25 + 0.2 * sin(_t * 1.7 + float(i) * 1.3)
		c.draw_rect(Rect2(_stars[i], Vector2(1, 1)), Color(0.7, 0.78, 1.0, tw))

	# halo de cada zona explorada
	var zone_sum := {}
	var zone_n := {}
	for id in visited.keys():
		if not layout_pos.has(str(id)):
			continue
		var z := str(rooms[str(id)]["zone"])
		zone_sum[z] = zone_sum.get(z, Vector2.ZERO) + _screen_rect(str(id)).get_center()
		zone_n[z] = int(zone_n.get(z, 0)) + 1
	for z in zone_sum.keys():
		var center: Vector2 = zone_sum[z] / float(zone_n[z])
		var zc: Color = ZONE_COLOR.get(z, Color.WHITE)
		for k in range(4):
			c.draw_circle(center, (90.0 - k * 18.0) * s * 0.5, Color(zc.r, zc.g, zc.b, 0.025))

	# terreno de las salas
	if _tex:
		c.draw_texture_rect(_tex, Rect2(_cam, Vector2(world_rect.size) * s), false)
	# onda de revelado: las salas se encienden segun la distancia a Lua
	if _ripple < 1.2:
		var rr := _ripple * 460.0
		for id in visited.keys():
			var sid0 := str(id)
			if not layout_pos.has(sid0):
				continue
			var r0 := _screen_rect(sid0)
			var d := r0.get_center().distance_to(_ripple_origin)
			var reveal := clampf((rr - d) / 90.0, 0.0, 1.0)
			if reveal < 1.0:
				c.draw_rect(r0, Color(0.04, 0.05, 0.1, 1.0 - reveal), true)

	# marco de cada sala visitada y flechas hacia lo desconocido
	for id in visited.keys():
		var sid := str(id)
		if not layout_pos.has(sid):
			continue
		var r := _screen_rect(sid)
		var zc: Color = ZONE_COLOR.get(str(rooms[sid]["zone"]), Color.WHITE)
		c.draw_rect(r, Color(zc.r, zc.g, zc.b, 0.55), false, 1.0)
		# remaches en las esquinas
		for corner in [r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2),
				Vector2(r.position.x + 2, r.end.y - 2), r.end - Vector2(2, 2)]:
			c.draw_rect(Rect2(corner, Vector2(1, 1)), Color(zc.r, zc.g, zc.b, 0.45))
		for e in rooms[sid]["exits"]:
			var to := str(e["to"])
			if not layout_pos.has(to):
				continue
			var mid := (float(e["r0"]) + float(e["r1"]) + 1.0) * 0.5 * s * 16.0 / 16.0
			if visited.has(to):
				# paso abierto entre dos salas conocidas: una muesca brillante en el marco
				var sd := str(e["side"])
				var a0 := r.position
				var a1 := r.position
				match sd:
					"right": a0 = Vector2(r.end.x, r.position.y + mid); a1 = a0 + Vector2(0, 0)
					"left": a0 = Vector2(r.position.x, r.position.y + mid)
					"up": a0 = Vector2(r.position.x + mid, r.position.y)
					"down": a0 = Vector2(r.position.x + mid, r.end.y)
				var perp := Vector2(0, 1) if sd == "right" or sd == "left" else Vector2(1, 0)
				c.draw_line(a0 - perp * 3.0, a0 + perp * 3.0, Color(zc.r, zc.g, zc.b, 0.9), 1.0)
				continue
			var side := str(e["side"])
			var at := r.position
			var dir := Vector2.ZERO
			match side:
				"right": at = Vector2(r.end.x, r.position.y + mid); dir = Vector2(1, 0)
				"left": at = Vector2(r.position.x, r.position.y + mid); dir = Vector2(-1, 0)
				"up": at = Vector2(r.position.x + mid, r.position.y); dir = Vector2(0, -1)
				"down": at = Vector2(r.position.x + mid, r.end.y); dir = Vector2(0, 1)
			var n := Vector2(-dir.y, dir.x)
			var pulse := 2.0 + sin(_t * 4.0) * 0.8
			var tip := at + dir * pulse
			c.draw_colored_polygon(PackedVector2Array([tip + dir * 3.0, tip + n * 3.0 - dir * 2.0,
					tip - n * 3.0 - dir * 2.0]), Color(GOLD.r, GOLD.g, GOLD.b, 0.85))

	# detalles animados: faroles que laten, luciernagas, cristales que brillan
	for m in _marks:
		var tp := Vector2(float(m[0]) + 0.5, float(m[1]) + 0.5)
		var sp := _screen_of(tp)
		var ph := float(m[3]) * 0.37
		match int(m[2]):
			0:
				var pulse := 0.5 + 0.5 * sin(_t * 2.2 + ph)
				c.draw_circle(sp, 3.0 + pulse * 1.5, Color(1.0, 0.8, 0.4, 0.08 + 0.07 * pulse))
				c.draw_circle(sp, 1.0, Color(1.0, 0.9, 0.6, 0.6 + 0.4 * pulse))
			1, 2:
				var tw := pow(maxf(0.0, sin(_t * 2.6 + ph * 3.0)), 6.0)
				var col := Color(1.0, 0.95, 0.9, tw) if int(m[2]) == 1 else Color(1.0, 0.6, 0.6, tw)
				if tw > 0.02:
					c.draw_line(sp + Vector2(-2, 0), sp + Vector2(2, 0), col, 1.0)
					c.draw_line(sp + Vector2(0, -2), sp + Vector2(0, 2), col, 1.0)
			3:
				var fp := sp + Vector2(sin(_t * 1.3 + ph) * 4.0, cos(_t * 0.9 + ph * 1.7) * 3.0)
				var fl := 0.3 + 0.7 * pow(maxf(0.0, sin(_t * 3.1 + ph * 2.0)), 2.0)
				c.draw_circle(fp, 2.5, Color(0.9, 1.0, 0.5, 0.08 * fl))
				c.draw_circle(fp, 0.8, Color(0.95, 1.0, 0.6, 0.9 * fl))
			5:
				var cyc := fposmod(_t * 0.9 + ph, 2.6)
				if cyc < 0.9:
					c.draw_circle(sp + Vector2(0, cyc * 9.0), 0.7, Color(0.7, 0.85, 1.0, 0.7 * (1.0 - cyc / 0.9)))
			4:
				var dp := sp + Vector2(sin(_t * 0.7 + ph) * 6.0, -fposmod(_t * 6.0 + ph * 9.0, 14.0))
				c.draw_circle(dp, 0.7, Color(1.0, 0.9, 0.6, 0.5 * (1.0 - fposmod(_t * 6.0 + ph * 9.0, 14.0) / 14.0)))

	# marcadores de lo que queda por encontrar en salas visitadas
	for id in visited.keys():
		var sid1 := str(id)
		if not layout_pos.has(sid1):
			continue
		var r1 := _screen_rect(sid1)
		if Story.MEM_BY_ROOM.has(sid1):
			for m in Story.MEM_BY_ROOM[sid1]:
				if not GS.memories.has(m):
					var dp := r1.position + Vector2(5, 6)
					var pw := 0.6 + 0.4 * sin(_t * 2.0 + float(m) * 1.1)
					c.draw_circle(dp, 5.0, Color(0.7, 0.85, 1.0, 0.08 * pw))
					c.draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -3.5), dp + Vector2(3.5, 0),
							dp + Vector2(0, 3.5), dp + Vector2(-3.5, 0)]), Color(0.85, 0.92, 1.0, 0.9))
					c.draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -1.5), dp + Vector2(1.5, 0),
							dp + Vector2(0, 1.5), dp + Vector2(-1.5, 0)]), Color(1.0, 1.0, 1.0, pw))
					break
		if Story.TAB_BY_ROOM.has(sid1):
			for t in Story.TAB_BY_ROOM[sid1]:
				if not GS.tablets.has(t):
					var tp := r1.position + Vector2(r1.size.x - 7, 5)
					c.draw_rect(Rect2(tp - Vector2(1, 1), Vector2(5, 5)), Color(0.03, 0.04, 0.08, 0.8), true)
					c.draw_rect(Rect2(tp - Vector2(1, 1), Vector2(5, 5)), Color(GOLD.r, GOLD.g, GOLD.b, 0.95), false, 1.0)
					c.draw_rect(Rect2(tp + Vector2(1, 1), Vector2(1, 1)), Color(GOLD.r, GOLD.g, GOLD.b, 0.95))
					break

	# vecinas sin visitar: contorno punteado
	for id in layout_pos:
		var sid := str(id)
		if _state(sid) == 2:
			_dashed_rect(_screen_rect(sid).grow(1.0), Color(0.6, 0.66, 0.85, 0.5))

	# nombres de zona sobre su primera sala explorada
	var seen_zone := {}
	for id in visited.keys():
		var sid := str(id)
		if not layout_pos.has(sid):
			continue
		var z := str(rooms[sid]["zone"])
		if seen_zone.has(z):
			continue
		seen_zone[z] = true
		var zc: Color = ZONE_COLOR.get(z, Color.WHITE)
		var in_cursor := str(rooms[cursor]["zone"]) == z if cursor != "" else false
		var a := 1.0 if in_cursor else 0.8
		var title := z.to_upper()
		if Story.EPISODES.has(z):
			title = str(Story.EPISODES[z]["title"]).to_upper()
		var r := _screen_rect(sid)
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var lp_ := r.position + Vector2(0, -4)
		c.draw_rect(Rect2(lp_ + Vector2(-2, -9), Vector2(tw + 4, 11)), Color(0.03, 0.04, 0.08, 0.7 * a))
		_txt(c, font, lp_, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(zc.r, zc.g, zc.b, a))

	# banco de luz
	if visited.has(bench_room) and layout_pos.has(bench_room):
		var bp := _screen_of(Vector2(layout_pos[bench_room]) + bench_pos / 16.0)
		var pulse := 0.6 + 0.4 * sin(_t * 3.0)
		c.draw_circle(bp, 7.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.12 * pulse))
		c.draw_circle(bp, 4.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.25))
		c.draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -3), bp + Vector2(3, 0),
				bp + Vector2(0, 3), bp + Vector2(-3, 0)]), Color(GOLD.r, GOLD.g, GOLD.b, pulse))

	# Lua: anillo que respira y punto
	if layout_pos.has(current) and visited.has(current):
		var lp := _screen_of(Vector2(layout_pos[current]) + local_pos / 16.0)
		var ring := 4.0 + sin(_t * 4.0) * 1.2
		c.draw_arc(lp, ring, 0.0, TAU, 20, Color(1.0, 0.92, 0.7, 0.8), 1.0)
		c.draw_circle(lp, 2.2, Color(1.0, 0.97, 0.85))

	# cursor: esquinas que laten
	if cursor != "" and layout_pos.has(cursor):
		var r := _screen_rect(cursor).grow(3.0)
		var k := 5.0 + sin(_t * 6.0) * 1.0
		var col := Color(GOLD.r, GOLD.g, GOLD.b, 0.95)
		for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var sx := 1.0 if corner.x <= r.get_center().x else -1.0
			var sy := 1.0 if corner.y <= r.get_center().y else -1.0
			c.draw_line(corner, corner + Vector2(sx * k, 0), col, 1.0)
			c.draw_line(corner, corner + Vector2(0, sy * k), col, 1.0)

	# rastro de polvo y polilla compañera
	for p in _moth_trail:
		var age := float(p[1])
		c.draw_circle(p[0], 0.9, Color(1.0, 0.9, 0.6, 0.6 * (1.0 - age / 0.7)))
	var flap := sin(_t * 34.0) * 0.5 + 0.5
	c.draw_circle(_moth, 6.0, Color(1.0, 0.85, 0.5, 0.1))
	c.draw_line(_moth + Vector2(0, -1), _moth + Vector2(-2, -4), Color(0.8, 0.75, 0.95, 0.9), 1.0)
	c.draw_line(_moth + Vector2(0, -1), _moth + Vector2(2, -4), Color(0.8, 0.75, 0.95, 0.9), 1.0)
	c.draw_colored_polygon(PackedVector2Array([_moth, _moth + Vector2(-4, -1 - flap * 3.5), _moth + Vector2(-3, 1.5)]),
			Color(0.82, 0.78, 1.0, 0.9))
	c.draw_colored_polygon(PackedVector2Array([_moth, _moth + Vector2(4, -1 - flap * 3.5), _moth + Vector2(3, 1.5)]),
			Color(0.82, 0.78, 1.0, 0.9))
	c.draw_circle(_moth, 1.2, Color(1.0, 0.95, 0.8))

	# marco y barras
	c.draw_rect(Rect2(0, 0, VIEW.x, TOP_H), Color(0.03, 0.04, 0.08))
	c.draw_rect(Rect2(0, VIEW.y - BOT_H, VIEW.x, BOT_H), Color(0.03, 0.04, 0.08))
	c.draw_line(Vector2(0, TOP_H), Vector2(VIEW.x, TOP_H), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 1.0)
	c.draw_line(Vector2(0, VIEW.y - BOT_H), Vector2(VIEW.x, VIEW.y - BOT_H), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 1.0)
	c.draw_rect(Rect2(2, 2, VIEW.x - 4, VIEW.y - 4), Color(GOLD.r, GOLD.g, GOLD.b, 0.25), false, 1.0)

	# leyenda de iconos: arriba a la izquierda, semitransparente
	var lx := 8.0
	var ly := TOP_H + 6.0
	var lh := 6.0 * 9.0 + 4.0
	c.draw_rect(Rect2(lx - 4, ly - 4, 102, lh + 2), Color(0.03, 0.04, 0.08, 0.78), true)
	c.draw_rect(Rect2(lx - 4, ly - 4, 102, lh + 2), Color(GOLD.r, GOLD.g, GOLD.b, 0.35), false, 1.0)
	var ic := lx + 3.0
	var lab_c := Color(0.86, 0.9, 1.0)
	# 0: recuerdo (rombo azul con brillo)
	var y := ly + 4.0
	c.draw_circle(Vector2(ic, y), 4.0, Color(0.7, 0.85, 1.0, 0.12))
	c.draw_colored_polygon(PackedVector2Array([Vector2(ic, y - 3.0), Vector2(ic + 3.0, y), Vector2(ic, y + 3.0), Vector2(ic - 3.0, y)]), Color(0.85, 0.92, 1.0, 0.95))
	_txt(c, soft, Vector2(lx + 12.0, y - 4.0), "RECUERDO", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lab_c)
	# 1: tablilla (cuadrado dorado con punto)
	y += 9.0
	c.draw_rect(Rect2(Vector2(ic - 3.0, y - 3.0), Vector2(6, 6)), Color(0.03, 0.04, 0.08, 0.8), true)
	c.draw_rect(Rect2(Vector2(ic - 3.0, y - 3.0), Vector2(6, 6)), Color(GOLD.r, GOLD.g, GOLD.b, 0.95), false, 1.0)
	c.draw_rect(Rect2(Vector2(ic - 0.5, y - 0.5), Vector2(2, 2)), Color(GOLD.r, GOLD.g, GOLD.b, 0.95))
	_txt(c, soft, Vector2(lx + 12.0, y - 4.0), "TABLILLA", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lab_c)
	# 2: banco de luz (dorado, pulsa)
	y += 9.0
	var bpulse := 0.6 + 0.4 * sin(_t * 3.0)
	c.draw_circle(Vector2(ic, y), 4.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.15 * bpulse))
	c.draw_colored_polygon(PackedVector2Array([Vector2(ic, y - 3.0), Vector2(ic + 3.0, y), Vector2(ic, y + 3.0), Vector2(ic - 3.0, y)]), Color(GOLD.r, GOLD.g, GOLD.b, bpulse))
	_txt(c, soft, Vector2(lx + 12.0, y - 4.0), "BANCO DE LUZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lab_c)
	# 3: Lua (anillo y punto)
	y += 9.0
	c.draw_arc(Vector2(ic, y), 3.5, 0.0, TAU, 14, Color(1.0, 0.92, 0.7, 0.9), 1.0)
	c.draw_circle(Vector2(ic, y), 1.4, Color(1.0, 0.97, 0.85))
	_txt(c, soft, Vector2(lx + 12.0, y - 4.0), "LUA", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lab_c)
	# 4: sala sin visitar (contorno punteado)
	y += 9.0
	_dashed_rect(Rect2(Vector2(ic - 4.0, y - 3.0), Vector2(8, 6)), Color(0.6, 0.66, 0.85, 0.7))
	_txt(c, soft, Vector2(lx + 12.0, y - 4.0), "SIN VISITAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lab_c)
	# 5: salida abierta (muesca dorada)
	y += 9.0
	c.draw_line(Vector2(ic - 3.0, y), Vector2(ic + 3.0, y), Color(GOLD.r, GOLD.g, GOLD.b, 0.95), 1.0)
	_txt(c, soft, Vector2(lx + 12.0, y - 4.0), "SALIDA", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lab_c)

	# cabecera
	_txt(c, Ui.font_bold, Vector2(10, 13), "MAPA", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, GOLD)
	_txt(c, Ui.font_bold, Vector2(56, 13), "SALAS %d / %d" % [visited.size(), layout_pos.size()],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Ui.DIM)
	_txt(c, soft, Vector2(VIEW.x - 170, 14), "R: zoom  ·  M: cerrar",
			HORIZONTAL_ALIGNMENT_RIGHT, 160, 16, Color(0.78, 0.82, 0.94))

	# pie: sala seleccionada, zona y progreso
	var y0 := VIEW.y - BOT_H
	if cursor != "" and rooms.has(cursor):
		var R2: Dictionary = rooms[cursor]
		var known := visited.has(cursor)
		var zone_key := str(R2["zone"])
		var zone_title := zone_key.to_upper()
		if Story.EPISODES.has(zone_key):
			zone_title = str(Story.EPISODES[zone_key]["title"]).to_upper()
		var zc: Color = ZONE_COLOR.get(zone_key, Ui.PALE)
		var name_txt := str(R2["name"]) if known else "???"
		_txt(c, Ui.font_bold, Vector2(10, y0 + 13), name_txt, HORIZONTAL_ALIGNMENT_LEFT, 260, 8, Ui.PALE)
		_txt(c, font, Vector2(VIEW.x - 230, y0 + 13), zone_title, HORIZONTAL_ALIGNMENT_RIGHT, 220, 8, zc)
		# progreso de la zona: una casilla por sala
		var zone_ids: Array = []
		for id in layout_pos:
			if str(rooms[id]["zone"]) == zone_key:
				zone_ids.append(str(id))
		zone_ids.sort()
		var px := VIEW.x - 10.0 - float(zone_ids.size()) * 6.0
		for i in zone_ids.size():
			var got := visited.has(zone_ids[i])
			var box := Rect2(px + float(i) * 6.0, y0 + 18, 4, 4)
			c.draw_rect(box, Color(zc.r, zc.g, zc.b, 0.9) if got else Color(0.4, 0.45, 0.6, 0.6), got)
		if known:
			_txt(c, soft, Vector2(10, y0 + 30), str(R2.get("subtitle", "")), HORIZONTAL_ALIGNMENT_LEFT, 364, 16, Color(0.84, 0.87, 0.96))
