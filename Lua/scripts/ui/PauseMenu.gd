class_name PauseMenu
extends CanvasLayer
## Menu de pausa con estado, mejoras (solo en faroles), logros y opciones.

signal closed

const TABS := ["ESTADO", "DIARIO", "MEJORAS", "LOGROS", "OPCIONES"]

const UPGRADES := [
	{"id": "nail", "name": "LUZ MAS FIRME", "desc": "+1 de dano con el farol", "cost": 120, "max": 3},
	{"id": "mask", "name": "MASCARA DE CENIZA", "desc": "+1 mascara de vida", "cost": 180, "max": 3},
	{"id": "soul", "name": "ALIENTO LARGO", "desc": "+20 de alma maxima", "cost": 90, "max": 3},
]

var tab := 0
var sel := 0
var scroll := 0
var open := false
var bench_mode := false
var root: Control
var title: Label
var body: RichTextLabel
var footer: Label
var msg := ""
var msg_t := 0.0

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.09, 0.93)
	root.add_child(bg)
	var p := Ui.panel(Vector2(360, 196), Color(0.06, 0.07, 0.13, 0.98), Ui.GOLD_DIM)
	p.position = Vector2(12, 10)
	root.add_child(p)
	title = Ui.title_label("PAUSA", 10, Ui.GOLD)
	title.position = Vector2(24, 16)
	root.add_child(title)
	body = RichTextLabel.new()
	body.bbcode_enabled = true
	body.scroll_active = false
	body.custom_minimum_size = Vector2(336, 146)
	body.position = Vector2(22, 34)
	body.add_theme_font_override("normal_font", Ui.font_main)
	body.add_theme_font_override("bold_font", Ui.font_bold)
	body.add_theme_font_size_override("normal_font_size", 8)
	body.add_theme_font_size_override("bold_font_size", 8)
	body.add_theme_color_override("default_color", Ui.PALE)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)
	footer = Ui.label("", 6, Ui.DIM)
	footer.position = Vector2(24, 190)
	root.add_child(footer)

var _opened_frame := -1

func show_menu(bench: bool) -> void:
	open = true
	_opened_frame = Engine.get_process_frames()  # la pulsacion que abrio el menu no debe cerrarlo
	bench_mode = bench
	visible = true
	tab = 0
	sel = 0
	scroll = 0
	msg = ""
	title.text = "FAROL" if bench else "PAUSA"
	_refresh()
	get_tree().paused = true

func close() -> void:
	open = false
	visible = false
	get_tree().paused = false
	closed.emit()

func _process(delta: float) -> void:
	if not open:
		return
	msg_t = maxf(0.0, msg_t - delta)
	if msg_t <= 0.0:
		msg = ""
	if Input.is_action_just_pressed("pause") and Engine.get_process_frames() != _opened_frame:
		if bench_mode:
			close()
		else:
			close()
		return
	if Input.is_action_just_pressed("move_left"):
		tab = (tab - 1 + TABS.size()) % TABS.size()
		sel = 0; scroll = 0
		Au.sfx("select", 1.0, -10.0)
		_refresh()
	elif Input.is_action_just_pressed("move_right"):
		tab = (tab + 1) % TABS.size()
		sel = 0; scroll = 0
		Au.sfx("select", 1.2, -10.0)
		_refresh()
	elif Input.is_action_just_pressed("move_down"):
		sel += 1
		Au.sfx("select", 1.0, -12.0)
		_refresh()
	elif Input.is_action_just_pressed("move_up"):
		sel = maxi(0, sel - 1)
		Au.sfx("select", 0.9, -12.0)
		_refresh()
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
		_activate()
	_refresh_selection()

func _activate() -> void:
	match TABS[tab]:
		"MEJORAS":
			if not bench_mode:
				_flash_msg("Solo puedes mejorar en un farol encendido.")
				return
			if sel >= UPGRADES.size():
				return
			var up: Dictionary = UPGRADES[sel]
			var lvl := int(GS.flags.get("up_" + str(up["id"]), 0))
			if lvl >= int(up["max"]):
				_flash_msg("Ya esta al maximo.")
				return
			var cost := int(up["cost"]) + lvl * 60
			if GS.motas < cost:
				_flash_msg("Te faltan %d motas." % (cost - GS.motas))
				Au.sfx("hurt", 1.6, -14.0)
				return
			GS.spend_motas(cost)
			GS.flags["up_" + str(up["id"])] = lvl + 1
			match str(up["id"]):
				"nail":
					GS.nail_damage += 1
				"mask":
					GS.max_masks += 1
					GS.set_masks(GS.max_masks)
				"soul":
					GS.soul_max += 20.0
			Au.sfx("heal")
			GS.save_game()
			_flash_msg("Mejorado. El farol te lo agradece.")
		"OPCIONES":
			match sel:
				0:
					GS.options["crt"] = not bool(GS.options.get("crt", true))
					GS.save_options()
				1:
					GS.options["shake"] = not bool(GS.options.get("shake", true))
					GS.save_options()
				2:
					var v: float = float(GS.options.get("music", 0.8))
					v = v - 0.2 if v > 0.25 else 1.0
					Au.set_music_volume(v)
				3:
					var s: float = float(GS.options.get("sfx", 0.9))
					s = s - 0.2 if s > 0.25 else 1.0
					Au.set_sfx_volume(s)
					Au.sfx("select")
				4:
					var nxt := {"auto": "on", "on": "off", "off": "auto"}
					GS.options["touch"] = nxt.get(str(GS.options.get("touch", "auto")), "auto")
					GS.save_options()
				5:
					_flash_msg("Volviendo al titulo...")
					Engine.time_scale = 1.0
					get_tree().paused = false
					open = false
					visible = false
					get_tree().change_scene_to_file("res://scenes/Main.tscn")
			Au.sfx("select", 1.3, -6.0)

func _touch_label() -> String:
	match str(GS.options.get("touch", "auto")):
		"on":
			return "SI"
		"off":
			return "NO"
	return "AUTO"

func _flash_msg(t: String) -> void:
	msg = t
	msg_t = 2.0

func _refresh() -> void:
	var lines: Array[String] = []
	match TABS[tab]:
		"DIARIO":
			lines.append("[color=#8892b8]Lo que aun no has cerrado.[/color]")
			lines.append("[b]ENCARGOS DE LA POLILLA[/b]")
			for q in Story.QUESTS:
				var st := GS.quest_state(str(q["id"]))
				if st == "done":
					lines.append("  [color=#ffd479]* %s  completado[/color]" % q["title"])
				elif st == "active":
					lines.append("  > %s   %d / %d" % [q["title"], GS.quest_progress(q), int(q["goal"])])
				else:
					lines.append("    ???  (se abre al terminar el anterior)")
			lines.append("")
			var row := ""
			for i in Story.MEMORY_COUNT:
				var mid := "m%02d" % (i + 1)
				row += "[color=#ffd479]#[/color]" if GS.memories.has(mid) else "[color=#4f5878].[/color]"
			lines.append("Recuerdos  %s  %d/%d" % [row, GS.memories.size(), Story.MEMORY_COUNT])
			var conocidos := 0
			for who in ["cenizo", "liria", "brasa", "polilla", "ferro", "hilo"]:
				if GS.flags.has("talked_" + who):
					conocidos += 1
			lines.append("Personajes conocidos  %d / 6" % conocidos)
			lines.append("La verdad del farol  %s" % ("descubierta" if GS.has_achievement("verdad") else "pendiente"))
		"ESTADO":
			var s: Dictionary = GS.ending_summary()
			lines.append("[b][color=#ffd479]LUA[/color][/b]  ·  Guardiana de la Ultima Chispa")
			lines.append("")
			lines.append("Mascaras      %d / %d" % [GS.masks, GS.max_masks])
			lines.append("Dano del farol %d" % GS.nail_damage)
			lines.append("Motas          %d" % GS.motas)
			lines.append("Recuerdos      %s" % s["recuerdos"])
			lines.append("Tablillas      %d / 8" % GS.tablets.size())
			lines.append("Alas           %s        Bruma  %s" % ["si" if GS.has_wings else "no", "si" if GS.has_dash else "no"])
			lines.append("")
			lines.append("Tiempo %s   Muertes %d   Criaturas %d" % [s["tiempo"], s["muertes"], int(GS.stats.get("kills", 0))])
			lines.append("Logros %s" % s["logros"])
		"MEJORAS":
			lines.append("[color=#8892b8]%s[/color]" % ("Deposita tus motas en la luz del farol." if bench_mode else "Solo puedes mejorar junto a un farol encendido."))
			lines.append("")
			for i in UPGRADES.size():
				var up: Dictionary = UPGRADES[i]
				var lvl := int(GS.flags.get("up_" + str(up["id"]), 0))
				var cost := int(up["cost"]) + lvl * 60
				var tag := "MAX" if lvl >= int(up["max"]) else "%d motas" % cost
				var mark := ">" if i == sel else " "
				lines.append("%s [b]%s[/b]  [color=#8892b8]%s[/color]" % [mark, up["name"], up["desc"]])
				lines.append("   nivel %d/%d   [color=#ffd479]%s[/color]" % [lvl, int(up["max"]), tag])
			lines.append("")
			lines.append("Tienes [color=#ffd479]%d[/color] motas." % GS.motas)
		"LOGROS":
			var ids := GS.ACHIEVEMENTS.keys()
			lines.append("[color=#8892b8]%d de %d desbloqueados[/color]" % [GS.unlocked_count(), ids.size()])
			lines.append("")
			var visible_rows := 8
			if sel < scroll:
				scroll = sel
			if sel > scroll + visible_rows - 1:
				scroll = sel - visible_rows + 1
			for i in range(scroll, mini(ids.size(), scroll + visible_rows)):
				var id: String = ids[i]
				var a: Dictionary = GS.ACHIEVEMENTS[id]
				var got := GS.has_achievement(id)
				var mark := ">" if i == sel else " "
				if got:
					lines.append("%s [color=#ffd479]* %s[/color]" % [mark, a["name"]])
				else:
					var nm: String = a["name"] if not bool(a["hidden"]) else "???"
					lines.append("%s [color=#4f5878]* %s[/color]" % [mark, nm])
			if sel < ids.size():
				var aid: String = ids[sel]
				var ad: Dictionary = GS.ACHIEVEMENTS[aid]
				lines.append("")
				lines.append("[color=#c8d2e8]%s[/color]" % (ad["desc"] if not bool(ad["hidden"]) or GS.has_achievement(aid) else "Logro oculto."))
		"OPCIONES":
			var opts := [
				"Scanlines CRT .......... %s" % ("SI" if bool(GS.options.get("crt", true)) else "NO"),
				"Vibracion de pantalla .. %s" % ("SI" if bool(GS.options.get("shake", true)) else "NO"),
				"Volumen musica ......... %d%%" % int(float(GS.options.get("music", 0.8)) * 100.0),
				"Volumen efectos ........ %d%%" % int(float(GS.options.get("sfx", 0.9)) * 100.0),
				"Controles tactiles ..... %s" % _touch_label(),
				"Volver al titulo ....... [color=#ff6b5e]>>[/color]",
			]
			lines.append("[color=#8892b8]Ajusta el mundo a tu gusto.[/color]")
			lines.append("")
			for i in opts.size():
				var pre := ">" if i == sel else " "
				lines.append("%s %s" % [pre, opts[i]])
	body.text = "\n".join(lines)
	if msg != "":
		footer.text = msg
		footer.add_theme_color_override("font_color", Ui.GOLD)
	else:
		footer.text = "[< >] pestana   [^ v] mover   [E] elegir   [ESC] cerrar"
		footer.add_theme_color_override("font_color", Ui.DIM)

func _refresh_selection() -> void:
	footer.text = msg if msg != "" else "   "
	if msg != "":
		footer.add_theme_color_override("font_color", Ui.GOLD)
