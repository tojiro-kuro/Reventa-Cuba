extends Node2D
## Punto de entrada: flujo titulo -> intro -> juego -> epilogo.
## Tambien incluye modos de prueba (--smoke) y capturas (--shot) para CI.

var title: TitleScreen
var seq: SequenceScreen
var world: World
var mode := "title"

func _ready() -> void:
	randomize()
	GS.load_options()
	Engine.time_scale = 1.0
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		match args[0]:
			"--shot":
				_run_shots(args)
				return
			"--smoke":
				_run_smoke()
				return
			"--room":
				_run_room(args)
				return
			"--ui":
				_run_ui(args)
				return
			"--menushots":
				_run_menu_shots(args)
				return
			"--mapshot":
				_run_map_shots(args)
				return
			"--links":
				_run_links()
				return
			"--bot":
				_run_bot(args)
				return
			"--savetest":
				_run_savetest()
				return
			"--contenttest":
				_run_contenttest()
				return
	_show_title()

func _clear_root() -> void:
	for c in get_children():
		c.queue_free()

func _show_title() -> void:
	mode = "title"
	_clear_root()
	get_tree().paused = false
	title = TitleScreen.new()
	add_child(title)
	title.play_new.connect(_on_new_game)
	title.play_continue.connect(_on_continue)

func _on_new_game() -> void:
	GS.new_game()
	GS.save_game()
	_play_intro()

func _on_continue() -> void:
	if not GS.load_game():
		GS.new_game()
	GS.current_room = GS.bench_room
	_start_world({"pos": GS.bench_pos} if GS.bench_pos != Vector2.ZERO else {})

func _play_intro() -> void:
	mode = "intro"
	_clear_root()
	Au.play_music("music_title", 1.0)
	seq = SequenceScreen.new()
	add_child(seq)
	seq.finished.connect(func(): _start_world({}))
	seq.start(Story.INTRO)

func _start_world(entry: Dictionary) -> void:
	mode = "game"
	_clear_root()
	title = null
	seq = null
	world = World.new()
	add_child(world)
	if not entry.is_empty():
		world.load_room(GS.current_room, entry)
	world.ending_finished.connect(_on_ending)

func _on_ending() -> void:
	mode = "epilogue"
	world.queue_free()
	world = null
	seq = SequenceScreen.new()
	add_child(seq)
	var pages: Array = Story.EPILOGUE.duplicate()
	var s: Dictionary = GS.ending_summary()
	pages.insert(pages.size() - 1, {"text": "Recuerdos %s   ·   Logros %s\nTiempo %s   ·   Muertes %d" % [s["recuerdos"], s["logros"], s["tiempo"], s["muertes"]], "style": "center"})
	seq.finished.connect(func(): _show_title())
	seq.start(pages)

# ---------------------------------------------------------------- modos de prueba
func _make_world(room_id: String) -> void:
	GS.new_game()
	if room_id == "":
		room_id = "cuna_a"
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	world.load_room(room_id, {})

func _run_room(args: PackedStringArray) -> void:
	var rid: String = args[1] if args.size() > 1 else "cuna_a"
	GS.new_game()
	GS.has_wings = true
	GS.has_dash = true
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	world.load_room(rid, {})

func _run_shots(args: PackedStringArray) -> void:
	var outdir: String = args[1] if args.size() > 1 else "/tmp/shots"
	DirAccess.make_dir_recursive_absolute(outdir)
	GS.new_game()
	GS.has_wings = true
	GS.has_dash = true
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	var f := FileAccess.open("res://data/rooms.json", FileAccess.READ)
	var ids: Array = []
	for r in JSON.parse_string(f.get_as_text())["rooms"]:
		ids.append(str(r["id"]))
	f.close()
	var only: Array = []
	if args.size() > 2:
		for i in range(2, args.size()):
			only.append(args[i])
	# capturas limpias: las tarjetas de episodio ya estan vistas
	for z in ["cuna", "jardin", "sal", "corazon"]:
		GS.flags["ep_" + z] = true
	for rid in ids:
		if not only.is_empty() and not only.has(rid):
			continue
		world.load_room(rid, {})
		# coloca al jugador en un lugar visible y mueve un poco
		await get_tree().process_frame
		for i in 150:
			await get_tree().process_frame
		# oculta tarjetas de episodio y dialogos que queden abiertos
		world.dialogue.visible = false
		world.dialogue.active = false
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(outdir + "/room_" + str(rid) + ".png")
		print("shot: ", rid)
	get_tree().quit()

func _run_ui(args: PackedStringArray) -> void:
	var outdir: String = args[1] if args.size() > 1 else "/tmp/shots"
	DirAccess.make_dir_recursive_absolute(outdir)
	GS.new_game()
	var t := TitleScreen.new()
	add_child(t)
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(outdir + "/ui_title.png")
	# submenus del titulo: opciones, logros y confirmacion
	for shot in ["options", "achievements", "confirm"]:
		if shot == "confirm":
			t.confirm_action = "NUEVA PARTIDA"
		t._show(shot)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(outdir + "/ui_titulo_" + shot + ".png")
	t.queue_free()
	GS.new_game()
	GS.memories = ["m01"]
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	world.load_room("cuna_a", {})
	for i in 20:
		await get_tree().process_frame
	var pages: Array = []
	for line in Story.NPCS["cenizo"]["first"].slice(0, 2):
		pages.append({"who": "cenizo", "text": line})
	world.open_dialogue(pages)
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(outdir + "/ui_dialogue.png")
	world.dialogue.visible = false
	world.dialogue.active = false
	world.player.frozen = false
	world.menu.show_menu(true)
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(outdir + "/ui_menu.png")
	world.menu.tab = 2
	world.menu._refresh()
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(outdir + "/ui_logros.png")
	get_tree().quit()

func _run_savetest() -> void:
	print("=== TEST DE GUARDADO ===")
	GS.new_game()
	GS.motas = 137
	GS.memories = ["m01", "m04"]
	GS.tablets = ["t01"]
	GS.has_wings = true
	GS.nail_damage = 2
	GS.max_masks = 6
	GS.flags["talked_cenizo"] = true
	GS.achievements["farolero"] = true
	GS.bench_room = "jardin_c"
	GS.bench_pos = Vector2(64, 200)
	GS.stats["kills"] = 9
	var ok_save := GS.save_game()
	# ensucia el estado y vuelve a cargar
	GS.new_game()
	var ok_load := GS.load_game()
	var checks := {
		"guardado": ok_save,
		"cargado": ok_load,
		"motas": GS.motas == 137,
		"recuerdos": GS.memories.size() == 2,
		"tablillas": GS.tablets.size() == 1,
		"alas": GS.has_wings == true,
		"dano": GS.nail_damage == 2,
		"mascaras_max": GS.max_masks == 6,
		"flags": GS.flags.has("talked_cenizo"),
		"logros": GS.has_achievement("farolero"),
		"farol_sala": GS.bench_room == "jardin_c",
		"farol_pos": GS.bench_pos.distance_to(Vector2(64, 200)) < 0.5,
		"kills": int(GS.stats["kills"]) == 9,
	}
	var fails := 0
	for k in checks.keys():
		if not bool(checks[k]):
			fails += 1
			print("  FALLO:", k)
	print("=== guardado: %d/%d OK ===" % [checks.size() - fails, checks.size()])
	GS.delete_save()
	get_tree().quit(1 if fails > 0 else 0)

func _run_contenttest() -> void:
	print("=== TEST DE CONTENIDO Y ENCARGOS ===")
	var checks := {}
	# 1) todos los recuerdos estan asignados exactamente una vez (salas, encargos, Hilo)
	var assigned: Array = []
	for rid in Story.MEM_BY_ROOM.keys():
		assigned += Story.MEM_BY_ROOM[rid]
	for q in Story.QUESTS:
		assigned.append(str(q["memory"]))
	assigned.append("m16")
	checks["recuerdos_asignados_una_vez"] = assigned.size() == Story.MEMORIES.size() and Story.MEMORIES.keys().all(func(k): return assigned.count(k) == 1)
	checks["recuerdos_total_16"] = Story.MEMORY_COUNT == Story.MEMORIES.size()
	checks["logros_21"] = GS.ACHIEVEMENTS.size() == 21
	# 2) tablillas referenciadas existen
	var tabs_ok := true
	for rid in Story.TAB_BY_ROOM.keys():
		for t in Story.TAB_BY_ROOM[rid]:
			tabs_ok = tabs_ok and Story.TABLETS.has(t)
	checks["tablillas_validas"] = tabs_ok
	# 3) salas: cada NPC colocado tiene dialogo y sprite; cada episodio tiene zona
	var f := FileAccess.open("res://data/rooms.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	var npc_ok := true
	var zones := {}
	for r in data["rooms"]:
		zones[str(r["zone"])] = true
		var n := str(r.get("npc", ""))
		if n != "":
			npc_ok = npc_ok and Story.NPCS.has(n) and Art.SHEETS.has("npc_" + n)
			print("  npc en sala ", r["id"], " -> ", n)
	checks["npcs_con_dialogo_y_sprite"] = npc_ok
	var ep_ok := true
	for z in Story.EPISODES.keys():
		ep_ok = ep_ok and zones.has(z) and not Story.episode_card(z).is_empty()
	checks["episodios_con_zona"] = ep_ok
	checks["episodio_inexistente_vacio"] = Story.episode_card("nope").is_empty()
	# 3b) variantes de dialogo: NPC real, texto no vacio y condiciones validas
	var var_ok := true
	var known := ["always", "wings", "dash"]
	for who in Story.VARIANTS.keys():
		var_ok = var_ok and Story.NPCS.has(who)
		for v in Story.VARIANTS[who]:
			var_ok = var_ok and not (v["lines"] as Array).is_empty()
			for part in str(v["if"]).split("&"):
				var c := part.strip_edges()
				var valid := c in known or c.begins_with("flag:") or c.begins_with("noflag:") or c.begins_with("quest_done:") or c.begins_with("mem>=") or c.begins_with("deaths>=")
				if not valid:
					print("  condicion invalida: ", c)
				var_ok = var_ok and valid
	checks["variantes_dialogo_validas"] = var_ok
	# 4) encargos: progreso medido desde la aceptacion, estados y recompensas
	GS.new_game()
	var q: Dictionary = Story.QUESTS[0]
	checks["encargo_bloqueado_al_inicio"] = GS.quest_state("vasijas") == "locked"
	GS.flags["qon_vasijas"] = true
	GS.flags["qstart_vasijas"] = 4
	GS.stats["vases"] = 4 + 9
	checks["encargo_progreso_9"] = GS.quest_progress(q) == 9
	GS.stats["vases"] = 4 + 99
	checks["encargo_progreso_tope"] = GS.quest_progress(q) == 15
	checks["encargo_activo"] = GS.quest_state("vasijas") == "active"
	GS.flags["qdone_vasijas"] = true
	checks["encargo_completado"] = GS.quest_state("vasijas") == "done"
	var fq := Story.quest("faroles")
	for i in 6:
		GS.flags["bench_sala_%d" % i] = true
	checks["encargo_faroles_6"] = GS.quest_progress(fq) == 6
	# 5) recuerdos: sin duplicar y logro al completar 16
	GS.memories = []
	checks["recuerdo_nuevo"] = GS.add_memory("m01") == true
	checks["recuerdo_no_duplica"] = GS.add_memory("m01") == false and GS.memories.size() == 1
	for k in Story.MEMORIES.keys():
		GS.add_memory(k)
	checks["recuerdos_16_logro"] = GS.memories.size() == 16 and GS.has_achievement("recuerdos")
	# 6) el resumen de guardado usa el total real
	checks["resumen_recuerdos"] = GS.ending_summary()["recuerdos"] == "16/16"
	var fails := 0
	for k in checks.keys():
		if not bool(checks[k]):
			fails += 1
			print("  FALLO:", k)
	print("=== contenido: %d/%d OK ===" % [checks.size() - fails, checks.size()])
	GS.new_game()
	get_tree().quit(1 if fails > 0 else 0)

func _run_bot(args: PackedStringArray) -> void:
	var seconds: int = int(args[1]) if args.size() > 1 else 120
	print("=== BOT: %d s ===" % seconds)
	GS.new_game()
	GS.has_wings = true
	GS.has_dash = true
	GS.nail_damage = 3
	GS.max_masks = 50
	GS.set_masks(50)
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	world.load_room("cuna_a", {})
	var reached: Array = ["cuna_a"]
	var last_x := 0.0
	var stuck := 0.0
	var frames := seconds * 60
	for i in frames:
		var p: Player = world.player
		if p and not p.dead:
			Input.action_press("move_right")
			var tx := int(floor((p.global_position.x + 14) / 16.0))
			var ty := int(floor((p.global_position.y + 10) / 16.0))
			var gap := not world.room.is_solid_tile(tx, ty + 1) and not world.room.is_solid_tile(tx, ty + 2)
			var wall := p.is_on_wall()
			if (wall or gap or stuck > 0.35) and p.is_on_floor():
				Input.action_press("jump")
				if i % 6 == 0:
					Input.action_release("jump")
			else:
				Input.action_release("jump")
			if i % 30 == 0:
				Input.action_press("attack")
			elif i % 30 == 3:
				Input.action_release("attack")
			if stuck > 1.2 and GS.has_dash:
				Input.action_press("dash")
			elif i % 7 == 0:
				Input.action_release("dash")
			if absf(p.global_position.x - last_x) < 0.5:
				stuck += 1.0 / 60.0
			else:
				stuck = 0.0
			last_x = p.global_position.x
			if not reached.has(world.current_room_id):
				reached.append(world.current_room_id)
				print("  alcanzada: %s  t=%.1fs  mascaras=%d" % [world.current_room_id, i / 60.0, GS.masks])
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_release("attack")
	print("=== BOT FIN: salas alcanzadas %s ===" % str(reached))
	get_tree().quit()

func _run_links() -> void:
	print("=== TEST DE CONEXIONES ===")
	GS.new_game()
	GS.has_wings = true
	GS.has_dash = true
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	var f := FileAccess.open("res://data/rooms.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	var rooms := {}
	for r in data["rooms"]:
		rooms[str(r["id"])] = r
	var fails := 0
	var total := 0
	for rid in rooms.keys():
		for e in rooms[rid]["exits"]:
			total += 1
			world.load_room(rid, {})
			await get_tree().process_frame
			var side := str(e["side"])
			var mid := (float(e["r0"]) + float(e["r1"]) + 1.0) * 0.5 * 16.0
			var pos := Vector2.ZERO
			match side:
				"left": pos = Vector2(20, mid)
				"right": pos = Vector2(world.room.w * 16 - 20, mid)
				"up": pos = Vector2(mid, 24)
				"down": pos = Vector2(mid, world.room.h * 16 - 24)
			world.player.global_position = pos
			world.transition_to(str(e["to"]), side)
			var guard := 0
			while world.transitioning and guard < 400:
				await get_tree().process_frame
				guard += 1
			var ok: bool = world.current_room_id == str(e["to"])
			var p: Vector2 = world.player.global_position
			var inside: bool = p.x > -30 and p.x < world.room.w * 16 + 30 and p.y > -30 and p.y < world.room.h * 16 + 40
			print("  %-12s %-5s -> %-12s %s  (jugador %s, sala=%s, guard=%d)" % [rid, side, str(e["to"]), "OK" if ok else "FALLO", str(p.round()), world.current_room_id, guard])
			if not ok:
				fails += 1
			elif not inside:
				print("     ! aparicion fuera de la sala: %s" % str(p))
				fails += 1
	print("=== %d/%d conexiones OK ===" % [total - fails, total])
	get_tree().quit(1 if fails > 0 else 0)

func _run_smoke() -> void:
	print("=== SMOKE TEST ===")
	GS.new_game()
	GS.has_wings = true
	GS.has_dash = true
	var f := FileAccess.open("res://data/rooms.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	var ids: Array = []
	for r in data["rooms"]:
		ids.append(str(r["id"]))
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	var fails := 0
	for rid in ids:
		world.load_room(rid, {})
		await get_tree().process_frame
		var r: Room = world.room
		# comprueba colisiones y entidades
		var n_enemies := r.enemies.size()
		var n_items := r.interactables.size()
		# simula entrada: mover a la derecha y saltar durante 40 frames
		Input.action_press("move_right")
		for i in 40:
			if i % 14 == 0:
				Input.action_press("jump")
			if i % 14 == 3:
				Input.action_release("jump")
			if i % 20 == 0:
				Input.action_press("attack")
			if i % 20 == 2:
				Input.action_release("attack")
			await get_tree().physics_frame
		Input.action_release("move_right")
		Input.action_release("jump")
		Input.action_release("attack")
		var pos: Vector2 = world.player.global_position
		var in_bounds: bool = pos.x > -40 and pos.x < r.w * 16 + 40 and pos.y > -40 and pos.y < r.h * 16 + 60
		print("  %-12s %dx%d  enemigos=%d props=%d jugador=%s %s" % [
			rid, r.w, r.h, n_enemies, n_items, str(pos.round()), "OK" if in_bounds else "FUERA"])
		if not in_bounds:
			fails += 1
	print("=== FIN: %d fallos ===" % fails)
	get_tree().quit(1 if fails > 0 else 0)

## Capturas del menu principal en distintos momentos de su animacion.
func _run_menu_shots(args: PackedStringArray) -> void:
	var outdir: String = args[1] if args.size() > 1 else "/tmp/menu"
	DirAccess.make_dir_recursive_absolute(outdir)
	GS.new_game()
	var t := TitleScreen.new()
	add_child(t)
	await get_tree().create_timer(0.35).timeout
	await _save_shot(outdir + "/menu_01_entrada.png")
	await get_tree().create_timer(2.4).timeout
	await _save_shot(outdir + "/menu_02_principal.png")
	t.sel = 2
	t._rebuild()
	await get_tree().create_timer(0.07).timeout
	await _save_shot(outdir + "/menu_03_cursor_deslizando.png")
	await get_tree().create_timer(0.9).timeout
	await _save_shot(outdir + "/menu_04_seleccion.png")
	t._show("options")
	await get_tree().create_timer(0.6).timeout
	await _save_shot(outdir + "/menu_05_opciones.png")
	t.sel = 0
	t._show("achievements")
	t.sel = 4
	t._rebuild()
	await get_tree().create_timer(0.6).timeout
	await _save_shot(outdir + "/menu_06_logros.png")
	t.confirm_action = "NUEVA PARTIDA"
	t._show("confirm")
	await get_tree().create_timer(0.6).timeout
	await _save_shot(outdir + "/menu_07_confirmar.png")
	t.queue_free()
	get_tree().quit()

func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

## Capturas del mapa del mundo: exploracion parcial y mapa completo.
func _run_map_shots(args: PackedStringArray) -> void:
	var outdir: String = args[1] if args.size() > 1 else "/tmp/map"
	DirAccess.make_dir_recursive_absolute(outdir)
	GS.new_game()
	GS.has_wings = true
	GS.has_dash = true
	world = World.new()
	add_child(world)
	await get_tree().process_frame
	world.load_room("jardin_b", {"pos": Vector2(120, 200)})
	await get_tree().process_frame
	for id in ["cuna_a", "cuna_b", "cuna_c", "cuna_d", "jardin_a", "jardin_b"]:
		world.visited[id] = true
	world.world_map.open_map(world.rooms, world.visited, "jardin_b", Vector2(120, 200), "cuna_a", Vector2(96, 144))
	world.world_map.cursor = "cuna_c"
	world.world_map._cam_target = world.world_map._cam_for("cuna_c")
	world.world_map._cam = world.world_map._cam_target
	world.world_map._ripple = 2.0
	await get_tree().create_timer(0.3).timeout
	await _save_shot(outdir + "/map_01_parcial.png")
	world.world_map.close_map()
	for id in world.rooms.keys():
		world.visited[id] = true
	world.world_map.open_map(world.rooms, world.visited, "sal_b", Vector2(200, 120), "cuna_a", Vector2(96, 144))
	world.world_map.cursor = "corazon_a"
	world.world_map._cam_target = world.world_map._cam_for("corazon_a")
	world.world_map._cam = world.world_map._cam_target
	world.world_map._ripple = 2.0
	await get_tree().create_timer(0.3).timeout
	await _save_shot(outdir + "/map_02_completo.png")
	world.world_map.close_map()
	# zoom maximo sobre la zona del Corazon
	world.world_map.open_map(world.rooms, world.visited, "corazon_b", Vector2(100, 100), "cuna_a", Vector2(96, 144))
	world.world_map.zoom_i = 2
	world.world_map.cursor = "corazon_b"
	world.world_map._cam_target = world.world_map._cam_for("corazon_b")
	world.world_map._cam = world.world_map._cam_target
	world.world_map._ripple = 2.0
	await get_tree().create_timer(0.3).timeout
	await _save_shot(outdir + "/map_03_zoom.png")
	world.world_map.close_map()
	get_tree().quit()

