class_name Room
extends Node2D
## Construye una sala a partir de su mapa ASCII: fondo, terreno, colisiones y entidades.

const TILE := 16
const LAYER_WORLD := 1
const LAYER_ENEMY := 4

var data: Dictionary = {}
var rows: Array = []
var w: int = 0
var h: int = 0
var zone: String = "cuna"
var room_id: String = ""
var player_spawn := Vector2(64, 64)
var exits: Array = []
var interactables: Array = []
var enemies: Array = []
var gates: Array = []
var hazards: Array[Rect2] = []
var secret_walls: Array = []
var vases: Array = []
var world: Node = null
var bg_root: Node2D
var terrain_sprite: Sprite2D
var body: StaticBody2D

func build(room_data: Dictionary, world_ref: Node) -> void:
	data = room_data
	world = world_ref
	room_id = str(data.get("id", "?"))
	rows = data.get("map", [])
	h = rows.size()
	w = 0
	for r in rows:
		w = maxi(w, str(r).length())
	zone = str(data.get("zone", "cuna"))
	exits = data.get("exits", [])
	name = room_id
	_build_background()
	_build_terrain()
	_build_deco()
	_build_ambient()
	_build_fx()
	_scan_entities()

func _build_background() -> void:
	bg_root = Node2D.new()
	bg_root.z_index = -20
	add_child(bg_root)
	for i in 3:
		var s := Sprite2D.new()
		s.texture = Art.bg(zone, i)
		s.centered = false
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, maxf(w * TILE, 512), 216)
		s.z_index = -20 + i
		s.set_meta("layer", i)
		bg_root.add_child(s)

## desplazamiento de parallax segun la camara
func update_parallax(cam_center: Vector2) -> void:
	if bg_root == null:
		return
	var children := bg_root.get_children()
	for i in children.size():
		var s: Sprite2D = children[i]
		var f: float = [0.22, 0.45, 0.72][mini(i, 2)]
		s.position = Vector2(cam_center.x * f - 192 * f, cam_center.y * (f * 0.35) - 20 * f)

func _tile_char(x: int, y: int) -> String:
	if y < 0 or y >= h:
		return "#"
	var row := str(rows[y])
	if x < 0 or x >= row.length():
		return "#"
	return row[x]

func is_solid_tile(x: int, y: int) -> bool:
	var c := _tile_char(x, y)
	return c == "#" or c == "X"

func is_solid_at(pos: Vector2) -> bool:
	return is_solid_tile(int(floor(pos.x / TILE)), int(floor(pos.y / TILE)))

func is_hazard_at(pos: Vector2) -> bool:
	return _tile_char(int(floor(pos.x / TILE)), int(floor(pos.y / TILE))) == "^"

func _build_terrain() -> void:
	var img := Image.create(w * TILE, h * TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var atlas_tex := Art.tileset(zone)
	var atlas: Image = atlas_tex.get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var spike_tex := Art.proto("spike.png")
	var spike_img: Image = spike_tex.get_image()
	if spike_img.is_compressed():
		spike_img.decompress()
	for y in h:
		for x in w:
			var c := _tile_char(x, y)
			if c == "#":
				var mask := 0
				if _tile_char(x, y - 1) != "#": mask |= 1
				if _tile_char(x + 1, y) != "#": mask |= 2
				if _tile_char(x, y + 1) != "#": mask |= 4
				if _tile_char(x - 1, y) != "#": mask |= 8
				var src := Rect2i((mask % 4) * TILE, (mask / 4) * TILE, TILE, TILE)
				img.blit_rect(atlas, src, Vector2i(x * TILE, y * TILE))
			elif c == "=":
				# plataforma atravesable: se dibuja el borde superior de la piedra (la colision
				# empieza 1 px bajo la fila, igual que el dibujo)
				img.blit_rect(atlas, Rect2i(TILE, 0, TILE, 6), Vector2i(x * TILE, y * TILE + 1))
			elif c == "^":
				img.blit_rect(spike_img, Rect2i(0, 0, TILE, TILE), Vector2i(x * TILE, y * TILE))
				hazards.append(Rect2(x * TILE + 2, y * TILE + 6, TILE - 4, TILE - 6))
	terrain_sprite = Sprite2D.new()
	terrain_sprite.texture = ImageTexture.create_from_image(img)
	terrain_sprite.centered = false
	terrain_sprite.z_index = -5
	add_child(terrain_sprite)
	_build_collisions()

func _build_collisions() -> void:
	body = StaticBody2D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	# rectangulos fusionados por fila y luego en vertical
	var rects: Array[Rect2i] = []
	for y in h:
		var x := 0
		while x < w:
			if _tile_char(x, y) == "#" and _tile_char(x - 1, y) != "#" or (x == 0 and _tile_char(x, y) == "#"):
				if _tile_char(x, y) != "#":
					x += 1
					continue
				var x2 := x
				while x2 < w and _tile_char(x2, y) == "#":
					x2 += 1
				rects.append(Rect2i(x, y, x2 - x, 1))
				x = x2
			else:
				x += 1
	# fusion vertical de rectangulos contiguos iguales
	var merged: Array[Rect2i] = []
	for r in rects:
		var done := false
		for i in merged.size():
			var m := merged[i]
			if m.position.x == r.position.x and m.size.x == r.size.x and m.position.y + m.size.y == r.position.y:
				merged[i] = Rect2i(m.position.x, m.position.y, m.size.x, m.size.y + 1)
				done = true
				break
		if not done:
			merged.append(r)
	for r in merged:
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(r.size.x * TILE, r.size.y * TILE)
		cs.shape = shape
		cs.position = Vector2(r.position.x * TILE + r.size.x * TILE * 0.5,
			r.position.y * TILE + r.size.y * TILE * 0.5)
		body.add_child(cs)
	# plataformas atravesables
	for y in h:
		var x := 0
		while x < w:
			if _tile_char(x, y) == "=":
				var x2 := x
				while x2 < w and _tile_char(x2, y) == "=":
					x2 += 1
				var cs := CollisionShape2D.new()
				var shape := RectangleShape2D.new()
				shape.size = Vector2((x2 - x) * TILE, 6)
				cs.shape = shape
				cs.position = Vector2(x * TILE + (x2 - x) * TILE * 0.5, y * TILE + 4)
				cs.one_way_collision = true
				body.add_child(cs)
				var s := Art.sprite("particle")
				x = x2
			else:
				x += 1

func _scan_entities() -> void:
	var mem_ids: Array = Story.MEM_BY_ROOM.get(room_id, [])
	var tab_ids: Array = Story.TAB_BY_ROOM.get(room_id, [])
	var mi := 0
	var ti := 0
	for y in h:
		var row := str(rows[y])
		for x in row.length():
			var c := row[x]
			var center := Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5)
			match c:
				"P":
					player_spawn = Vector2(x * TILE + TILE * 0.5, y * TILE + TILE - 1)
				"1":
					_spawn_enemy("walker", center)
				"2":
					_spawn_enemy("flyer", center)
				"3":
					_spawn_enemy("spitter", center)
				"4":
					_spawn_enemy("guardian", Vector2(x * TILE + TILE * 0.5, y * TILE + TILE))
				"5":
					_spawn_boss(center)
				"m":
					_spawn_pickup("mota", center)
				"M":
					var mid: String = mem_ids[mi] if mi < mem_ids.size() else "m01"
					mi += 1
					_spawn_pickup("memory", center, mid)
				"W":
					_spawn_pickup("wings", center)
				"D":
					_spawn_pickup("dash", center)
				"H":
					_spawn_pickup("health", center)
				"B":
					_spawn_prop("bench", Vector2(x * TILE + TILE * 0.5, (y + 1) * TILE))
				"T":
					var tid: String = tab_ids[ti] if ti < tab_ids.size() else "t01"
					ti += 1
					_spawn_prop("tablet", center, tid)
				"v":
					_spawn_prop("vase", Vector2(x * TILE + TILE * 0.5, (y + 1) * TILE))
				"N":
					_spawn_prop("npc", Vector2(x * TILE + TILE * 0.5, (y + 1) * TILE), str(data.get("npc", "")))
				"X":
					_register_secret(x, y)

func _spawn_enemy(kind: String, pos: Vector2) -> void:
	var e := Enemy.new()
	e.setup(kind, pos, self)
	add_child(e)
	enemies.append(e)

func _spawn_boss(pos: Vector2) -> void:
	var b := Boss.new()
	b.setup(pos, self)
	add_child(b)
	enemies.append(b)

func _spawn_pickup(kind: String, pos: Vector2, id: String = "") -> void:
	var p := Pickup.new()
	p.setup(kind, pos, id, self)
	add_child(p)
	interactables.append(p)

func _spawn_prop(kind: String, pos: Vector2, id: String = "") -> void:
	var p := Prop.new()
	p.setup(kind, pos, id, self)
	add_child(p)
	interactables.append(p)

func _register_secret(x: int, y: int) -> void:
	# agrupa muros falsos contiguos creando un sprite y un cuerpo por celda
	var spr := Sprite2D.new()
	spr.texture = Art.proto("secret_wall.png")
	spr.centered = false
	spr.position = Vector2(x * TILE, y * TILE)
	spr.z_index = -4
	add_child(spr)
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(TILE, TILE)
	cs.shape = shape
	cs.position = Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5)
	body.add_child(cs)
	secret_walls.append({"spr": spr, "shape": cs, "tx": x, "ty": y})

## Devuelve los objetos que pueden recibir golpes en un area
func targets_in(rect: Rect2) -> Array:
	var out: Array = []
	for e in enemies:
		if is_instance_valid(e) and e.has_method("hurt_rect") and rect.intersects(e.hurt_rect()):
			out.append(e)
	return out

func hit_props(rect: Rect2) -> bool:
	var hit := false
	for v in vases.duplicate():
		if is_instance_valid(v) and rect.intersects(Rect2(v.global_position - Vector2(8, 14), Vector2(16, 16))):
			v.on_hit()
			hit = true
	return hit

func break_secret_walls_near(rect: Rect2) -> bool:
	var broke := false
	for i in range(secret_walls.size() - 1, -1, -1):
		var s: Dictionary = secret_walls[i]
		var cell := Rect2(s["tx"] * TILE, s["ty"] * TILE, TILE, TILE)
		if rect.intersects(cell):
			if is_instance_valid(s["spr"]):
				s["spr"].queue_free()
			if is_instance_valid(s["shape"]):
				s["shape"].queue_free()
			secret_walls.remove_at(i)
			_fx_at(Vector2(cell.position.x + 8, cell.position.y + 8))
			broke = true
	if broke:
		GS.count_stat("secrets")
		Au.sfx("secret")
	return broke

func _fx_at(pos: Vector2) -> void:
	if world and world.has_method("spawn_burst"):
		world.spawn_burst(pos, Color("#c8b8a8"), 14)

func room_size_px() -> Vector2:
	return Vector2(w * TILE, h * TILE)

# ------------------------------------------------------------------ detalles del mundo
## Props decorativos: solo ocupan celdas de aire (nunca colisiones ni pinchos).
var _lamps: Array = []       # Vector2 px de faroles colgados
var _sparks: Array = []      # Vector2 px de cristales que destellan
var _amb: Node2D = null
var _motes: Array = []       # [Vector2 px, velocidad, fase, radio]
var _amb_size := Vector2.ZERO

func _hv(x: int, y: int, k: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663) ^ k) % 97

func _air(x: int, y: int) -> bool:
	return not is_solid_tile(x, y) and _tile_char(x, y) != "^"

func _build_deco() -> void:
	var img := Image.create(w * TILE, h * TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := room_id.hash()
	var zc: Color = {"cuna": Color("#d9a23f"), "jardin": Color("#7fb47a"),
			"sal": Color("#d8c48a"), "corazon": Color("#c0584c")}.get(zone, Color.WHITE)
	var stone := Color(0.42, 0.46, 0.6)
	for y in h:
		for x in w:
			if not is_solid_tile(x, y):
				continue
			var v := _hv(x, y, k)
			var px := x * TILE
			var py := y * TILE
			# sobre el suelo: el aire esta encima del tile solido
			if _air(x, y - 1):
				var gx := px + 2 + (v % 11)
				var gy := py - 1
				match zone:
					"cuna":
						if v < 26:
							_put(img, gx, gy, stone.lightened(0.3))
							_put(img, gx + 1, gy, stone.lightened(0.15))
							_put(img, gx + 1, gy - 1, stone.lightened(0.4))
					"jardin":
						if v < 34:
							var g := zc.lightened(0.1)
							_put(img, gx, gy, zc.darkened(0.3))
							_put(img, gx + 1, gy, g)
							_put(img, gx + 1, gy - 1, g)
							_put(img, gx + 2, gy, zc.darkened(0.2))
							_put(img, gx + 3, gy - 1, g)
							_put(img, gx + 3, gy - 2, zc.lightened(0.3))
						elif v < 38:
							_put(img, gx + 2, gy, Color(0.95, 0.7, 0.85))   # flor
					"sal":
						if v < 30:
							var sc := Color(0.97, 0.95, 0.9)
							_put(img, gx, gy, sc)
							_put(img, gx + 1, gy, sc)
							_put(img, gx + 1, gy - 1, sc)
							_put(img, gx + 2, gy, Color(0.85, 0.85, 0.9))
							_put(img, gx + 1, gy - 2, sc)
							_sparks.append(Vector2(gx + 1, gy - 2))
					"corazon":
						if v < 30:
							var rc := Color(0.82, 0.25, 0.28)
							_put(img, gx, gy, rc.darkened(0.2))
							_put(img, gx + 1, gy, rc)
							_put(img, gx + 1, gy - 1, rc)
							_put(img, gx + 1, gy - 2, rc.lightened(0.3))
							_sparks.append(Vector2(gx + 1, gy - 2))
			# bajo el techo: colgantes
			if _air(x, y + 1):
				var hx := px + 3 + (v % 9)
				var hy := py + TILE
				match zone:
					"cuna":
						if v % 9 == 4 and x > 0 and x < w - 1:
							_put(img, px + 8, hy, Color(0.3, 0.22, 0.15))
							_put(img, px + 8, hy + 1, Color(0.3, 0.22, 0.15))
							for dy in range(2, 5):
								for dx in range(-1, 2):
									_put(img, px + 8 + dx, hy + dy, Color(1.0, 0.82, 0.45) if dy < 4 else Color(0.9, 0.6, 0.3))
							_lamps.append(Vector2(px + 8, hy + 3))
					"jardin":
						if v % 6 == 0:
							var vine := zc.darkened(0.3)
							for dy in range(0, 3 + v % 4):
								_put(img, hx + (dy / 3), hy + dy - 1, vine)
							_put(img, hx, hy + 2, zc.lightened(0.2))
					"sal":
						if v % 7 == 1:
							_put(img, hx, hy, Color(0.9, 0.92, 0.95, 0.9))
							_put(img, hx, hy + 1, Color(0.8, 0.85, 0.9, 0.7))
					"corazon":
						if v % 8 == 2:
							var rc2 := Color(0.7, 0.2, 0.26)
							_put(img, hx, hy, rc2)
							_put(img, hx, hy + 1, rc2)
							_put(img, hx, hy + 2, rc2.darkened(0.2))
							_sparks.append(Vector2(hx, hy + 1))
	var spr := Sprite2D.new()
	spr.texture = ImageTexture.create_from_image(img)
	spr.centered = false
	spr.z_index = -4
	add_child(spr)

func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

## Ambiente en primer plano: polvo, luciernagas, brasas y goteo, muy suave.
func _build_ambient() -> void:
	_amb_size = Vector2(w * TILE, h * TILE)
	var rng := RandomNumberGenerator.new()
	rng.seed = room_id.hash()
	var n := clampi(int(w * h / 18.0), 10, 60)
	_motes.clear()
	for i in n:
		_motes.append([Vector2(rng.randf() * _amb_size.x, rng.randf() * _amb_size.y),
				0.6 + rng.randf() * 1.6, rng.randf() * TAU, 0.5 + rng.randf() * 0.8])
	_amb = Node2D.new()
	_amb.z_index = 8
	add_child(_amb)
	_amb.draw.connect(_draw_ambient)
	set_process(true)

func _process(delta: float) -> void:
	if _amb != null:
		_amb.queue_redraw()
	if _fx != null:
		_fx.queue_redraw()
	if _fx_front != null:
		_fx_front.queue_redraw()
	_detail_sounds(delta)

func _draw_ambient() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var col := Color(1.0, 0.86, 0.55)
	match zone:
		"jardin": col = Color(0.85, 1.0, 0.55)
		"sal": col = Color(0.9, 0.93, 1.0)
		"corazon": col = Color(1.0, 0.45, 0.4)
	# particulas: flotan y tiemblan
	for m in _motes:
		var p: Vector2 = m[0]
		var ph: float = m[2]
		var sp: float = m[1]
		var x := fposmod(p.x + sin(t * 0.4 + ph) * 10.0 + t * sp * (3.0 if zone == "jardin" else 1.0), _amb_size.x)
		var y := fposmod(p.y + cos(t * 0.3 + ph) * 8.0 + (-t * sp * 2.0 if zone == "corazon" else t * sp * 0.6), _amb_size.y)
		var tw := 0.4 + 0.6 * pow(maxf(0.0, sin(t * 1.6 + ph * 2.0)), 2.0)
		_amb.draw_circle(Vector2(x, y), float(m[3]) * 1.6, Color(col.r, col.g, col.b, 0.05 * tw))
		_amb.draw_circle(Vector2(x, y), float(m[3]) * 0.6, Color(col.r, col.g, col.b, 0.35 * tw))
	# faroles que laten
	for l in _lamps:
		var pulse := 0.5 + 0.5 * sin(t * 2.4 + l.x * 0.1)
		_amb.draw_circle(l, 12.0, Color(1.0, 0.75, 0.35, 0.05 + 0.05 * pulse))
		_amb.draw_circle(l, 6.0, Color(1.0, 0.8, 0.4, 0.08 + 0.08 * pulse))
	# destellos de cristal y sal
	for sp2 in _sparks:
		var tw2 := pow(maxf(0.0, sin(t * 2.8 + sp2.x * 0.7)), 8.0)
		if tw2 > 0.03:
			var c2 := Color(1.0, 0.95, 0.9, tw2) if zone != "corazon" else Color(1.0, 0.5, 0.5, tw2)
			_amb.draw_line(sp2 + Vector2(-2, 0), sp2 + Vector2(2, 0), c2, 1.0)
			_amb.draw_line(sp2 + Vector2(0, -2), sp2 + Vector2(0, 2), c2, 1.0)

# ---------------------------------------------------------------------------
# Efectos de sala: goteo con salpicadura, rayos de luz, niebla baja, hojas o
# pétalos (jardín) y ceniza (corazón). Todo se calcula con la semilla de la
# sala, así que cada sala se ve siempre igual.
var _fx: Node2D = null         # detrás de los tiles: rayos de luz
var _fx_front: Node2D = null   # delante: goteo, niebla, hojas, ceniza
var _drips: Array = []         # [x_px, y_techo_px, y_suelo_px, periodo, fase, color]
var _shafts: Array = []        # [x_px, ancho_px, alto_px, fase]
var _mist: Array = []          # [x_px, y_px, radio_px, fase]
var _flakes: Array = []        # [pos, vel, fase, tamano, tipo]

func _fx_floor_below(x: int, y: int) -> int:
	for y2 in range(y, h):
		if is_solid_tile(x, y2):
			return y2 * TILE
	return h * TILE

func _build_fx() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = room_id.hash() ^ 0x5F3759
	_drips.clear()
	_shafts.clear()
	_mist.clear()
	_flakes.clear()
	var drip_col := Color(0.62, 0.85, 1.0, 0.85)
	match zone:
		"sal": drip_col = Color(0.85, 0.93, 1.0, 0.9)
		"jardin": drip_col = Color(0.6, 1.0, 0.85, 0.85)
		"corazon": drip_col = Color(1.0, 0.4, 0.38, 0.9)
		"cuna": drip_col = Color(1.0, 0.8, 0.45, 0.8)
	# goteo: solo bajo techos reales, en celdas de aire
	var ndrip := 0
	for x in range(1, w - 1):
		for y in range(1, h - 1):
			if ndrip >= 14:
				break
			if not (_air(x, y) and is_solid_tile(x, y - 1)):
				continue
			if _hv(x, y, 91) % 37 != 0:
				continue
			var fy := _fx_floor_below(x, y)
			if fy - y * TILE < 24:
				continue
			_drips.append([float(x * TILE + 8), float(y * TILE), float(fy),
					1.6 + rng.randf() * 2.4, rng.randf() * 4.0, drip_col])
			ndrip += 1
	# rayos de luz: cuna y sal (la sal es más fría y tenue)
	if zone == "cuna" or zone == "sal":
		var nsh := 1 + rng.randi() % 2
		for i in nsh:
			var sx := float(rng.randi_range(2, maxi(3, w - 6)) * TILE)
			_shafts.append([sx, 18.0 + rng.randf() * 22.0,
					float(h * TILE) * (0.5 + rng.randf() * 0.3), rng.randf() * TAU])
	# niebla baja: jardín y sal
	if zone == "jardin" or zone == "sal":
		var nm := clampi(w / 6, 3, 7)
		for i in nm:
			var mx := float(rng.randi_range(1, maxi(2, w - 2)) * TILE)
			var my := float(rng.randi_range(maxi(1, h - 4), maxi(2, h - 1)) * TILE)
			_mist.append([mx, my, 26.0 + rng.randf() * 22.0, rng.randf() * TAU])
	# partículas que caen: pétalos en el jardín, ceniza en el corazón
	var nflake := 0
	if zone == "jardin":
		nflake = 14
	elif zone == "corazon":
		nflake = 22
	for i in nflake:
		var pos := Vector2(rng.randf() * w * TILE, rng.randf() * h * TILE)
		var vel := Vector2(0.0, 6.0 + rng.randf() * 8.0)
		var tipo := 0
		if zone == "jardin":
			tipo = rng.randi() % 3   # 0 hoja verde, 1 pétalo rosa, 2 hoja dorada
		_flakes.append([pos, vel, rng.randf() * TAU, 0.8 + rng.randf() * 0.8, tipo])
	if _drips.is_empty() and _shafts.is_empty() and _mist.is_empty() and _flakes.is_empty():
		return
	_fx = Node2D.new()
	_fx.z_index = -3
	add_child(_fx)
	_fx.draw.connect(_draw_fx_back)
	_fx_front = Node2D.new()
	_fx_front.z_index = 6
	add_child(_fx_front)
	_fx_front.draw.connect(_draw_fx_front)
	set_process(true)

func _draw_fx_back() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for sh in _shafts:
		var x0: float = sh[0]
		var wd: float = sh[1]
		var ht: float = sh[2]
		var ph: float = sh[3]
		var sway := sin(t * 0.25 + ph) * 10.0
		var pts := PackedVector2Array([
			Vector2(x0 + sway, 0), Vector2(x0 + wd + sway, 0),
			Vector2(x0 + wd * 1.9 + sway * 1.4, ht), Vector2(x0 - wd * 0.5 + sway * 1.4, ht)])
		var base := 0.085 if zone == "cuna" else 0.06
		var pulse := 0.8 + 0.2 * sin(t * 0.7 + ph)
		var cols := PackedColorArray([
			Color(1, 0.95, 0.75, base * pulse), Color(1, 0.95, 0.75, base * pulse),
			Color(1, 0.95, 0.75, 0.0), Color(1, 0.95, 0.75, 0.0)])
		_fx.draw_polygon(pts, cols)

func _draw_fx_front() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# niebla: bolas blandas que flotan sobre el suelo
	for m in _mist:
		var mx: float = m[0] + sin(t * 0.15 + m[3]) * 14.0
		var my: float = m[1] + cos(t * 0.2 + m[3]) * 3.0
		var r: float = m[2]
		var mc := Color(0.85, 0.95, 0.9) if zone == "jardin" else Color(0.9, 0.93, 1.0)
		_fx_front.draw_circle(Vector2(mx, my), r, Color(mc.r, mc.g, mc.b, 0.035))
		_fx_front.draw_circle(Vector2(mx, my), r * 0.55, Color(mc.r, mc.g, mc.b, 0.03))
	# goteo: gota que cae, y al tocar el suelo una salpicadura que se abre
	for d in _drips:
		var period: float = d[3]
		var cyc := fposmod(t / period + float(d[4]), 1.0)
		var x: float = d[0]
		var y0: float = d[1]
		var yf: float = d[2]
		var col: Color = d[5]
		var fall_t := 0.62
		if cyc < fall_t:
			var k := cyc / fall_t
			var gy := lerpf(y0 + 2.0, yf - 2.0, k * k)
			_fx_front.draw_line(Vector2(x, gy - 3.0), Vector2(x, gy), Color(col.r, col.g, col.b, 0.35), 1.0)
			_fx_front.draw_rect(Rect2(x - 0.5, gy - 0.5, 2.0, 2.5), col)
		else:
			var k2 := (cyc - fall_t) / (1.0 - fall_t)
			var rr := 1.0 + k2 * 4.0
			_fx_front.draw_arc(Vector2(x, yf - 1.0), rr, PI, TAU, 8, Color(col.r, col.g, col.b, (1.0 - k2) * 0.6), 1.0)
	# hojas, pétalos o ceniza: caen con vaivén
	for f in _flakes:
		var pos: Vector2 = f[0]
		var vel: Vector2 = f[1]
		var ph: float = f[2]
		var sz: float = f[3]
		var tipo: int = f[4]
		var x := fposmod(pos.x + sin(t * 0.9 + ph) * 12.0, w * TILE)
		var y := fposmod(pos.y + t * vel.y, h * TILE)
		var c: Color
		if zone == "corazon":
			c = Color(0.55, 0.5, 0.52, 0.45)
		elif tipo == 1:
			c = Color(0.98, 0.7, 0.85, 0.7)
		elif tipo == 2:
			c = Color(0.95, 0.8, 0.4, 0.7)
		else:
			c = Color(0.55, 0.85, 0.45, 0.7)
		var ang := sin(t * 2.0 + ph) * 0.8
		var a := Vector2(sz * 2.2, 0).rotated(ang)
		var b := Vector2(0, sz * 1.2).rotated(ang)
		_fx_front.draw_colored_polygon(PackedVector2Array([
			Vector2(x, y) - a, Vector2(x, y) + b, Vector2(x, y) + a, Vector2(x, y) - b]), c)

# ---------------------------------------------------------------------------
# Sonidos de detalle: cada elemento visual tiene su sonido corto, en su zona.
var _snd_t := 1.0

func _detail_sounds(delta: float) -> void:
	_snd_t -= delta
	if _snd_t > 0.0:
		return
	_snd_t = randf_range(0.7, 2.0)
	var r := randf()
	match zone:
		"cuna":
			# gota del techo y, de vez en cuando, el polvo que tintinea
			if not _drips.is_empty() and r < 0.6:
				Au.sfx("drip_%d" % (1 + randi() % 3), randf_range(0.92, 1.12), -14.0, true)
		"jardin":
			if not _drips.is_empty() and r < 0.45:
				Au.sfx("drip_%d" % (1 + randi() % 3), randf_range(0.9, 1.15), -12.0, true)
			elif r < 0.75 and not _flakes.is_empty():
				Au.sfx("rustle", randf_range(0.9, 1.15), -16.0, true)
		"sal":
			if r < 0.35:
				Au.sfx("chime", randf_range(0.95, 1.08), -16.0, true)
			elif not _drips.is_empty() and r < 0.7:
				Au.sfx("drip_%d" % (1 + randi() % 3), randf_range(0.85, 1.0), -14.0, true)
		"corazon":
			if r < 0.55:
				Au.sfx("ember", randf_range(0.8, 1.25), -18.0, true)
