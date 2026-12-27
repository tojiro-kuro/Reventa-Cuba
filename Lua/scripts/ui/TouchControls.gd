extends CanvasLayer
## Controles tactiles (autoload "Touch").
##
## - Joystick FLOTANTE en la mitad izquierda: la base aparece donde cae el pulgar. Si el
##   dedo sale del radio, la base lo sigue (como un d-pad arrastrable). Movimiento analogico:
##   la fuerza del stick llega a Input.get_axis, asi que caminar suave es caminar lento.
## - Botones a la derecha, con separacion >= 8 px entre areas de toque, areas de toque mayores
##   que el dibujo y respuesta al pulsar (anillo que se expande y, si el movil lo permite, una
##   vibracion corta).
## - Cada dedo reclama un solo control al empezar: el que empezo en el stick no se convierte
##   nunca en un boton, y un boton no roba el stick.
## - Arriba/abajo del stick son digitales (no son analogicos en el juego).
## Modo en GS.options["touch"]: "auto" (solo si la pantalla es tactil), "on" o "off".
## Vibracion en GS.options["haptics"] (por defecto activa; no hace nada en escritorio).

const SHOW_ALPHA := 0.38         # opacidad de los botones en reposo
const HOLD_ALPHA := 0.95
const MIN_HOLD := 0.07           # segundos minimos de pulsacion de un boton (un toque corto no se pierde)
const MIN_HIT := 18.0            # radio minimo de toque para los botones redondos
const TOUCH_PAD := 6.0           # margen de toque alrededor de los botones cuadrados

# Joystick flotante (coordenadas del viewport 384x216)
const STICK_RADIUS := 22.0       # recorrido maximo de la base-knob
const STICK_DEAD_IN := 0.11      # entra en juego al 14 % del radio
const STICK_DEAD_OUT := 0.08     # sale al 10 % (histeresis: no tiembla en el borde)
const STICK_CURVE := 1.5         # curva de respuesta: finura cerca del centro, maximo al final
const STICK_ZONE := Rect2(0, 92, 170, 124)   # donde puede nacer el stick
const STICK_HINT := Vector2(34, 194)         # pista discreta en la esquina, lejos del personaje
const UD_THRESHOLD := 0.55       # arriba/abajo se activan a partir de esta fraccion

# Botones: centro, radio visible y acción. Separación mínima entre áreas de toque: 8 px.
const BUTTONS := [
	{"id": "jump", "kind": "ci", "c": Vector2(344, 170), "r": 22, "action": "jump", "icon": "jump"},
	{"id": "attack", "kind": "ci", "c": Vector2(298, 196), "r": 16, "action": "attack", "icon": "slash"},
	{"id": "dash", "kind": "ci", "c": Vector2(294, 140), "r": 13, "action": "dash", "icon": "chevron", "gate": "dash"},
	{"id": "cast", "kind": "ci", "c": Vector2(252, 166), "r": 13, "action": "cast", "icon": "orb"},
	{"id": "focus", "kind": "ci", "c": Vector2(246, 202), "r": 12, "action": "focus", "icon": "ring"},
	{"id": "interact", "kind": "ci", "c": Vector2(340, 108), "r": 15, "action": "interact", "icon": "talk"},
	{"id": "map", "kind": "sq", "c": Vector2(316, 16), "r": 11, "action": "map", "icon": "map"},
	{"id": "zoom", "kind": "sq", "c": Vector2(316, 60), "r": 11, "action": "map_zoom", "icon": "zoom", "gate": "map"},
	{"id": "pause", "kind": "sq", "c": Vector2(360, 16), "r": 11, "action": "pause", "icon": "bars"},
]

## Lo pone MapScreen: el boton de zoom solo aparece con el mapa abierto (como la tecla R).
var map_open := false

## Un toque corto (sin arrastrar, fuera de los botones) se avisa a los menus: asi se
## puede elegir una opcion tocandola. Los menus lo escuchan; en el juego no hace nada.
signal menu_tap(pos: Vector2)

## Los menus activan esto mientras estan abiertos: el stick navega con un empuje mas suave.
var menu_mode := false

var pad: Control
var _enabled := false
var _touch := {}      # indice de dedo -> {start, t0, moved, btn}
var _held := {}      # indice de toque -> id de boton
var _count := {}     # id de boton -> dedos encima
var _hover := {}     # id -> true mientras algun dedo lo mantiene
var _pulse := {}     # id -> instante (ms) de la ultima pulsacion, para el anillo

# estado del stick
var _stick_index := -1          # dedo que lo controla (-1 = ninguno)
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO  # posicion actual del dedo (para dibujar el knob)
var _stick_active := false      # histeresis: esta fuera de la zona muerta
var _stick_vec := Vector2.ZERO  # salida: x,y en -1..1 tras curva
var _applied := {}              # acciones de movimiento ya aplicadas (evita llamadas repetidas)

func _ready() -> void:
	layer = 20
	GS.input_mode = "touch" if DisplayServer.is_touchscreen_available() else "keyboard"
	process_mode = Node.PROCESS_MODE_ALWAYS
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)

## El modo "auto" depende de que la pantalla sea tactil; "on"/"off" lo fuerzan.
func is_on() -> bool:
	var mode := str(GS.options.get("touch", "auto"))
	if mode == "on":
		return true
	if mode == "off":
		return false
	# auto: solo en pantallas tactiles y mientras no haya teclado en uso
	return DisplayServer.is_touchscreen_available() and str(GS.input_mode) == "touch"

## Cambia el metodo de entrada: una tecla fisica pasa a "keyboard"; un toque, a "touch".
func _set_input_mode(m: String) -> void:
	if str(GS.input_mode) != m:
		GS.input_mode = m

func _process(_delta: float) -> void:
	# Con un menu o el mapa abiertos, el HUD se dibuja por encima (si no, queda tapado).
	var top := 61 if (menu_mode or map_open) else 20
	if layer != top:
		layer = top
	var on := is_on()
	if on != _enabled:
		_enabled = on
		if not on:
			_release_all()
	visible = on
	if on:
		pad.queue_redraw()

func _input(ev: InputEvent) -> void:
	# deteccion de teclado externo (funciona aunque el HUD este oculto)
	if ev is InputEventKey and ev.pressed and not ev.echo:
		_set_input_mode("keyboard")
	elif ev is InputEventScreenTouch and ev.pressed:
		_set_input_mode("touch")
	if not _enabled:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touch[ev.index] = {"start": ev.position, "t0": Time.get_ticks_msec(),
					"moved": 0.0, "btn": _hit(ev.position) != ""}
			# un dedo reclama un solo control: el stick si nace en su zona, si no un boton
			if _stick_index == -1 and STICK_ZONE.has_point(ev.position) and _hit(ev.position) == "":
				_stick_claim(ev.index, ev.position)
			else:
				_set_held(ev.index, _hit(ev.position))
		else:
			_finish_tap(ev.index, ev.position)
			if ev.index == _stick_index:
				_stick_release()
			else:
				_set_held(ev.index, "")
	elif ev is InputEventScreenDrag:
		if _touch.has(ev.index):
			var info: Dictionary = _touch[ev.index]
			info["moved"] = maxf(float(info["moved"]), (ev.position - info["start"]).length())
		if ev.index == _stick_index:
			_stick_move(ev.position)
		else:
			# deslizar entre botones: se suelta el anterior y se pulsa el nuevo
			_set_held(ev.index, _hit(ev.position))

# --- joystick flotante ----------------------------------------------------

func _finish_tap(index: int, p: Vector2) -> void:
	if not _touch.has(index):
		return
	var info: Dictionary = _touch[index]
	_touch.erase(index)
	var moved := maxf(float(info["moved"]), (p - info["start"]).length())
	var quick := Time.get_ticks_msec() - int(info["t0"]) < 500
	if quick and moved < 18.0 and not bool(info["btn"]):
		menu_tap.emit(p)

func _stick_claim(index: int, p: Vector2) -> void:
	_stick_index = index
	_stick_origin = p
	_stick_pos = p
	_stick_active = false
	_stick_vec = Vector2.ZERO
	pad.queue_redraw()

func _stick_move(p: Vector2) -> void:
	_stick_pos = p
	var d := p - _stick_origin
	# la base sigue al dedo al llegar al borde (d-pad arrastrable)
	if d.length() > STICK_RADIUS:
		_stick_origin = p - d.normalized() * STICK_RADIUS
		d = p - _stick_origin
	var n := d / STICK_RADIUS           # |n| <= 1
	var m := n.length()
	if _stick_active:
		if m < STICK_DEAD_OUT:
			_stick_active = false
	elif m > STICK_DEAD_IN:
		_stick_active = true
	if _stick_active and m > 0.0:
		var s := clampf((m - STICK_DEAD_IN) / (1.0 - STICK_DEAD_IN), 0.0, 1.0)
		_stick_vec = n.normalized() * pow(s, STICK_CURVE)
	else:
		_stick_vec = Vector2.ZERO
	_apply_stick()
	pad.queue_redraw()

func _stick_release() -> void:
	_stick_index = -1
	_stick_active = false
	_stick_vec = Vector2.ZERO
	_apply_stick()
	pad.queue_redraw()

## Traduce el vector del stick a las acciones de movimiento del juego.
func _apply_stick() -> void:
	var v := _stick_vec
	_set_axis_action("move_left", maxf(0.0, -v.x))
	_set_axis_action("move_right", maxf(0.0, v.x))
	var ud := 0.36 if menu_mode else UD_THRESHOLD
	_set_axis_action("move_up", 1.0 if v.y < -ud else 0.0)
	_set_axis_action("move_down", 1.0 if v.y > ud else 0.0)

func _set_axis_action(action: String, strength: float) -> void:
	var prev: float = float(_applied.get(action, 0.0))
	if is_equal_approx(prev, strength):
		return
	_applied[action] = strength
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)

# --- botones ----------------------------------------------------------------

func _hit(p: Vector2) -> String:
	for b in BUTTONS:
		if b.has("gate") and not _gate_open(str(b["gate"])):
			continue
		var c: Vector2 = b["c"]
		var r: float = float(b["r"])
		if b["kind"] == "sq":
			if absf(p.x - c.x) <= r + TOUCH_PAD and absf(p.y - c.y) <= r + TOUCH_PAD:
				return str(b["id"])
		elif p.distance_to(c) <= maxf(r * 1.1 + 2.0, MIN_HIT):
			return str(b["id"])
	return ""

func _gate_open(g: String) -> bool:
	if g == "dash":
		return GS.has_dash
	if g == "map":
		return map_open
	return true

func _action_of(id: String) -> String:
	for b in BUTTONS:
		if str(b["id"]) == id:
			return str(b["action"])
	return ""

func _set_held(index: int, id: String) -> void:
	var old: String = _held.get(index, "")
	if old == id:
		return
	if old != "":
		_release_id(old)
		_held.erase(index)
	if id != "":
		_held[index] = id
		_press_id(id)
	pad.queue_redraw()

func _press_id(id: String) -> void:
	_count[id] = int(_count.get(id, 0)) + 1
	if _count[id] == 1:
		Input.action_press(_action_of(id), 1.0)
		_hover[id] = true
		_pulse[id] = Time.get_ticks_msec()
		if bool(GS.options.get("haptics", true)):
			Input.vibrate_handheld(12)   # solo tiene efecto en moviles

func _release_id(id: String) -> void:
	_count[id] = maxi(0, int(_count.get(id, 0)) - 1)
	if _count[id] == 0:
		_hover.erase(id)
		# Mantener la accion unos instantes: un toque mas corto que un fotograma se perderia.
		var action := _action_of(id)
		get_tree().create_timer(MIN_HOLD, true, false, true).timeout.connect(
			func() -> void:
				if int(_count.get(id, 0)) == 0:
					Input.action_release(action))

func _release_all() -> void:
	for id in _count.keys():
		if int(_count[id]) > 0:
			Input.action_release(_action_of(str(id)))
	_count.clear()
	_held.clear()
	_hover.clear()
	_pulse.clear()
	_stick_release()

# --- dibujo ----------------------------------------------------------------

func _draw_pad() -> void:
	_draw_stick()
	var now := Time.get_ticks_msec()
	for b in BUTTONS:
		if b.has("gate") and not _gate_open(str(b["gate"])):
			continue
		var id := str(b["id"])
		var held := bool(_hover.get(id, false))
		var a := HOLD_ALPHA if held else SHOW_ALPHA
		var fill: Color = Ui.PANEL2 if held else Ui.PANEL
		fill.a = 0.42 * a
		var border: Color = Ui.GOLD if held else Ui.GOLD_DIM
		border.a = 0.9 * a
		var ink: Color = Ui.WHITE if held else Ui.PALE
		ink.a = 0.9 * a
		var c: Vector2 = b["c"]
		var r: float = float(b["r"])
		if held:
			c += Vector2(0, 1)          # pulsado: se hunde 1 px, como una tecla fisica
			r -= 0.5
		if b["kind"] == "sq":
			var rect := Rect2(c - Vector2(r, r), Vector2(r * 2, r * 2))
			pad.draw_rect(rect, fill, true)
			pad.draw_rect(rect, border, false, 1.0)
			pad.draw_line(rect.position + Vector2(1, 1), rect.position + Vector2(rect.size.x - 1, 1),
					Color(1, 1, 1, 0.08 * a))
		else:
			pad.draw_circle(c, r, fill)
			pad.draw_arc(c, r, 0.0, TAU, 28, border, 1.0, true)
		# anillo que se expande al pulsar: confirma el toque sin ocupar espacio
		if _pulse.has(id):
			var age := float(now - int(_pulse[id])) / 1000.0
			if age < 0.28:
				var k := age / 0.28
				pad.draw_arc(c, r + 2.0 + 7.0 * k, 0.0, TAU, 24,
						Color(Ui.GOLD.r, Ui.GOLD.g, Ui.GOLD.b, 0.55 * (1.0 - k)), 1.0, true)
		_draw_icon(str(b["icon"]), c, ink)

func _draw_stick() -> void:
	if _stick_index == -1:
		# pista discreta: dice donde esta el stick aunque no haya dedo
		pad.draw_arc(STICK_HINT, STICK_RADIUS, 0.0, TAU, 32, Color(Ui.GOLD_DIM.r, Ui.GOLD_DIM.g, Ui.GOLD_DIM.b, 0.22), 1.0, true)
		pad.draw_circle(STICK_HINT, 2.0, Color(Ui.PALE.r, Ui.PALE.g, Ui.PALE.b, 0.22))
		return
	var o := _stick_origin
	# base: zona muerta y radio
	pad.draw_circle(o, STICK_RADIUS, Color(Ui.PANEL.r, Ui.PANEL.g, Ui.PANEL.b, 0.22))
	pad.draw_arc(o, STICK_RADIUS, 0.0, TAU, 40, Color(Ui.GOLD.r, Ui.GOLD.g, Ui.GOLD.b, 0.55), 1.0, true)
	pad.draw_arc(o, STICK_RADIUS * STICK_DEAD_IN, 0.0, TAU, 24, Color(Ui.PALE.r, Ui.PALE.g, Ui.PALE.b, 0.18), 1.0, true)
	# knob: en la posicion del dedo, limitada al radio
	var d := _stick_pos - o
	if d.length() > STICK_RADIUS:
		d = d.normalized() * STICK_RADIUS
	var k := o + d
	pad.draw_circle(k, 8.0, Color(Ui.PANEL2.r, Ui.PANEL2.g, Ui.PANEL2.b, 0.7))
	pad.draw_arc(k, 8.0, 0.0, TAU, 24, Color(Ui.GOLD.r, Ui.GOLD.g, Ui.GOLD.b, 0.95), 1.0, true)
	if _stick_active:
		pad.draw_circle(k, 2.0, Color(Ui.WHITE.r, Ui.WHITE.g, Ui.WHITE.b, 0.9))

func _draw_icon(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"talk":
			# burbuja de dialogo con cola
			pad.draw_rect(Rect2(c + Vector2(-6, -5), Vector2(12, 8)), col, false, 1.0)
			pad.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 3), c + Vector2(-1, 3), c + Vector2(-4, 6)]), col)
			pad.draw_rect(Rect2(c + Vector2(-3, -2), Vector2(2, 2)), col, true)
			pad.draw_rect(Rect2(c + Vector2(1, -2), Vector2(2, 2)), col, true)
		"map":
			# rejilla 2x2 del mapa
			pad.draw_rect(Rect2(c + Vector2(-6, -6), Vector2(12, 12)), col, false, 1.0)
			pad.draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), col, 1.0)
			pad.draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 1.0)
		"zoom":
			# lupa
			pad.draw_arc(c + Vector2(-1, -1), 4.5, 0.0, TAU, 16, col, 1.5, true)
			pad.draw_line(c + Vector2(2, 2), c + Vector2(6, 6), col, 2.0)
		"jump":
			# flecha pixelada hacia arriba
			var pts := [Vector2(0, -7), Vector2(6, 1), Vector2(2, 1), Vector2(2, 6), Vector2(-2, 6), Vector2(-2, 1), Vector2(-6, 1)]
			var poly := PackedVector2Array()
			for p in pts:
				poly.append(c + p)
			pad.draw_colored_polygon(poly, col)
		"slash":
			pad.draw_line(c + Vector2(-7, 6), c + Vector2(7, -6), col, 2.0)
			pad.draw_line(c + Vector2(-3, 7), c + Vector2(7, -1), col, 1.0)
		"chevron":
			pad.draw_polyline(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(-1, 0), c + Vector2(-6, 5)]), col, 1.5)
			pad.draw_polyline(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5)]), col, 1.5)
		"orb":
			pad.draw_arc(c, 5.0, 0.0, TAU, 16, col, 1.5, true)
			pad.draw_circle(c, 1.5, col)
		"ring":
			pad.draw_arc(c, 6.0, 0.0, TAU, 20, col, 1.2, true)
			pad.draw_circle(c, 1.8, col)
		"bars":
			pad.draw_rect(Rect2(c + Vector2(-4, -4), Vector2(2, 8)), col, true)
			pad.draw_rect(Rect2(c + Vector2(2, -4), Vector2(2, 8)), col, true)
