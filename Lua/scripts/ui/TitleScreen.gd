class_name TitleScreen
extends CanvasLayer
## Menu principal con presencia de juego de recreativa.
## - Lúa en reposo junto al menu, con su halo calido que respira.
## - Logo que cae con rebote, brillo pulsante y subtitulo que se escribe letra a letra.
## - Cursor que se desliza entre opciones, las opciones entran en cascada y las pantallas se funden.
## - Rayos de luz, viñeta, luciernagas y lineas CRT si estan activadas.
## Texto legible: Silkscreen a 8 px y VT323 a 16 px, con contorno oscuro.
## Controles: flechas/WASD o tactil para moverse, E/ESPACIO o salto para elegir, ESC/pausa para volver.

signal play_new
signal play_continue

const SOFT := Color("#b4bedc")
const DIM_TXT := Color("#8f9bc0")
const PANEL_BG := Color(0.03, 0.04, 0.09, 0.97)
const LEVELS := [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
const ACH_ROWS := 8
const HERO_POS := Vector2(44, 150)
const HERO_SCALE := 2.5
const MAIN_X := 92.0
const OPT_STEP := 12.0           # paso entre filas de Opciones (8 filas en el panel)
const MAIN_W := 200.0
const ROW_Y := 82.0
const ROW_H := 16.0

var screen := "main"
var sel := 0
var main_sel := 0
var confirm_action := ""
var ach_ids: Array = []
var motes: Array = []
var t := 0.0
var entrance_t := 0.0
var root: Control
var page: Control
var bg_node: Control
var motes_node: Control
var hero: Sprite2D
var logo: Label
var logo_glow: Label
var sub: Label
var scan: Control
var cursor: Control
var cursor_y := -100.0
var main_labels: Array[Label] = []

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = true
	Touch.menu_tap.connect(_on_menu_tap)
	Touch.menu_mode = true
	tree_exiting.connect(func() -> void: Touch.menu_mode = false)
	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(_draw_bg)
	add_child(bg)
	bg_node = bg
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var v := Control.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.draw.connect(_draw_motes)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	motes_node = v

	# Lúa en reposo, a la izquierda del menu
	hero = Art.sprite("player")
	hero.position = HERO_POS
	hero.scale = Vector2(HERO_SCALE, HERO_SCALE)
	hero.modulate.a = 0.0
	root.add_child(hero)

	# Logo: resplandor detras y texto encima
	logo_glow = Label.new()
	logo_glow.text = "LÚA"
	logo_glow.label_settings = Ui.settings(30, Color(1.0, 0.82, 0.45, 0.45), Ui.font_title, 7)
	logo_glow.size = Vector2(384, 34)
	logo_glow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(logo_glow)
	logo = Ui.title_label("LÚA", 30, Ui.GOLD)
	logo.size = Vector2(384, 34)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(logo)

	sub = _txt(root, "Y LA ÚLTIMA CHISPA", 0, 50, 384, 8, Ui.PALE)
	_txt(root, "v1.0", 6, 4, 84, 8, SOFT, HORIZONTAL_ALIGNMENT_LEFT)

	scan = Control.new()
	scan.set_anchors_preset(Control.PRESET_FULL_RECT)
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scan.draw.connect(_draw_scan)
	add_child(scan)

	for i in 56:
		motes.append([randf() * 384.0, randf() * 216.0, randf_range(2.0, 9.0), randf_range(0.15, 0.7), randf_range(0.6, 1.6)])
	Au.play_music("music_title", 2.0)
	_show("main")

# --- utilidades de construccion -------------------------------------------

func _txt(parent: Control, text: String, x: float, y: float, w: float, size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER, bold := false, font: FontFile = null) -> Label:
	var l := Label.new()
	l.text = text
	var f: FontFile = font if font != null else (Ui.font_bold if bold else Ui.font_main)
	l.label_settings = Ui.settings(size, color, f, 1)
	l.position = Vector2(x, y)
	l.size = Vector2(w, size + 8)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _panel(parent: Control, x: float, y: float, w: float, h: float) -> void:
	var p := Panel.new()
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", Ui.panel_style(PANEL_BG, Ui.GOLD_DIM, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	# esquinas doradas: marco de recreativa
	var c := Control.new()
	c.position = Vector2(x - 4, y - 4)
	c.size = Vector2(w + 8, h + 8)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: _corners(c, w + 8, h + 8))
	parent.add_child(c)

func _corners(c: Control, w: float, h: float) -> void:
	var col := Ui.GOLD
	var L := 8.0
	for p in [Vector2(0, 0), Vector2(w, 0), Vector2(0, h), Vector2(w, h)]:
		var sx := 1.0 if p.x == 0.0 else -1.0
		var sy := 1.0 if p.y == 0.0 else -1.0
		c.draw_line(p, p + Vector2(L * sx, 0), col, 2.0)
		c.draw_line(p, p + Vector2(0, L * sy), col, 2.0)

func _new_page() -> void:
	if page != null:
		root.remove_child(page)
		page.queue_free()
	page = Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(page)

# --- pantallas -------------------------------------------------------------

func _show(name: String) -> void:
	screen = name
	sel = main_sel if name == "main" else 0
	_rebuild()
	# fundido de entrada de la pantalla
	page.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(page, "modulate:a", 1.0, 0.18)

func _rebuild() -> void:
	_new_page()
	cursor = null
	main_labels.clear()
	match screen:
		"main": _build_main()
		"options": _build_options()
		"achievements": _build_achievements()
		"confirm": _build_confirm()

func _main_items() -> Array[String]:
	var list: Array[String] = []
	if GS.has_save():
		list.append("CONTINUAR")
	list.append("NUEVA PARTIDA")
	list.append("LOGROS")
	list.append("OPCIONES")
	if GS.has_save():
		list.append("BORRAR PARTIDA")
	list.append("SALIR")
	return list

func _build_main() -> void:
	var list := _main_items()
	var h := ROW_H * list.size() + 12
	_panel(page, MAIN_X, 74, MAIN_W, h)
	# cursor: resaltado y triangulos a ambos lados, se desliza con lerp
	cursor = Control.new()
	cursor.set_anchors_preset(Control.PRESET_FULL_RECT)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.draw.connect(_draw_cursor)
	page.add_child(cursor)
	var target := ROW_Y + sel * ROW_H + 4.0
	if cursor_y < 0.0:
		cursor_y = target
	for i in list.size():
		var active := i == sel
		var l := _txt(page, list[i], MAIN_X, ROW_Y + i * ROW_H, MAIN_W, 8,
			Ui.GOLD if active else Ui.PALE, HORIZONTAL_ALIGNMENT_CENTER, active)
		main_labels.append(l)
	var hint := "cursores: elegir  ·  E: confirmar  ·  ESC: volver"
	var hx := 0.0
	var hy := 192.0
	var hw := 384.0
	var ha := HORIZONTAL_ALIGNMENT_CENTER
	if Touch.is_on():
		# esquina superior izquierda, a la izquierda del logo: el stick y los botones ocupan la parte baja
		hint = "toca una opción"
		hx = 6.0
		hy = 14.0
		hw = 140.0
		ha = HORIZONTAL_ALIGNMENT_LEFT
	_txt(page, hint, hx, hy, hw, 16, SOFT, ha, false, Ui.font_soft)

func _opt_rows() -> Array:
	var crt := "SÍ" if bool(GS.options.get("crt", true)) else "NO"
	var shake := "SÍ" if bool(GS.options.get("shake", true)) else "NO"
	var music := "%d%%" % int(round(float(GS.options.get("music", 0.8)) * 100.0))
	var sfx := "%d%%" % int(round(float(GS.options.get("sfx", 0.9)) * 100.0))
	var touch: String = str(GS.options.get("touch", "auto"))
	touch = {"auto": "AUTO", "on": "SÍ", "off": "NO"}.get(touch, "AUTO")
	return [
		["Scanlines CRT", crt],
		["Vibración de pantalla", shake],
		["Volumen música", music],
		["Volumen efectos", sfx],
		["Controles táctiles", touch],
		["Contador de FPS", "SÍ" if Quality.counter_on() else "NO"],
		["Límite de FPS", Quality.fps_label()],
		["Volver", ""],
	]

func _build_options() -> void:
	_panel(page, 40, 40, 304, 150)
	_txt(page, "OPCIONES", 40, 50, 304, 8, Ui.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var rows := _opt_rows()
	for i in rows.size():
		var active := i == sel
		var y := 72 + i * OPT_STEP
		var col := Ui.GOLD if active else Ui.PALE
		_txt(page, ("> " if active else "  ") + str(rows[i][0]), 56, y, 200, 8, col, HORIZONTAL_ALIGNMENT_LEFT, active)
		if str(rows[i][1]) != "":
			_txt(page, str(rows[i][1]), 232, y, 96, 8, col, HORIZONTAL_ALIGNMENT_RIGHT, active)
	_txt(page, "izq/der: cambiar  ·  ESC: volver", 40, 172, 304, 16, SOFT, HORIZONTAL_ALIGNMENT_CENTER, false, Ui.font_soft)

func _build_achievements() -> void:
	ach_ids = GS.ACHIEVEMENTS.keys()
	var total := ach_ids.size()
	_panel(page, 12, 10, 360, 196)
	_txt(page, "LOGROS   %d / %d" % [GS.unlocked_count(), total], 12, 20, 360, 8, Ui.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var top: int = clampi(sel - ACH_ROWS + 1, 0, maxi(0, total - ACH_ROWS))
	for r in ACH_ROWS:
		var idx := top + r
		if idx >= total:
			break
		var id := str(ach_ids[idx])
		var a: Dictionary = GS.ACHIEVEMENTS[id]
		var unlocked := GS.has_achievement(id)
		var shown_name := str(a["name"]) if (unlocked or not bool(a["hidden"])) else "???"
		var active := idx == sel
		var col := Ui.WHITE if active else (Ui.GOLD if unlocked else DIM_TXT)
		var mark := "*" if unlocked else "-"
		_txt(page, ("> " if active else "  ") + mark + " " + shown_name, 24, 36 + r * 14, 336, 8, col, HORIZONTAL_ALIGNMENT_LEFT, active)
	if total > ACH_ROWS:
		_txt(page, "%d-%d de %d" % [top + 1, mini(top + ACH_ROWS, total), total], 12, 36 + ACH_ROWS * 14, 360, 8, SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	if total > 0:
		var cur := str(ach_ids[sel])
		var ca: Dictionary = GS.ACHIEVEMENTS[cur]
		var desc := str(ca["desc"]) if (GS.has_achievement(cur) or not bool(ca["hidden"])) else "Logro oculto. Sigue jugando para descubrirlo."
		var d := _txt(page, desc, 24, 150, 336, 16, Ui.PALE, HORIZONTAL_ALIGNMENT_LEFT, false, Ui.font_soft)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size = Vector2(336, 34)
	_txt(page, "cursores: navegar · ESC: volver", 12, 190, 360, 16, SOFT, HORIZONTAL_ALIGNMENT_CENTER, false, Ui.font_soft)

func _build_confirm() -> void:
	var msg := "Empezar de cero\nborra la partida guardada."
	if confirm_action == "BORRAR PARTIDA":
		msg = "¿Borrar la partida guardada?\nNo se puede deshacer."
	_panel(page, 62, 70, 260, 110)
	var m := _txt(page, msg, 74, 84, 236, 16, Ui.PALE, HORIZONTAL_ALIGNMENT_CENTER, false, Ui.font_soft)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.size = Vector2(236, 48)
	var opts := ["SÍ", "NO"]
	for i in opts.size():
		var active := i == sel
		_txt(page, ("> " + opts[i] + " <") if active else opts[i], 62, 140 + i * 16, 260, 8,
			Ui.GOLD if active else Ui.PALE, HORIZONTAL_ALIGNMENT_CENTER, active)

# --- entrada y animacion -----------------------------------------------------

func _count() -> int:
	match screen:
		"main": return _main_items().size()
		"options": return 6
		"achievements": return GS.ACHIEVEMENTS.size()
		"confirm": return 2
	return 0

func _process(delta: float) -> void:
	t += delta
	entrance_t += delta
	_animate_logo(delta)
	_animate_hero()
	_animate_main_entrance()
	for m in motes:
		m[1] -= m[2] * delta * m[4]
		m[0] += sin(t * 0.7 + m[3] * 6.0) * 0.18
		if m[1] < -4:
			m[1] = 220
			m[0] = randf() * 384.0
	if motes_node:
		motes_node.queue_redraw()
	if bg_node:
		bg_node.queue_redraw()
	if scan:
		scan.queue_redraw()
	if cursor and screen == "main":
		cursor_y = lerpf(cursor_y, ROW_Y + sel * ROW_H + 4.0, clampf(delta * 16.0, 0.0, 1.0))
		cursor.queue_redraw()

	var n := _count()
	if n == 0:
		return
	if Input.is_action_just_pressed("move_down"):
		sel = (sel + 1) % n
		Au.sfx("select")
		_rebuild()
	elif Input.is_action_just_pressed("move_up"):
		sel = (sel - 1 + n) % n
		Au.sfx("select")
		_rebuild()
	elif screen == "options" and Input.is_action_just_pressed("move_left"):
		_opt_change(-1)
	elif screen == "options" and Input.is_action_just_pressed("move_right"):
		_opt_change(1)
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
		Au.sfx("confirm")
		_activate()
	elif screen != "main" and Input.is_action_just_pressed("pause"):
		Au.sfx("select")
		_back()

func _animate_logo(delta: float) -> void:
	# caida con rebote en la entrada
	var k := clampf(entrance_t / 0.8, 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 3.0)
	var bob := sin(t * 1.3) * 1.5
	var base_y := 14.0 - (1.0 - k) * 60.0 + bob
	logo.position = Vector2(0, base_y)
	logo.modulate.a = k
	logo_glow.position = Vector2(0, base_y)
	logo_glow.modulate.a = (0.45 + 0.4 * sin(t * 2.2)) * k
	# subtitulo que se escribe
	var chars := int(clampf((entrance_t - 0.7) * 20.0, 0.0, 99.0))
	sub.visible_characters = chars

func _animate_hero() -> void:
	if hero == null:
		return
	Art.set_anim(hero, "player", "idle", t)
	hero.position = HERO_POS + Vector2(0, sin(t * 2.0) * 1.0)
	hero.modulate.a = clampf((entrance_t - 0.3) / 0.6, 0.0, 1.0)

func _animate_main_entrance() -> void:
	if screen != "main":
		return
	for i in main_labels.size():
		var a := clampf((entrance_t - 0.45 - i * 0.09) / 0.28, 0.0, 1.0)
		var l := main_labels[i]
		l.modulate.a = a
		l.position.x = MAIN_X + (1.0 - a) * 26.0

func _draw_cursor() -> void:
	if cursor == null or screen != "main":
		return
	var y := cursor_y
	var c := cursor
	c.draw_rect(Rect2(MAIN_X + 4, y - 7, MAIN_W - 8, 14), Color(1.0, 0.83, 0.47, 0.10 + 0.04 * sin(t * 6.0)))
	var bob := sin(t * 8.0) * 1.5
	var lx := MAIN_X - 10 + bob
	var rx := MAIN_X + MAIN_W + 10 - bob
	c.draw_colored_polygon(PackedVector2Array([Vector2(lx, y - 4), Vector2(lx + 5, y), Vector2(lx, y + 4)]), Ui.GOLD)
	c.draw_colored_polygon(PackedVector2Array([Vector2(rx, y - 4), Vector2(rx - 5, y), Vector2(rx, y + 4)]), Ui.GOLD)

## Toque corto sobre una opcion: la elige y la confirma (como el boton de salto).
func _on_menu_tap(p: Vector2) -> void:
	if not is_inside_tree():
		return
	var before := screen
	match screen:
		"main":
			for i in _main_items().size():
				var y := ROW_Y + i * ROW_H
				if p.x >= MAIN_X and p.x <= MAIN_X + MAIN_W and p.y >= y - 3.0 and p.y < y + ROW_H - 3.0:
					sel = i
					Au.sfx("confirm")
					_activate()
					break
		"options":
			for i in _opt_rows().size():
				var y := 72 + i * OPT_STEP
				if p.x >= 40 and p.x <= 344 and p.y >= y - 3.0 and p.y < y + 13.0:
					sel = i
					Au.sfx("confirm")
					_activate()
					break
		"confirm":
			for i in 2:
				var y := 140 + i * 16
				if p.x >= 62 and p.x <= 322 and p.y >= y - 3.0 and p.y < y + 13.0:
					sel = i
					Au.sfx("confirm")
					_activate()
					break
		"achievements":
			Au.sfx("select")
			_back()
	# si la opcion no cambio de pantalla, se redibuja para mostrar el nuevo valor
	if is_inside_tree() and screen == before and screen != "":
		_rebuild()

## Vuelve al menu principal desde cualquier submenu o confirmacion.
func _back() -> void:
	_show("main")

func _activate() -> void:
	match screen:
		"main": _activate_main()
		"options": _opt_change(0)
		"achievements": _back()
		"confirm":
			if sel == 0:
				if confirm_action == "NUEVA PARTIDA":
					emit_signal("play_new")
				else:
					GS.delete_save()
					get_tree().change_scene_to_file("res://scenes/Main.tscn")
			else:
				_show("main")

func _activate_main() -> void:
	var item := _main_items()[sel]
	match item:
		"CONTINUAR":
			emit_signal("play_continue")
		"NUEVA PARTIDA":
			if GS.has_save():
				confirm_action = "NUEVA PARTIDA"
				main_sel = sel
				_show("confirm")
			else:
				emit_signal("play_new")
		"LOGROS":
			main_sel = sel
			_show("achievements")
		"OPCIONES":
			main_sel = sel
			_show("options")
		"BORRAR PARTIDA":
			confirm_action = "BORRAR PARTIDA"
			main_sel = sel
			_show("confirm")
		"SALIR":
			get_tree().quit()

func _opt_change(dir: int) -> void:
	match sel:
		0:
			GS.options["crt"] = not bool(GS.options.get("crt", true))
			GS.save_options()
		1:
			GS.options["shake"] = not bool(GS.options.get("shake", true))
			GS.save_options()
		2, 3:
			var key := "music" if sel == 2 else "sfx"
			var v := float(GS.options.get(key, 0.8 if sel == 2 else 0.9))
			var idx := 0
			for i in LEVELS.size():
				if absf(LEVELS[i] - v) < absf(LEVELS[idx] - v):
					idx = i
			var nxt: int
			if dir == 0:
				nxt = (idx + 1) % LEVELS.size()
			else:
				nxt = clampi(idx + dir, 0, LEVELS.size() - 1)
			GS.options[key] = LEVELS[nxt]
			GS.save_options()
			if sel == 2:
				Au.set_music_volume(LEVELS[nxt])
			else:
				Au.set_sfx_volume(LEVELS[nxt])
				Au.sfx("select", 1.2, -8.0)
		4:
			var nxt_touch := {"auto": "on", "on": "off", "off": "auto"}
			GS.options["touch"] = nxt_touch.get(str(GS.options.get("touch", "auto")), "auto")
			GS.save_options()
		5:
			Quality.toggle_counter()
		6:
			Quality.cycle_fps()
		7:
			if dir == 0:
				_show("main")
			return
	_rebuild()

# --- fondo, luz y efectos -----------------------------------------------------

func _draw_bg() -> void:
	var bg := bg_node
	if bg == null:
		return
	var tex := Art.bg("cuna", 0)
	bg.draw_texture_rect(tex, Rect2(0, 0, 384, 216), false)
	bg.draw_texture_rect(Art.bg("cuna", 1), Rect2(0, 90, 384, 126), false)
	bg.draw_texture_rect(Art.bg("cuna", 2), Rect2(0, 130, 384, 86), false)
	bg.draw_rect(Rect2(0, 0, 384, 216), Color(0.02, 0.03, 0.07, 0.30))

	# rayos de luz desde arriba, lentos y suaves
	var ray_a := 0.035 + 0.02 * sin(t * 0.9)
	for i in 5:
		var ang := -0.5 + i * 0.25 + sin(t * 0.25 + i) * 0.04
		var dir := Vector2(sin(ang), cos(ang))
		var perp := Vector2(-dir.y, dir.x)
		var p0 := Vector2(192, -10)
		bg.draw_colored_polygon(PackedVector2Array([
			p0 + perp * 4.0, p0 - perp * 4.0,
			p0 + dir * 260.0 - perp * 60.0, p0 + dir * 260.0 + perp * 60.0,
		]), Color(1.0, 0.85, 0.5, ray_a))

	# halo grande tras el logo
	var glow := Art.proto("particle.png")
	var pulse := 0.75 + 0.25 * sin(t * 1.6)
	bg.draw_texture_rect(glow, Rect2(92, -10, 200, 90), false, Color(1.0, 0.8, 0.45, 0.22 * pulse))

	# halo del farol de Lúa (en su mano)
	var lamp := HERO_POS + Vector2(9, -16) * HERO_SCALE * 0.5
	var lp := 0.8 + 0.2 * sin(t * 3.1) + 0.05 * sin(t * 11.0)
	bg.draw_texture_rect(glow, Rect2(lamp - Vector2(36, 36), Vector2(72, 72)), false, Color(1.0, 0.82, 0.45, 0.45 * lp))
	bg.draw_texture_rect(glow, Rect2(lamp - Vector2(10, 10), Vector2(20, 20)), false, Color(1.5, 1.3, 0.9, 0.9 * lp))

	# viñeta
	for i in 14:
		var a := 0.018 * (14 - i) / 14.0 * 4.0
		var m := float(i) * 3.0
		bg.draw_rect(Rect2(0, 0, 384, m), Color(0, 0, 0, a))
		bg.draw_rect(Rect2(0, 216 - m, 384, m), Color(0, 0, 0, a))
		bg.draw_rect(Rect2(0, 0, m, 216), Color(0, 0, 0, a))
		bg.draw_rect(Rect2(384 - m, 0, m, 216), Color(0, 0, 0, a))

func _draw_motes() -> void:
	var v := motes_node
	var tex := Art.proto("particle.png")
	for m in motes:
		var a: float = m[3] * (0.7 + 0.3 * sin(t * m[4] * 3.0 + m[0]))
		v.draw_texture_rect(tex, Rect2(m[0], m[1], 2, 2), false, Color(1.5, 1.3, 0.8, a))

func _draw_scan() -> void:
	if not bool(GS.options.get("crt", true)):
		return
	var s := scan
	var y := 0.0
	while y < 216.0:
		s.draw_line(Vector2(0, y), Vector2(384, y), Color(0, 0, 0, 0.14), 1.0)
		y += 3.0
