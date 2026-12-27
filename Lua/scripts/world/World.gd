class_name World
extends Node2D
## Director del mundo: salas, camara, efectos, dialogos, combates y final.

signal ending_finished

const ROOMS_PATH := "res://data/rooms.json"
const VIEW := Vector2(384, 216)

var rooms: Dictionary = {}
var room: Room = null
var player: Player
var camera: Camera2D
var hud: HUD
var dialogue: DialogueBox
var menu: PauseMenu
var world_map: MapScreen
var map_closed_frame := -1
var crt_layer: CanvasLayer
var fx_layer: Node2D
var paused_world := false
var transitioning := false
var suppress_zone_card := false
var current_room_id := ""
var shake_amount := 0.0
var shake_time := 0.0
var gates: Array = []
var active_boss: Boss = null
var last_zone := ""
var arena_damage := false
var ending_running := false
var boss_started := false
var visited := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var f := FileAccess.open(ROOMS_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	for r in parsed["rooms"]:
		rooms[str(r["id"])] = r
	fx_layer = Node2D.new()
	fx_layer.z_index = 10
	add_child(fx_layer)
	# jugador
	player = Player.new()
	player.world = self
	add_child(player)
	# camara
	camera = Camera2D.new()
	camera.position_smoothing_enabled = false
	add_child(camera)
	camera.make_current()
	# interfaz
	hud = HUD.new()
	add_child(hud)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	menu = PauseMenu.new()
	add_child(menu)
	world_map = MapScreen.new()
	add_child(world_map)
	world_map.closed.connect(func(): player.frozen = false; map_closed_frame = Engine.get_process_frames())
	_setup_crt()
	load_room(GS.current_room if rooms.has(GS.current_room) else "cuna_a", {"pos": null})

func _setup_crt() -> void:
	crt_layer = CanvasLayer.new()
	crt_layer.layer = 60
	add_child(crt_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	# en equipos modestos: CRT ligero (sin copiar la pantalla completa)
	mat.shader = load("res://shaders/crt_lite.gdshader" if Quality.low else "res://shaders/crt.gdshader")
	rect.material = mat
	rect.name = "CRT"
	crt_layer.add_child(rect)
	_update_crt()

func _update_crt() -> void:
	var rect := crt_layer.get_node_or_null("CRT")
	if rect:
		rect.visible = bool(GS.options.get("crt", true))

# ------------------------------------------------------------------ salas
func load_room(rid: String, entry: Dictionary = {}) -> void:
	if room:
		for e in room.enemies:
			if is_instance_valid(e):
				e.queue_free()
		room.queue_free()
		room = null
		gates.clear()
	var d: Dictionary = rooms.get(rid, rooms["cuna_a"])
	room = Room.new()
	room.build(d, self)
	add_child(room)
	current_room_id = rid
	GS.current_room = rid
	player.set_room(room)
	player.revive_at(_spawn_position(entry))
	boss_started = false
	arena_damage = false
	_active_boss_setup()
	_update_camera_limits()
	_update_camera(true)
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	# zona / musica
	var zone := str(d.get("zone", "cuna"))
	if str(d.get("music", "")) != "":
		Au.play_music(str(d["music"]), 1.4)
	Au.play_ambience("ambience_" + zone, 2.0)
	if not visited.has(rid):
		visited[rid] = true
		if zone != last_zone:
			last_zone = zone
			if not suppress_zone_card:
				hud.show_zone(str(d.get("name", "")), str(d.get("subtitle", "")))
		if not GS.flags.has("ep_" + zone):
			GS.flags["ep_" + zone] = true
			_show_episode_card(zone)
	_update_hint()

func _spawn_position(entry: Dictionary) -> Vector2:
	if entry.get("pos", null) != null:
		return entry["pos"]
	if entry.has("from") and entry.has("side"):
		var from_room := str(entry["from"])
		var opp := _opposite(str(entry["side"]))
		var best: Dictionary = {}
		for e in room.exits:
			if str(e["side"]) == opp and str(e["to"]) == from_room:
				best = e
				break
		if best.is_empty():
			for e in room.exits:
				if str(e["side"]) == opp:
					best = e
					break
		if not best.is_empty():
			var r0 := float(best["r0"])
			var r1 := float(best["r1"])
			var mid := ((r0 + r1 + 1.0) * 0.5) * 16.0
			var p := Vector2(mid, 14)
			match opp:
				"left": p = Vector2(14, mid)
				"right": p = Vector2(room.w * 16 - 14, mid)
				"up": p = Vector2(mid, 14)
				"down": p = Vector2(mid, room.h * 16 - 16)
			return _grounded(p)
	return room.player_spawn

# Si la llegada cae en un pozo sin suelo (p. ej. un pasadizo vertical), Lua aparece
# en la casilla con suelo mas cercana, para no caer de vuelta por donde subio.
func _grounded(p: Vector2) -> Vector2:
	var tx := int(floor(p.x / 16.0))
	var ty := int(floor(p.y / 16.0))
	for k in range(1, 4):
		if ty + k < room.h and room.is_solid_tile(tx, ty + k):
			return p
	var best := Vector2(-1, -1)
	var best_d := 6.0
	for y in range(room.h):
		for x in range(room.w):
			if _stand_tile(x, y):
				var d := Vector2(x - tx, y - ty).length()
				if d < best_d:
					best_d = d
					best = Vector2(x, y)
	if best.x < 0:
		return p
	return Vector2(best.x * 16.0 + 8.0, best.y * 16.0)

func _stand_tile(x: int, y: int) -> bool:
	if room.is_solid_tile(x, y) or y + 1 >= room.h:
		return false
	if not room.is_solid_tile(x, y + 1):
		return false
	return not room.is_hazard_at(Vector2(x * 16.0 + 8.0, y * 16.0 + 8.0))

func _opposite(side: String) -> String:
	match side:
		"left": return "right"
		"right": return "left"
		"up": return "down"
		"down": return "up"
	return side

func _update_camera_limits() -> void:
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(room.w * 16)
	camera.limit_bottom = int(room.h * 16)

func _update_camera(instant := false) -> void:
	if player == null:
		return
	var target := player.global_position + Vector2(player.facing * 16, -12)
	target.x = clampf(target.x, VIEW.x * 0.5, room.w * 16 - VIEW.x * 0.5)
	target.y = clampf(target.y, VIEW.y * 0.5, maxf(VIEW.y * 0.5, room.h * 16 - VIEW.y * 0.5))
	if instant:
		camera.global_position = target
	else:
		camera.global_position = camera.global_position.lerp(target, 0.14)
	if shake_time > 0.0:
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amount
	else:
		camera.offset = camera.offset.lerp(Vector2.ZERO, 0.35)

## La camara se mueve en el paso fisico (60 Hz) y Godot interpola su posicion:
## asi se ve suave a cualquier FPS y su ritmo no depende de los fotogramas.
func _physics_process(_delta: float) -> void:
	_update_camera()


func _process(delta: float) -> void:
	if room:
		room.update_parallax(camera.global_position)
	if shake_time > 0.0:
		shake_time -= delta
		shake_amount = maxf(0.0, shake_amount - delta * 22.0)
	if world_map.open:
		return
	if Input.is_action_just_pressed("map") and not transitioning and not dialogue.active \
			and not ending_running and not menu.open and player != null and not player.dead \
			and room != null:
		player.frozen = true
		world_map.open_map(rooms, visited, current_room_id, player.global_position,
				GS.bench_room, GS.bench_pos)
		return
	if Input.is_action_just_pressed("pause") and not transitioning and not dialogue.active and not ending_running \
			and Engine.get_process_frames() != map_closed_frame:
		if menu.open:
			menu.close()
		else:
			player.frozen = true
			menu.closed.connect(func(): player.frozen = false; _update_crt(), CONNECT_ONE_SHOT)
			menu.show_menu(false)
	if menu.open:
		_update_crt()
	_update_hint()

func _update_hint() -> void:
	if dialogue.active or menu.open or room == null or player == null or player.dead:
		hud.set_hint("")
		return
	for it in room.interactables:
		if is_instance_valid(it) and it.has_method("can_interact") and it.can_interact():
			if it.global_position.distance_to(player.global_position) < 30.0:
				match it.kind:
					"bench": hud.set_hint(Hint.key("interact") + " encender el farol")
					"tablet": hud.set_hint(Hint.key("interact") + " leer")
					"npc": hud.set_hint(Hint.key("interact") + " hablar")
				return
	# zonas de combate
	hud.set_hint("")

# ------------------------------------------------------------------ limites y salidas
func check_bounds(pl: Player) -> void:
	if room == null or transitioning or pl.dead:
		return
	var limit := 6.0
	if pl.global_position.x < -limit:
		_try_exit("left", pl)
	elif pl.global_position.x > room.w * 16 + limit:
		_try_exit("right", pl)
	elif pl.global_position.y < -limit:
		_try_exit("up", pl)
	elif pl.global_position.y > room.h * 16 + limit:
		_try_exit("down", pl)

func _try_exit(side: String, pl: Player) -> void:
	var coord := pl.global_position.y if side in ["left", "right"] else pl.global_position.x
	var tile := int(floor(coord / 16.0))
	for e in room.exits:
		if str(e["side"]) != side:
			continue
		if tile >= int(e["r0"]) - 1 and tile <= int(e["r1"]) + 1:
			transition_to(str(e["to"]), side)
			return
	# sin salida: empuja al jugador de vuelta
	match side:
		"left": pl.global_position.x = 8
		"right": pl.global_position.x = room.w * 16 - 8
		"up": pl.global_position.y = 8
		"down":
			pl.global_position.y = room.h * 16 - 20
			pl.hurt(1, pl.global_position + Vector2(0, 20), "pinchos")

func transition_to(rid: String, side: String) -> void:
	if transitioning:
		return
	transitioning = true
	player.frozen = true
	var d: Dictionary = rooms.get(rid, rooms["cuna_a"])
	var new_zone := str(d.get("zone", "cuna"))
	var old_zone := str(rooms.get(current_room_id, {}).get("zone", ""))
	var is_full := new_zone != old_zone
	var ls := LoadingScreen.new()
	add_child(ls)
	suppress_zone_card = is_full
	ls.play(new_zone, str(d.get("name", "")), str(d.get("subtitle", "")), is_full,
		func(): load_room(rid, {"from": current_room_id, "side": side}))
	await ls.finished
	suppress_zone_card = false
	ls.queue_free()
	player.frozen = false
	transitioning = false

func restart_at_bench() -> void:
	transitioning = true
	var tw := hud.fade_to(1.0, 0.5)
	await tw.finished
	GS.stats["deaths"] = int(GS.stats.get("deaths", 0)) + 1
	GS.unlock("se_apaga")
	var rid: String = GS.bench_room if rooms.has(GS.bench_room) else "cuna_a"
	load_room(rid, {"pos": GS.bench_pos})
	GS.heal_full()
	var tw2 := hud.fade_to(0.0, 0.6)
	await tw2.finished
	player.frozen = false
	transitioning = false
	GS.save_game()

func on_player_death() -> void:
	if transitioning:
		return
	restart_at_bench()

# ------------------------------------------------------------------ efectos
func shake(amount: float, dur: float) -> void:
	if not bool(GS.options.get("shake", true)):
		return
	shake_amount = maxf(shake_amount, amount)
	shake_time = maxf(shake_time, dur)

func hitstop(dur: float) -> void:
	if dur <= 0.0:
		return
	Engine.time_scale = 0.12
	await get_tree().create_timer(dur, true, false, true).timeout
	Engine.time_scale = 1.0

func flash(color: Color) -> void:
	hud.flash(color)

func spawn_burst(pos: Vector2, color: Color, n: int) -> void:
	var tex := Art.proto("particle.png")
	for i in Quality.fx(n):
		var s := Sprite2D.new()
		s.texture = tex
		s.position = pos
		s.modulate = color
		s.scale = Vector2(randf_range(0.4, 1.1), randf_range(0.4, 1.1))
		fx_layer.add_child(s)
		var dir := Vector2(randf_range(-1, 1), randf_range(-1, 0.5)).normalized()
		var dist := randf_range(6.0, 28.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", pos + dir * dist, 0.45)
		tw.tween_property(s, "modulate:a", 0.0, 0.45)
		tw.tween_property(s, "scale", Vector2(0.1, 0.1), 0.45)
		tw.chain().tween_callback(s.queue_free)

func spawn_dust(pos: Vector2, color: Color, n: int) -> void:
	var tex := Art.proto("particle.png")
	for i in Quality.fx(n):
		var s := Sprite2D.new()
		s.texture = tex
		s.position = pos + Vector2(randf_range(-4, 4), 0)
		s.modulate = color
		s.scale = Vector2(0.7, 0.7)
		fx_layer.add_child(s)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", s.position + Vector2(randf_range(-10, 10), randf_range(-14, -4)), 0.4)
		tw.tween_property(s, "modulate:a", 0.0, 0.4)
		tw.chain().tween_callback(s.queue_free)

func float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := Ui.label(text, 8, color, true)
	l.position = pos - Vector2(8, 8)
	l.z_index = 20
	fx_layer.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 16, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)

func spawn_projectile(pos: Vector2, vel: Vector2, friendly: bool, heavy := false) -> void:
	var p := Projectile.new()
	p.setup(pos, vel, friendly, room, self, heavy)
	fx_layer.add_child(p)

# ------------------------------------------------------------------ interaccion y dialogos
func try_interact(pl: Player) -> void:
	if dialogue.active or menu.open or transitioning or pl.dead:
		return
	var best: Node2D = null
	var bd := 1e9
	for it in room.interactables:
		if not is_instance_valid(it) or not it.has_method("can_interact"):
			continue
		if not it.can_interact():
			continue
		var d: float = it.global_position.distance_to(pl.global_position)
		if d < 30.0 and d < bd:
			bd = d
			best = it
	if best:
		best.interact(pl)

func open_dialogue(pages: Array, on_done: Callable = Callable()) -> void:
	if pages.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	player.frozen = true
	dialogue.open(pages, func():
		player.frozen = false
		if on_done.is_valid():
			on_done.call())

func open_text(text: String) -> void:
	open_dialogue([{"who": "", "text": text}])

func open_memory(id: String) -> void:
	var n := GS.memories.size()
	var pages := [
		{"who": "", "text": "RECUERDO %d/%d" % [n, Story.MEMORY_COUNT]},
		{"who": "", "text": Story.memory(id)},
	]
	open_dialogue(pages)
	hud.show_toast("RECUERDO", "%d de %d" % [n, Story.MEMORY_COUNT])
	GS.save_game()

func talk_to(prop: Prop) -> void:
	var npc := prop.id
	if not Story.NPCS.has(npc):
		return
	var data: Dictionary = Story.NPCS[npc]
	var pages: Array = []
	var key := "talked_" + npc
	if npc == "polilla":
		GS.flags[key] = true  # cuenta como conversado (condiciones de dialogo)
		pages = _polilla_pages(data)
	elif npc == "liria" and GS.has_wings and not GS.flags.has("after_liria"):
		GS.flags["after_liria"] = true
		GS.flags[key] = true
		for line in data.get("after_item", []):
			pages.append({"who": npc, "text": line})
	elif npc == "brasa" and GS.has_dash and not GS.flags.has("after_brasa"):
		GS.flags["after_brasa"] = true
		GS.flags[key] = true
		for line in data.get("after_item", []):
			pages.append({"who": npc, "text": line})
	elif not GS.flags.has(key):
		GS.flags[key] = true
		for line in data["first"]:
			pages.append({"who": npc, "text": line})
		if npc == "hilo":
			pages += _memory_pages("m16")
		_check_all_npcs()
	else:
		var lines: Array = data.get("repeat", [""])
		if npc == "cenizo" and GS.memories.size() >= 8 and data.has("later"):
			lines = data["later"]
		if npc == "ferro" and _current_quest().is_empty() and data.has("all_done"):
			lines = data["all_done"]
		# dialogo que depende de lo vivido: gana la primera variante que se cumple
		var variant := _variant_lines(npc)
		if not variant.is_empty():
			lines = variant
		# las frases repetidas rotan en orden: la conversacion avanza aunque vuelvas
		var i := int(GS.flags.get("rep_" + npc, 0))
		GS.flags["rep_" + npc] = i + 1
		pages.append({"who": npc, "text": str(lines[i % lines.size()])})
	open_dialogue(pages)

## Primera variante cuyas condiciones se cumplen (ver Story.VARIANTS).
func _variant_lines(npc: String) -> Array:
	for v in Story.VARIANTS.get(npc, []):
		if _cond_ok(str(v["if"])):
			# rota dentro de la variante para no repetir siempre la misma frase
			var lines: Array = v["lines"]
			var i := int(GS.flags.get("var_" + npc, 0))
			GS.flags["var_" + npc] = i + 1
			return [lines[i % lines.size()]]
	return []

func _cond_ok(expr: String) -> bool:
	for part in expr.split("&"):
		var c := part.strip_edges()
		var ok := false
		if c == "always":
			ok = true
		elif c == "wings":
			ok = GS.has_wings
		elif c == "dash":
			ok = GS.has_dash
		elif c.begins_with("flag:"):
			ok = GS.flags.has(c.substr(5))
		elif c.begins_with("noflag:"):
			ok = not GS.flags.has(c.substr(7))
		elif c.begins_with("quest_done:"):
			ok = GS.quest_state(c.substr(11)) == "done"
		elif c.begins_with("mem>="):
			ok = GS.memories.size() >= int(c.substr(5))
		elif c.begins_with("deaths>="):
			ok = int(GS.stats.get("deaths", 0)) >= int(c.substr(8))
		if not ok:
			return false
	return true

## Encargos de la Polilla: ofrece, mide progreso, paga y da recuerdos.
func _polilla_pages(data: Dictionary) -> Array:
	var pages: Array = []
	if not GS.flags.has("talked_polilla"):
		GS.flags["talked_polilla"] = true
		for line in data["first"]:
			pages.append({"who": "polilla", "text": line})
	var q := _current_quest()
	if q.is_empty():
		for line in data.get("all_done", []):
			pages.append({"who": "polilla", "text": line})
		return pages
	var qid := str(q["id"])
	if GS.quest_state(qid) == "locked":
		GS.flags["qon_" + qid] = true
		GS.flags["qstart_" + qid] = int(GS.stats.get(str(q["stat"]), 0))
		for line in q["offer"]:
			pages.append({"who": "polilla", "text": line})
		pages.append({"who": "", "text": "ENCARGO NUEVO\n%s" % str(q["title"]).to_upper()})
		GS.save_game()
		return pages
	var progress := GS.quest_progress(q)
	var goal := int(q["goal"])
	if progress < goal:
		pages.append({"who": "", "text": "ENCARGO: %s\n%s" % [str(q["title"]).to_upper(),
			str(q["progress"]) % [progress, goal]]})
		return pages
	# encargo completado
	GS.flags["qdone_" + qid] = true
	GS.add_motas(int(q["motas"]))
	for line in q["done"]:
		pages.append({"who": "polilla", "text": line})
	pages.append({"who": "", "text": "ENCARGO COMPLETADO\n+%d motas" % int(q["motas"])})
	pages += _memory_pages(str(q["memory"]))
	hud.show_toast("ENCARGO", str(q["title"]))
	if _current_quest().is_empty():
		GS.unlock("mensajera")
	GS.save_game()
	return pages

func _current_quest() -> Dictionary:
	for q in Story.QUESTS:
		if GS.quest_state(str(q["id"])) != "done":
			return q
	return {}

## Paginas para un recuerdo nuevo (no repite si ya lo tienes).
func _memory_pages(id: String) -> Array:
	if not GS.add_memory(id):
		return []
	hud.show_toast("RECUERDO", "%d de %d" % [GS.memories.size(), Story.MEMORY_COUNT])
	return [
		{"who": "", "text": "RECUERDO %d/%d" % [GS.memories.size(), Story.MEMORY_COUNT]},
		{"who": "", "text": Story.memory(id)},
	]

## Tarjeta de episodio: aparece al entrar por primera vez en una zona.
func _show_episode_card(zone: String) -> void:
	await get_tree().create_timer(0.9).timeout
	if ending_running or dialogue.active or transitioning:
		return
	open_dialogue(Story.episode_card(zone))

func _check_all_npcs() -> void:
	if GS.flags.has("talked_cenizo") and GS.flags.has("talked_liria") and GS.flags.has("talked_brasa"):
		GS.unlock("amiga")

func open_bench_menu(_prop: Prop) -> void:
	player.frozen = true
	menu.closed.connect(func(): player.frozen = false; _update_crt(), CONNECT_ONE_SHOT)
	menu.show_menu(true)

func show_toast(title: String, sub: String) -> void:
	hud.show_toast(title, sub)

func show_upgrade_card(title: String, desc: String, _icon: Texture2D) -> void:
	open_dialogue([
		{"who": "", "text": title},
		{"who": "", "text": desc},
	])

# ------------------------------------------------------------------ combate de jefe
func _active_boss_setup() -> void:
	var cleared := GS.flags.has("cleared_" + current_room_id)
	if room.data.get("arena", false) and not cleared:
		_spawn_gates()
	if active_boss and not is_instance_valid(active_boss):
		active_boss = null

func _spawn_gates() -> void:
	for e in room.exits:
		var side := str(e["side"])
		var r0 := float(e["r0"])
		var r1 := float(e["r1"])
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		var spr := Sprite2D.new()
		spr.texture = Art.proto("gate.png")
		spr.modulate = Color(0.7, 0.75, 0.9)
		match side:
			"left", "right":
				var x := 8.0 if side == "left" else room.w * 16 - 8.0
				var y := (r0 + r1 + 1.0) * 0.5 * 16.0
				sh.size = Vector2(10, (r1 - r0 + 1) * 16)
				cs.position = Vector2(x, y)
				body.position = Vector2.ZERO
				spr.position = Vector2(x, y - 8)
				spr.scale = Vector2(1, (r1 - r0 + 1) * 0.5)
			"up", "down":
				var y2 := 8.0 if side == "up" else room.h * 16 - 8.0
				var x2 := (r0 + r1 + 1.0) * 0.5 * 16.0
				sh.size = Vector2((r1 - r0 + 1) * 16, 10)
				cs.position = Vector2(x2, y2)
				spr.position = Vector2(x2, y2)
				spr.rotation = PI * 0.5
				spr.scale = Vector2(1, (r1 - r0 + 1) * 0.5)
		cs.shape = sh
		cs.disabled = true
		body.add_child(cs)
		body.add_child(spr)
		room.add_child(body)
		gates.append({"body": body, "shape": cs})
	Au.sfx("gate")
	await get_tree().create_timer(0.45).timeout
	for g in gates:
		if is_instance_valid(g["shape"]):
			g["shape"].disabled = false
	GS.flags["gate_closed_" + current_room_id] = true

func _open_gates() -> void:
	for g in gates:
		if is_instance_valid(g["body"]):
			var tw := create_tween()
			tw.tween_property(g["body"], "modulate:a", 0.0, 0.4)
			tw.tween_callback(g["body"].queue_free)
	gates.clear()
	Au.sfx("gate", 1.3)
	GS.flags["cleared_" + current_room_id] = true
	GS.flags.erase("gate_closed_" + current_room_id)

func on_guardian_dead(_enemy: Enemy) -> void:
	GS.unlock("guardian")
	if not arena_damage:
		GS.unlock("sin_aranazos")
	_open_gates()
	show_toast("GUARDIAN DERROTADO", "La puerta se abre")
	GS.save_game()

func show_boss_bar(b: Boss) -> void:
	active_boss = b
	hud.set_boss_visible(true)
	hud.boss_fill_ratio = 1.0

func update_boss_bar(b: Boss) -> void:
	hud.boss_fill_ratio = clampf(float(b.hp) / float(b.max_hp), 0.0, 1.0)

func boss_defeated(b: Boss) -> void:
	hud.set_boss_visible(false)
	active_boss = null
	GS.flags["cleared_" + current_room_id] = true
	GS.save_game()
	if current_room_id == "corazon_b":
		_start_ending()
	else:
		on_guardian_dead(null)

# ------------------------------------------------------------------ final
func _start_ending() -> void:
	if ending_running:
		return
	ending_running = true
	player.frozen = true
	hud.set_boss_visible(false)
	flash(Color(1, 0.9, 0.7, 0.5))
	shake(8.0, 0.6)
	Au.stop_music(1.2)
	await get_tree().create_timer(1.2).timeout
	GS.unlock("corazon")
	if int(GS.stats.get("deaths", 0)) == 0:
		GS.unlock("intacta")
	if GS.playtime < 35.0 * 60.0:
		GS.unlock("fugaz")
	var pages: Array = []
	for p in Story.FINAL:
		pages.append({"who": str(p["who"]), "text": str(p["text"])})
	Au.play_music("music_final", 3.0)
	open_dialogue(pages, _after_final_dialogue)

func _after_final_dialogue() -> void:
	var pages: Array = []
	if GS.memories.size() >= Story.MEMORY_COUNT:
		GS.unlock("verdad")
		for p in Story.TRUE_END:
			pages.append({"who": str(p["who"]), "text": str(p["text"])})
	else:
		pages.append({"who": "", "text": Story.hint_missing(Story.MEMORY_COUNT - GS.memories.size())})
	open_dialogue(pages, func():
		GS.save_game()
		emit_signal("ending_finished"))
