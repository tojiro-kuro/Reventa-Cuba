extends Node
class_name Bot
## Bot de prueba (modo --bot2). Juega una partida limpia (sin alas ni bruma) como un
## jugador sencillo: sigue el grafo de salas de rooms.json, recoge Alas y Bruma cuando
## hacen falta, pelea con los enemigos cercanos y con el guardian/jefe, y avanza los
## dialogos. Solo termina cuando el juego lanza su final real (ending_finished).

const TILE := 16.0
const ACTIONS := ["move_left", "move_right", "move_down", "jump", "attack", "dash", "interact", "focus", "cast"]

var world: World = null
var db := {}            # id de sala -> datos de rooms.json
var graph := {}         # id -> ids vecinos (por salidas)
var finished := false
var won := false
var elapsed := 0.0      # segundos de fisica simulados
var notes: Array = []   # cronologia legible
var _cur := ""
var _last_x := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _obj_best := INF   # mejor distancia alcanzada al objeto actual
var _obj_t := 0.0      # segundos sin acercarse al objeto
var _dir_pref := 1
var _attack_cd := 0.0
var _idle_t := 0.0
var _dbg_t := 0.0
var _path: Array = []
var _grounded := false
var _path_key := ""
var _path_t := 0.0
var _cast_cd := 0.0
var _pogo := 0.0
var _fight_t := 0.0     # tiempo seguido peleando con el mismo enemigo
var _last_mode := ""
var _spike_mode := {}      # golpes de pinchos por modo de movimiento (diagnostico)
var _spike_seen_by_key := {}
var _room_t := 0.0       # segundos seguidos en la misma sala (vigilante por tiempo)
var _prog_t := 0.0      # segundos sin progreso (sin cambiar de sala ni avanzar)
var _prog_x := 0.0
var stuck_end := false  # la prueba termino por atasco
var _ignore_until := 0.0
var _press := {}        # accion -> segundos que debe seguir pulsada
var _cool := {}         # accion -> segundos antes de poder volver a pulsarla
var _want := {}         # accion -> deseo de este fotograma
var _held := {}         # accion -> estado enviado a Input

func setup(w: World) -> void:
	world = w
	var f := FileAccess.open("res://data/rooms.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	for r in data["rooms"]:
		db[str(r["id"])] = r
	for id in db:
		graph[id] = []
		for e in db[id]["exits"]:
			graph[id].append(str(e["to"]))
	world.ending_finished.connect(_on_ending)
	_cur = world.current_room_id
	_note("inicio en %s" % _cur)

func _on_ending() -> void:
	won = true
	finished = true
	_note("FINAL alcanzado")

func step(delta: float) -> void:
	if finished or world == null or not is_instance_valid(world):
		release_all()
		return
	elapsed += delta
	_timers(delta)
	_path_t += delta
	_want.clear()
	if world.current_room_id != _cur:
		_on_room_change(world.current_room_id)
	# vigilante de progreso
	if world.player != null and absf(world.player.global_position.x - _prog_x) > 30.0:
		_prog_x = world.player.global_position.x
		_prog_t = 0.0
	_prog_t += delta
	_room_t += delta
	if _room_t > 120.0 and not finished:
		_note("ATASCADO en %s (mas de 120 s en la sala): fin de la prueba" % world.current_room_id)
		stuck_end = true
		finished = true
		release_all()
	# atasco hacia un objeto: si en 4 s no se acerca al objeto (distancia real, no la X), replanifica
	if world.player != null and world.current_room_id == _goal_room():
		var ch := "" if GS.has_wings and GS.has_dash else ("W" if not GS.has_wings else "D")
		var obj := _find_char(world.current_room_id, ch) if ch != "" else Vector2.INF
		if obj != Vector2.INF:
			var dd := world.player.global_position.distance_to(obj)
			if dd < _obj_best - 4.0:
				_obj_best = dd
				_obj_t = 0.0
			else:
				_obj_t += delta
			if _obj_t > 4.0:
				_note("ruta atascada 4 s en %s: replanifico" % world.current_room_id)
				_path.clear()
				_path_key = ""
				_path_t = 0.0
				_obj_best = dd
				_obj_t = 0.0
				_stuck = 0.5   # solo replanifica y salta; no da la vuelta (eso alejaba al bot del objetivo)
	if _prog_t > 12.0 and _prog_t < 12.0 + delta * 2.0:
		_note("sin progreso 12 s en %s: salto y giro" % world.current_room_id)
		_reverse = 1.2
		_dir_pref = -1 if (world.player != null and world.player.facing > 0) else 1
	if _prog_t > 25.0:
		_note("ATASCADO en %s (sin progreso 25 s): fin de la prueba" % world.current_room_id)
		stuck_end = true
		finished = true
		release_all()
		return
	if world.transitioning or world.ending_running:
		_apply()
		return
	if world.dialogue.active:
		_tap("interact", 0.1)
		_apply()
		return
	var p: Player = world.player
	if p == null or p.dead or p.frozen:
		_apply()
		return
	_play(p, delta)
	_apply()

func release_all() -> void:
	for a in ACTIONS:
		if _held.get(a, false):
			Input.action_release(a)
		_held[a] = false

func report() -> String:
	var lines: Array = []
	lines.append("=== RESULTADO BOT ===")
	lines.append("final alcanzado: %s" % str(won))
	lines.append("atascado: %s" % str(stuck_end))
	lines.append("tiempo simulado: %.0f s (%.1f min)" % [elapsed, elapsed / 60.0])
	lines.append("muertes: %d" % int(GS.stats.get("deaths", 0)))
	lines.append("golpes recibidos por origen: %s" % str(GS.hurt_log))
	lines.append("golpes conectados por enemigo: %s" % str(GS.hit_log))
	lines.append("pinchos por modo de movimiento: %s" % str(_spike_mode))
	lines.append("alas: %s   bruma: %s   recuerdos: %d" % [str(GS.has_wings), str(GS.has_dash), GS.memories.size()])
	lines.append("--- cronologia ---")
	for n in notes:
		lines.append(str(n))
	return "\n".join(lines)


# ------------------------------------------------------------ planificador de ruta
## Casillas: (x, r) = Lua de pie con los pies sobre la fila r+1 (suelo o plataforma).
func _cell(rid: String, x: int, y: int) -> String:
	var rows: Array = db[rid]["map"]
	if y < 0:
		return "."
	if y >= rows.size():
		return "#"
	var row := str(rows[y])
	if x < 0 or x >= row.length():
		return "#"
	return row[x]

func _is_solid(c: String) -> bool:
	return c == "#" or c == "X"

func _is_floor(c: String) -> bool:
	return c == "#" or c == "X" or c == "="

func _standing(rid: String, x: int, r: int) -> bool:
	var c0 := _cell(rid, x, r)
	var c1 := _cell(rid, x, r - 1)
	return c0 != "^" and c1 != "^" and not _is_solid(c0) and not _is_solid(c1) and _is_floor(_cell(rid, x, r + 1))

## BFS con reglas de salto: sube hasta max_up filas y avanza hasta max_dx columnas.
func _plan(rid: String, start: Vector2i, goal: Callable, max_up: int, max_dx: int) -> Array:
	var h: int = (db[rid]["map"] as Array).size()
	var w: int = str((db[rid]["map"] as Array)[0]).length()
	var parent := {start: start}
	var q: Array = [start]
	var found := Vector2i(-99999, -99999)
	var n_iter := 0
	while not q.is_empty() and n_iter < 12000:
		n_iter += 1
		var n: Vector2i = q.pop_front()
		if goal.call(n):
			found = n
			break
		var nb: Array = []
		for dx in [-1, 1]:
			var nx: int = n.x + dx
			if _standing(rid, nx, n.y):
				nb.append(Vector2i(nx, n.y))
			elif _cell(rid, nx, n.y - 1) != "^" and not _is_solid(_cell(rid, nx, n.y)) and not _is_solid(_cell(rid, nx, n.y - 1)) and not _is_floor(_cell(rid, nx, n.y + 1)):
				# cae por un borde hasta el primer suelo
				var t: int = n.y
				while t < h and not _is_floor(_cell(rid, nx, t + 1)) and _cell(rid, nx, t + 1) != "^":
					t += 1
				if t < h and _standing(rid, nx, t):
					nb.append(Vector2i(nx, t))
		for up in range(1, max_up + 1):
			for dx2 in range(-max_dx, max_dx + 1):
				var jx: int = n.x + dx2
				var jr: int = n.y - up
				if _standing(rid, jx, jr) and not _is_solid(_cell(rid, n.x, n.y - 1)):
					nb.append(Vector2i(jx, jr))
		for m in nb:
			if not parent.has(m) and m.y >= 0 and m.y < h and m.x >= 0 and m.x < w:
				parent[m] = n
				q.append(m)
	if found.x == -99999:
		return []
	var path: Array = []
	var cur: Vector2i = found
	while cur != start:
		path.push_front(cur)
		cur = parent[cur]
	return path

func _tile_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori((pos.y + 9.0) / TILE) - 1)

func _tile_px(t: Vector2i) -> Vector2:
	return Vector2(t.x * TILE + TILE * 0.5, t.y * TILE + 7.0)

## Objetivo dentro de la sala (salida, objeto o punto), con ruta planificada si se puede.
func _route_target(pos: Vector2, direct: Vector2, goal: Callable, key: String, grounded: bool) -> Vector2:
	var rid := world.current_room_id
	var max_up := 5 if GS.has_wings else 3
	var max_dx := 6 if GS.has_wings else 4
	# quitar las casillas ya alcanzadas (tambien en el aire)
	while _path.size() > 1 and _reached(pos, _path[0]):
		_path.pop_front()
	if grounded and (key != _path_key or _path_t > 1.0 or _path.is_empty()):
		_path = _plan(rid, _tile_of(pos), goal, max_up, max_dx)
		_path_key = key
		_path_t = 0.0
		while _path.size() > 1 and _reached(pos, _path[0]):
			_path.pop_front()
	if _path.size() > 1:
		return _tile_px(_path[0])
	# ultima casilla: ir al objetivo directo (salida fuera de la sala o objeto)
	return direct

func _reached(pos: Vector2, t: Vector2i) -> bool:
	# de pie, los pies quedan ~9 px por debajo del centro de la casilla: tolerancia vertical de 14 px
	return absf(pos.x - (t.x * TILE + TILE * 0.5)) < 5.0 and absf(pos.y - (t.y * TILE + 7.0)) < 14.0

# ------------------------------------------------------------ objetivos
func _room_with(ch: String) -> String:
	for id in db:
		for row in db[id]["map"]:
			if str(row).contains(ch):
				return id
	return ""

func _goal_room() -> String:
	if not GS.has_wings:
		return _room_with("W")
	if not GS.has_dash:
		return _room_with("D")
	return "corazon_b"

func _next_hop(cur: String, goal: String) -> String:
	var prev := {cur: ""}
	var q: Array = [cur]
	while not q.is_empty():
		var n: String = q.pop_front()
		if n == goal:
			break
		for m in graph.get(n, []):
			if not prev.has(m):
				prev[m] = n
				q.append(m)
	if not prev.has(goal):
		return ""
	var step_id := goal
	while prev[step_id] != cur:
		step_id = prev[step_id]
	return step_id

func _find_char(rid: String, ch: String) -> Vector2:
	var rows: Array = db[rid]["map"]
	for y in rows.size():
		var row := str(rows[y])
		var x := row.find(ch)
		if x >= 0:
			return Vector2(x * TILE + TILE * 0.5, y * TILE + TILE * 0.5)
	return Vector2.INF

func _exit_target(cur: String, to: String) -> Vector2:
	var r: Dictionary = db[cur]
	var w := float(r["w"])
	var h := float(r["h"])
	for e in r["exits"]:
		if str(e["to"]) != to:
			continue
		var mid := (float(e["r0"]) + float(e["r1"])) * 0.5
		var midx := (float(e["r0"]) + float(e["r1"])) * 0.5 * TILE + TILE * 0.5
		match str(e["side"]):
			"left":
				return Vector2(-6.0, mid * TILE + TILE * 0.5)
			"right":
				return Vector2(w * TILE + 6.0, mid * TILE + TILE * 0.5)
			"up":
				return Vector2(midx, -6.0)
			"down":
				return Vector2(midx, h * TILE + 6.0)
	return Vector2.INF

func _nav_target(pos: Vector2) -> Vector2:
	var cur := world.current_room_id
	var goal := _goal_room()
	if goal == "":
		return Vector2.INF
	if cur == goal:
		if not GS.has_wings:
			var iw := _find_char(cur, "W")
			if iw != Vector2.INF:
				return _item_route(pos, iw, "W")
		if not GS.has_dash:
			var idd := _find_char(cur, "D")
			if idd != Vector2.INF:
				return _item_route(pos, idd, "D")
		# sala objetivo sin tarea: el centro (ahi aparece el guardian/jefe)
		var rw := float(db[cur]["w"]) * TILE * 0.5
		return Vector2(rw, pos.y)
	var nxt := _next_hop(cur, goal)
	if nxt == "":
		return Vector2.INF
	# salidas: ruta directa (el planificador de salidas elegia caminos por lo alto y mataba al bot)
	# excepcion: la salida de arriba es vertical y no se puede alcanzar en linea recta; ahi se planifica
	for e in db[cur]["exits"]:
		if str(e["to"]) == nxt and (str(e["side"]) == "up" or _prog_t > 4.0):
			# si lleva varios segundos sin avanzar, planifica tambien la salida lateral
			return _exit_route(pos, cur, nxt)
	return _exit_target(cur, nxt)

func _item_route(pos: Vector2, px: Vector2, ch: String) -> Vector2:
	var ix := floori(px.x / TILE)
	var iy := floori(px.y / TILE)
	var goal := func(n: Vector2i) -> bool:
		return absi(n.x - ix) <= 1 and absi(n.y - iy) <= 2
	return _route_target(pos, px, goal, "item:" + ch + world.current_room_id, _grounded)

func _incoming_proj(pos: Vector2, facing: int) -> bool:
	for pr in world.get_tree().get_nodes_in_group("enemy_proj"):
		if not is_instance_valid(pr):
			continue
		var d: Vector2 = pr.position - pos
		var ahead_x := d.x * float(facing)
		if absf(d.y + 2.0) < 14.0 and ahead_x > 0.0 and ahead_x < 40.0 and pr.velocity.x * float(facing) < 0.0:
			return true
	return false

func _exit_route(pos: Vector2, cur: String, to: String) -> Vector2:
	var direct := _exit_target(cur, to)
	var r: Dictionary = db[cur]
	var w := int(r["w"])
	var h := int(r["h"])
	for e in r["exits"]:
		if str(e["to"]) != to:
			continue
		var r0 := int(e["r0"])
		var r1 := int(e["r1"])
		var side := str(e["side"])
		var goal := func(n: Vector2i) -> bool:
			match side:
				"left":
					return n.x <= 1 and n.y >= r0 - 1 and n.y <= r1 + 2
				"right":
					return n.x >= w - 2 and n.y >= r0 - 1 and n.y <= r1 + 2
				"up":
					return n.y <= 2 and n.x >= r0 - 1 and n.x <= r1 + 1
				_:
					return n.y >= h - 3 and n.x >= r0 - 1 and n.x <= r1 + 1
		return _route_target(pos, direct, goal, "exit:" + cur + ">" + to, _grounded)
	return direct

func _pick_foe(pos: Vector2) -> Node2D:
	var boss = world.active_boss
	if boss != null and is_instance_valid(boss) and not boss.dead and absf(boss.global_position.x - pos.x) < 280.0:
		return boss
	var best: Node2D = null
	var bd := 1e9
	for e in world.room.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var ep: Vector2 = e.global_position
		var big: bool = str(e.get("kind")) == "guardian"
		var rx := 220.0 if big else 56.0      # los guardianes se ven de lejos (conjuros)
		# enemigos en el mismo nivel: pelear fuera de la plataforma obligaba al bot a caer (atasco)
		var ry := 90.0 if big else 22.0
		if absf(ep.x - pos.x) < rx and absf(ep.y - pos.y) < ry:
			var d := ep.distance_to(pos)
			if d < bd:
				best = e
				bd = d
	return best

# ------------------------------------------------------------ control
func _solid_floor(tx: int, ty: int) -> bool:
	var rid := world.current_room_id
	var rows: Array = db[rid]["map"]
	if ty < 0 or ty >= rows.size():
		return true
	var row := str(rows[ty])
	if tx < 0 or tx >= row.length():
		return true
	var c := row[tx]
	return c == "#" or c == "X" or c == "="

func _ch(tx: int, ty: int) -> String:
	var rows: Array = db[world.current_room_id]["map"]
	if ty < 0 or ty >= rows.size():
		return "#"
	var row := str(rows[ty])
	if tx < 0 or tx >= row.length():
		return "#"
	return row[tx]

func _play(p: Player, delta: float) -> void:
	for k in GS.hurt_log.keys():
		if str(k).begins_with("pinchos_"):
			var prev := int(_spike_seen_by_key.get(k, 0))
			var now := int(GS.hurt_log[k])
			if now > prev:
				var tag := "%s | %s | ruta0=%s" % [_last_mode, str(k).replace("pinchos_", ""), str(_path[0]) if _path.size() > 0 else "-"]
				_spike_mode[tag] = int(_spike_mode.get(tag, 0)) + (now - prev)
				_spike_seen_by_key[k] = now
	var pos := p.global_position
	var grounded := p.is_on_floor()
	_grounded = grounded
	var foe := _pick_foe(pos)
	if foe != null and foe != world.active_boss and elapsed < _ignore_until:
		foe = null
	if foe != null:
		_fight_t += delta
		if _fight_t > 4.0 and foe != world.active_boss:
			_ignore_until = elapsed + 3.0   # no le alcanza: sigue con la ruta
			_fight_t = 0.0
			foe = null
	else:
		_fight_t = 0.0
	var fight := foe != null
	var foe_big := fight and (foe == world.active_boss or str(foe.get("kind")) == "guardian")
	var threat := false
	if foe_big:
		var ds = foe.get("dash_state")
		if ds != null and float(ds) > 0.0:
			threat = true
		var st = foe.get("state")
		if st != null and str(st) in ["telegraph", "slam"]:
			threat = true
	var tgt: Vector2
	if fight:
		tgt = foe.global_position
		_last_mode = "lucha"
	else:
		tgt = _nav_target(pos)
		_last_mode = "ruta" if _path.size() > 1 else "directo"
		if tgt == Vector2.INF:
			_idle_t += delta
			return
	var dx := tgt.x - pos.x
	var dy := tgt.y - pos.y
	_dbg_t += delta
	if _dbg_t > 0.7:
		_dbg_t = 0.0
		print("    dbg %s pos=(%d,%d) tgt=(%d,%d) lucha=%s suelo=%s pared=%s hp=%s focus=%.2f lock=%.2f alma=%.0f foe=%s foe_hp=%s dx=%d ruta=%d %s" % [world.current_room_id, pos.x, pos.y, tgt.x, tgt.y, str(fight), str(grounded), str(p.is_on_wall()), str(GS.masks), p.focus_timer, p.control_lock, GS.soul, str(foe.get("kind")) if foe else "-", str(foe.get("hp")) if foe else "-", (foe.global_position.x - pos.x) if foe else 0, _path.size(), str(_path.slice(0, 4))])

	# direccion
	var want := 0
	var ahead := (dx > 0.0) == (p.facing > 0)   # el enemigo esta delante del jugador
	if fight:
		if absf(dx) > 30.0:
			want = 1 if dx > 0.0 else -1          # acercarse
		elif absf(dx) < 16.0:
			# demasiado cerca: si esta delante, separarse; si esta detras, girar
			want = (-1 if dx > 0.0 else 1) if ahead else (1 if dx > 0.0 else -1)
		else:
			want = 0                               # distancia de golpe: quieto y atacar
	else:
		if absf(dx) > 5.0:
			want = 1 if dx > 0.0 else -1
	# atasco: si no avanza en el suelo, se da la vuelta un rato
	if want != 0 and grounded and absf(pos.x - _last_x) < 0.4:
		_stuck += delta
	else:
		_stuck = maxf(0.0, _stuck - delta * 2.0)
	_last_x = pos.x
	if _stuck > 2.2 and want != 0 and not fight:
		_reverse = 0.8
		_dir_pref = want
		_stuck = 0.0
	if _reverse > 0.0 and not fight:
		want = -_dir_pref

	# salto
	var jump := false
	var fx := floori((pos.x + 12.0 * float(want)) / TILE)
	var fr := floori((pos.y + 9.0) / TILE)
	if grounded:
		if want != 0 and not _solid_floor(fx, fr + 1):
			jump = true   # hueco delante
		if want != 0 and (_ch(fx, fr) == "^" or _ch(fx, fr - 1) == "^"):
			jump = true   # pinchos delante, a la altura del cuerpo
		if want != 0 and p.is_on_wall() and dy < -8.0:
			jump = true   # pared delante: solo si el objetivo esta por encima (si esta abajo, saltar contra la pared rebota)
		if dy < -8.0 and absf(dx) < 26.0:   # un salto con carrera cubre ~26 px de lado
			jump = true   # siguiente casilla por encima y al alcance del salto
		if _stuck > 0.35:
			jump = true
		if fight and foe_big and threat and absf(dx) < 150.0 and absf(dy) < 60.0:
			jump = true   # esquivar: embestida del guardian o aviso/golpe del jefe
	else:
		if p.is_on_wall() and p.velocity.y > 0.0 and dy < -4.0:
			jump = true   # salto de pared para trepar (solo si el objetivo esta arriba)
		elif GS.has_wings and dy < -6.0 and p.velocity.y > -40.0:
			jump = true   # doble salto con alas
	if jump:
		_tap("jump", 0.18)
		_idle_t = 0.0
	if _stuck > 1.1 and GS.has_dash and not fight:
		_tap("dash", 0.1)

	# combate
	_attack_cd -= delta
	var ranged_ok := foe_big and GS.soul >= 33.0 and absf(dy) < 24.0 and absf(dx) > 55.0 and absf(dx) < 200.0 and ahead
	if fight and ranged_ok and _cast_cd <= 0.0 and _attack_cd <= 0.0:
		_tap("cast", 0.1)          # conjuro a distancia: 2 de dano, sin recibir golpes
		_cast_cd = 0.5
		_attack_cd = 0.3
	# reflejo: un escupitajo que viene de frente se devuelve con el golpe (2 de dano al lanzador)
	if _attack_cd <= 0.0 and _incoming_proj(pos, p.facing):
		_tap("attack", 0.12)
		_attack_cd = 0.34
	elif fight and _attack_cd <= 0.0 and ahead and absf(dx) < 34.0 and absf(dy) < 30.0:
		_tap("attack", 0.12)
		_attack_cd = 0.34
	elif fight and not grounded and dy > 10.0 and absf(dx) < 16.0 and _attack_cd <= 0.0:
		_pogo = 0.2                # golpe hacia abajo: rebote sobre el enemigo
		_tap("attack", 0.12)
		_attack_cd = 0.34
	elif not fight and _attack_cd <= 0.0 and randf() < 0.02:
		_tap("attack", 0.12)       # rompe vasijas y muros secretos que haya cerca
		_attack_cd = 0.34
	_cast_cd -= delta
	if _pogo > 0.0:
		_pogo -= delta
		want = 0
		_want["move_down"] = true

	# curacion: antes de cada combate, con alma suficiente y sin enemigos cerca
	if not fight and grounded and GS.masks < GS.max_masks and GS.soul >= 33.0:
		_tap("focus", 1.0)
	_want["focus"] = _want.get("focus", false) or _press.get("focus", 0.0) > 0.0
	_want["move_left"] = want < 0
	_want["move_right"] = want > 0

func _tap(a: String, secs: float) -> void:
	if _press.get(a, 0.0) > 0.0 or _cool.get(a, 0.0) > 0.0:
		return
	_press[a] = secs
	_cool[a] = secs + 0.1

func _timers(delta: float) -> void:
	_reverse = maxf(0.0, _reverse - delta)
	for a in _press.keys():
		_press[a] = float(_press[a]) - delta
		if _press[a] <= 0.0:
			_press.erase(a)
	for a in _cool.keys():
		_cool[a] = float(_cool[a]) - delta
		if _cool[a] <= 0.0:
			_cool.erase(a)

func _apply() -> void:
	for a in ACTIONS:
		var on: bool = bool(_want.get(a, false)) or float(_press.get(a, 0.0)) > 0.0
		if on != bool(_held.get(a, false)):
			if on:
				Input.action_press(a)
			else:
				Input.action_release(a)
			_held[a] = on

func _on_room_change(rid: String) -> void:
	_cur = rid
	_room_t = 0.0
	# la ruta planificada era de la sala anterior: si se conserva en el aire, el bot sigue un camino inexistente
	_path.clear()
	_path_key = ""
	_prog_t = 0.0
	_stuck = 0.0
	_reverse = 0.0
	_note("%-10s t=%6.1fs  juego=%6.1fs  muertes=%d  alas=%s  bruma=%s  recuerdos=%d" % [
		rid, elapsed, GS.playtime, int(GS.stats.get("deaths", 0)),
		str(GS.has_wings), str(GS.has_dash), GS.memories.size()])

func _note(msg: String) -> void:
	notes.append("t=%6.1fs  %s" % [elapsed, msg])
	print("  [bot] " + str(notes[-1]))
