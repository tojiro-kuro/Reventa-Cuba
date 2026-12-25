class_name DialogueBox
extends CanvasLayer
## Caja de dialogo con efecto de maquina de escribir y retratos.

signal finished

var panel: PanelContainer
var portrait: TextureRect
var name_label: Label
var text_label: Label
var more: Label
var active := false
var pages: Array = []
var page := 0
var char_t := 0.0
var shown := 0.0
var waiting := false
var on_done: Callable = Callable()
var style := "normal"

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = Ui.panel(Vector2(368, 62), Color(0.05, 0.06, 0.12, 0.94), Ui.GOLD_DIM)
	panel.position = Vector2(8, 146)
	panel.modulate.a = 0.0
	add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	panel.add_child(h)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(40, 40)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.add_child(portrait)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	name_label = Ui.label("", 8, Ui.GOLD, true)
	v.add_child(name_label)
	text_label = Ui.label("", 8, Ui.PALE)
	text_label.custom_minimum_size = Vector2(300, 44)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	v.add_child(text_label)
	more = Ui.label("▼", 8, Ui.GOLD)
	more.position = Vector2(344, 44)
	more.modulate.a = 0.0
	panel.add_child(more)

func open(pages_in: Array, done: Callable = Callable()) -> void:
	pages = pages_in
	page = 0
	on_done = done
	active = true
	visible = true
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	_show_page()

func _show_page() -> void:
	if page >= pages.size():
		_close()
		return
	var p: Dictionary = pages[page]
	var who := str(p.get("who", ""))
	var pname := str(p.get("name", ""))
	var portrait_name := str(p.get("portrait", ""))
	if who != "":
		if Story.NPCS.has(who):
			var n: Dictionary = Story.NPCS[who]
			pname = str(n["name"])
			if portrait_name == "":
				portrait_name = str(n["portrait"])
		elif who == "lua":
			pname = "LÚA"
			portrait_name = "portrait_lua"
	name_label.text = pname
	text_label.text = str(p.get("text", ""))
	portrait.visible = portrait_name != ""
	if portrait_name != "":
		portrait.texture = Art.proto(portrait_name + ".png")
	shown = 0.0
	char_t = 0.0
	waiting = false
	_voice = _voice_id(who)
	_blips = 0
	text_label.visible_characters = 0
	more.modulate.a = 0.0

## Voz: un blip cada dos letras visibles, con el timbre del personaje que habla.
var _voice := "narr"
var _blips := 0

func _voice_id(who: String) -> String:
	if who == "":
		return "narr"
	if who == "lua":
		return "lua"
	if Story.NPCS.has(who):
		return who
	return "narr"

func _tick_voice(n: int) -> void:
	# cuenta solo letras reales: los espacios y saltos no suenan
	var txt := text_label.text
	var letters := 0
	for i in mini(n, txt.length()):
		var ch := txt[i]
		if ch != " " and ch != "\n":
			letters += 1
	if letters / 2 > _blips:
		_blips = letters / 2
		Au.sfx("voice_" + _voice, randf_range(0.97, 1.04), -20.0, true)

func _process(delta: float) -> void:
	if not active:
		return
	if not waiting:
		char_t += delta
		var total := float(text_label.text.length())
		shown = minf(total, char_t * 42.0)
		text_label.visible_characters = int(shown)
		_tick_voice(int(shown))
		if shown >= total:
			waiting = true
			more.modulate.a = 0.8 + 0.2 * sin(Time.get_ticks_msec() / 160.0)
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack"):
		if not waiting:
			waiting = true
			text_label.visible_characters = -1
			more.modulate.a = 0.8
		else:
			page += 1
			Au.sfx("select", 1.1, -8.0)
			if page < pages.size():
				_show_page()
			else:
				_close()

func _close() -> void:
	active = false
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func():
		visible = false
		finished.emit()
		if on_done.is_valid():
			on_done.call())
