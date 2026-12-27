extends Node
## Estado global persistente: progreso, logros, estadisticas y guardado.

signal achievement_unlocked(id: String)
signal motas_changed(value: int)
signal masks_changed(value: int, maximum: int)
signal soul_changed(value: float, maximum: float)

const SAVE_PATH := "user://lua_save.json"
const SAVE_VERSION := 3

# --- logros ---------------------------------------------------------------
const ACHIEVEMENTS := {
	"primer_paso":  {"name": "Primer paso", "desc": "Da el primer paso en un mundo que se detuvo.", "hidden": false},
	"farolero":     {"name": "Farolero", "desc": "Enciende tu primer farol.", "hidden": false},
	"alas":         {"name": "Polvo en las alas", "desc": "Consigue las Alas de Polvo.", "hidden": false},
	"bruma":        {"name": "Paso de bruma", "desc": "Consigue el Paso de Bruma.", "hidden": false},
	"guardian":     {"name": "Piedra sobre piedra", "desc": "Derrota al Guardian del Patio.", "hidden": false},
	"corazon":      {"name": "Corazon de ceniza", "desc": "Llega hasta el final del camino.", "hidden": false},
	"sin_aranazos": {"name": "Intacta", "desc": "Derrota a un guardian sin recibir un solo golpe.", "hidden": false},
	"recuerdos":    {"name": "Coleccionista de recuerdos", "desc": "Encuentra los 16 recuerdos.", "hidden": false},
	"mensajera":    {"name": "Mensajera", "desc": "Completa los 3 encargos de la Polilla.", "hidden": false},
	"verdad":       {"name": "La verdad del farol", "desc": "Consigue el final verdadero: reúne todos los recuerdos.", "hidden": true},
	"motas":        {"name": "Bolsa llena de motas", "desc": "Reune 400 motas en total.", "hidden": false},
	"cazador":      {"name": "Cazadora de cascarones", "desc": "Derrota 40 criaturas.", "hidden": false},
	"rebote":       {"name": "Rebote", "desc": "Rebota 10 veces sobre un enemigo.", "hidden": false},
	"tablillas":    {"name": "Rata de biblioteca", "desc": "Lee las 8 tablillas del mundo.", "hidden": false},
	"muros":        {"name": "Paredes que susurran", "desc": "Encuentra los 2 muros falsos.", "hidden": false},
	"amiga":        {"name": "La que escucha", "desc": "Habla con todos los que aun recuerdan.", "hidden": false},
	"vasijas":      {"name": "Alfarera", "desc": "Rompe 25 vasijas. Alguien tenia que hacerlo.", "hidden": false},
	"fugaz":        {"name": "Amanecer fugaz", "desc": "Termina el juego en menos de 35 minutos.", "hidden": false},
	"intacta":      {"name": "Sin una sola grieta", "desc": "Termina el juego sin morir ni una vez.", "hidden": true},
	"se_apaga":     {"name": "La luz se apaga", "desc": "Muere por primera vez.", "hidden": true},
	"motera":       {"name": "Milagro pequeno", "desc": "Cura a Lua sin haber recibido dano nunca.", "hidden": true},
}

# --- estado ---------------------------------------------------------------
var max_masks: int = 5
var masks: int = 5
var soul: float = 0.0
var soul_max: float = 99.0
var motas: int = 0
var motas_total: int = 0
var memories: Array[String] = []
var tablets: Array[String] = []
var flags: Dictionary = {}
var achievements: Dictionary = {}
var nail_damage: int = 1
var has_wings: bool = false
var has_dash: bool = false
var stats: Dictionary = {"kills": 0, "deaths": 0, "pogos": 0, "vases": 0, "secrets": 0,
	"bench_uses": 0, "playtime": 0.0, "heal_without_damage": 0}
var current_room: String = "cuna_a"
var bench_room: String = "cuna_a"
var bench_pos: Vector2 = Vector2.ZERO
var playtime: float = 0.0
var run_started: bool = false
var damage_taken_this_run: bool = false

func _ready() -> void:
	_setup_input()
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if run_started and not get_tree().paused:
		playtime += delta
		stats["playtime"] = playtime

func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], [], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("move_up", [KEY_W, KEY_UP], [], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("move_down", [KEY_S, KEY_DOWN], [], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_action("jump", [KEY_SPACE, KEY_Z], [], [JOY_BUTTON_A], [])
	_add_action("attack", [KEY_X, KEY_J], [], [JOY_BUTTON_X], [])
	_add_action("dash", [KEY_C, KEY_K], [], [JOY_BUTTON_B], [])
	_add_action("cast", [KEY_V, KEY_L], [], [JOY_BUTTON_Y], [])
	_add_action("focus", [KEY_F, KEY_I], [], [JOY_BUTTON_LEFT_SHOULDER], [])
	_add_action("interact", [KEY_E, KEY_ENTER, KEY_UP], [], [JOY_BUTTON_A], [])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [], [JOY_BUTTON_START], [])
	_add_action("map", [KEY_M, KEY_TAB], [], [JOY_BUTTON_BACK], [])
	_add_action("map_zoom", [KEY_R], [], [JOY_BUTTON_RIGHT_SHOULDER], [])

func _add_action(name: String, keys: Array, _unused: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, 0.35)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(name, ev)
	for b in buttons:
		var ev2 := InputEventJoypadButton.new()
		ev2.button_index = b
		InputMap.action_add_event(name, ev2)
	for ax in axes:
		var ev3 := InputEventJoypadMotion.new()
		ev3.axis = ax[0]
		ev3.axis_value = ax[1]
		InputMap.action_add_event(name, ev3)

# --- partida --------------------------------------------------------------
func new_game() -> void:
	max_masks = 5
	masks = 5
	soul = 0.0
	soul_max = 40.0
	motas = 0
	motas_total = 0
	memories.clear()
	tablets.clear()
	flags.clear()
	achievements.clear()
	nail_damage = 1
	has_wings = false
	has_dash = false
	stats = {"kills": 0, "deaths": 1 - 1, "pogos": 0, "vases": 0, "secrets": 0,
		"bench_uses": 0, "playtime": 0.0, "heal_without_damage": 0}
	current_room = "cuna_a"
	bench_room = "cuna_a"
	bench_pos = Vector2(6 * 16, 9 * 16)
	playtime = 0.0
	run_started = true
	damage_taken_this_run = false
	emit_signal("masks_changed", masks, max_masks)
	emit_signal("motas_changed", motas)
	emit_signal("soul_changed", soul, soul_max)

# --- motas / alma / vida --------------------------------------------------
func add_motas(n: int) -> void:
	motas += n
	motas_total += n
	emit_signal("motas_changed", motas)
	if motas_total >= 400:
		unlock("motas")

func spend_motas(n: int) -> bool:
	if motas < n:
		return false
	motas -= n
	emit_signal("motas_changed", motas)
	return true

func add_soul(n: float) -> void:
	soul = clampf(soul + n, 0.0, soul_max)
	emit_signal("soul_changed", soul, soul_max)

func set_masks(v: int) -> void:
	masks = clampi(v, 0, max_masks)
	emit_signal("masks_changed", masks, max_masks)

func heal_full() -> void:
	set_masks(max_masks)
	soul = 0.0
	emit_signal("soul_changed", soul, soul_max)

func count_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount
	match key:
		"kills":
			if int(stats["kills"]) >= 40:
				unlock("cazador")
		"pogos":
			if int(stats["pogos"]) >= 10:
				unlock("rebote")
		"vases":
			if int(stats["vases"]) >= 25:
				unlock("vasijas")
		"secrets":
			if int(stats["secrets"]) >= 2:
				unlock("muros")

# --- logros ---------------------------------------------------------------
func unlock(id: String) -> void:
	if achievements.has(id):
		return
	if not ACHIEVEMENTS.has(id):
		push_warning("Logro desconocido: " + id)
		return
	achievements[id] = true
	emit_signal("achievement_unlocked", id)
	if Au:
		Au.sfx("achievement", 1.0, -4.0)

## Anade un recuerdo una sola vez y desbloquea el logro al completar la coleccion.
func add_memory(id: String) -> bool:
	if memories.has(id):
		return false
	memories.append(id)
	if memories.size() >= Story.MEMORY_COUNT:
		unlock("recuerdos")
	return true

## Progreso de un encargo (0..goal). Los contadores se miden desde que se aceptó.
func quest_progress(q: Dictionary) -> int:
	var qid := str(q["id"])
	if str(q["stat"]) == "faroles":
		var n := 0
		for k in flags.keys():
			if str(k).begins_with("bench_"):
				n += 1
		return mini(n, int(q["goal"]))
	var base := int(flags.get("qstart_" + qid, 0))
	return clampi(int(stats.get(str(q["stat"]), 0)) - base, 0, int(q["goal"]))

## "locked" (aun no toca), "active" (en curso) o "done".
func quest_state(qid: String) -> String:
	if flags.has("qdone_" + qid):
		return "done"
	if flags.has("qon_" + qid):
		return "active"
	return "locked"

func unlocked_count() -> int:
	return achievements.size()

func has_achievement(id: String) -> bool:
	return achievements.has(id)

# --- guardado -------------------------------------------------------------
func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"max_masks": max_masks, "masks": masks, "soul": soul, "soul_max": soul_max,
		"motas": motas, "motas_total": motas_total,
		"memories": memories, "tablets": tablets, "flags": flags,
		"achievements": achievements, "nail_damage": nail_damage,
		"has_wings": has_wings, "has_dash": has_dash,
		"stats": stats, "current_room": current_room,
		"bench_room": bench_room, "bench_pos": [bench_pos.x, bench_pos.y],
		"playtime": playtime,
	}

func from_dict(d: Dictionary) -> void:
	max_masks = int(d.get("max_masks", 5))
	masks = int(d.get("masks", 5))
	soul = float(d.get("soul", 0.0))
	soul_max = float(d.get("soul_max", 40.0))
	motas = int(d.get("motas", 0))
	motas_total = int(d.get("motas_total", 0))
	memories.clear()
	for m in d.get("memories", []):
		memories.append(str(m))
	tablets.clear()
	for t in d.get("tablets", []):
		tablets.append(str(t))
	flags = d.get("flags", {})
	achievements = d.get("achievements", {})
	nail_damage = int(d.get("nail_damage", 1))
	has_wings = bool(d.get("has_wings", false))
	has_dash = bool(d.get("has_dash", false))
	stats = d.get("stats", stats)
	current_room = str(d.get("current_room", "cuna_a"))
	bench_room = str(d.get("bench_room", "cuna_a"))
	var bp = d.get("bench_pos", [96, 144])
	bench_pos = Vector2(float(bp[0]), float(bp[1]))
	playtime = float(d.get("playtime", 0.0))
	run_started = true
	emit_signal("masks_changed", masks, max_masks)
	emit_signal("motas_changed", motas)
	emit_signal("soul_changed", soul, soul_max)

func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed)
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_clear_user_cfg()

func _clear_user_cfg() -> void:
	# reinicia tambien la configuracion de opciones
	if FileAccess.file_exists("user://options.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://options.json"))

# --- opciones -------------------------------------------------------------
## Metodo de entrada detectado: "keyboard" (hay teclado) o "touch" (solo pantalla tactil).
var input_mode := "keyboard"
## Golpes recibidos por origen (depuracion y pruebas del bot)
var hurt_log := {}
var hit_log := {}   # golpes conectados por tipo de enemigo (solo medicion del bot)

var options := {"crt": true, "shake": true, "music": 0.8, "sfx": 0.9, "damage_flash": true, "touch": "auto", "calidad": "auto", "fps": "auto"}

func load_options() -> void:
	if FileAccess.file_exists("user://options.json"):
		var f := FileAccess.open("user://options.json", FileAccess.READ)
		var p = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(p) == TYPE_DICTIONARY:
			for k in p.keys():
				options[k] = p[k]

func save_options() -> void:
	var f := FileAccess.open("user://options.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(options))
	f.close()

# --- texto de epilogo -----------------------------------------------------
func ending_summary() -> Dictionary:
	var mins := int(playtime / 60.0)
	return {
		"tiempo": "%d:%02d" % [mins, int(playtime) % 60],
		"recuerdos": "%d/%d" % [memories.size(), Story.MEMORY_COUNT],
		"logros": "%d/%d" % [unlocked_count(), ACHIEVEMENTS.size()],
		"muertes": int(stats.get("deaths", 0)),
		"motas": motas_total,
	}
