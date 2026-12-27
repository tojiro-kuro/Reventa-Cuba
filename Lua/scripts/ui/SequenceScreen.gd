class_name SequenceScreen
extends CanvasLayer
## Secuencia de texto (intro / epilogo) con fundidos y maquina de escribir.

signal finished

var pages: Array = []
var index := 0
var label: Label
var hint: Label
var t := 0.0
var typing := 0.0
var waiting := false
var can_skip := false
var extra_lines: Array = []
var bg_dim := 0.92

func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.05, 0)
	add_child(bg)
	var tw := create_tween()
	tw.tween_property(bg, "color:a", bg_dim, 1.0)
	label = Ui.label("", 8, Ui.PALE)
	label.position = Vector2(30, 70)
	label.size = Vector2(324, 100)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.0
	add_child(label)
	hint = Ui.label(Hint.key("interact") + " continuar", 6, Ui.DIM)
	hint.position = Vector2(0, 196)
	hint.size = Vector2(384, 10)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate.a = 0.0
	add_child(hint)

func start(pages_in: Array) -> void:
	pages = pages_in
	index = 0
	_show()

func _show() -> void:
	if index >= pages.size():
		_finish()
		return
	var p: Dictionary = pages[index]
	label.text = str(p.get("text", ""))
	var style := str(p.get("style", "center"))
	label.label_settings = Ui.settings(8 if style != "center_big" else 14,
		Ui.GOLD if style == "center_big" else Ui.PALE,
		Ui.font_title if style == "center_big" else Ui.font_main)
	label.visible_characters = 0
	typing = 0.0
	waiting = false
	hint.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 1.0, 0.5)

func _process(delta: float) -> void:
	t += delta
	if not waiting:
		typing += delta * 34.0
		label.visible_characters = int(typing)
		if typing >= label.text.length():
			waiting = true
			hint.modulate.a = 0.7 + 0.3 * sin(t * 3.0)
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack"):
		if not waiting:
			waiting = true
			label.visible_characters = -1
			typing = 9999.0
		else:
			index += 1
			Au.sfx("select", 1.0, -8.0)
			var tw2 := create_tween()
			tw2.tween_property(label, "modulate:a", 0.0, 0.18)
			await tw2.finished
			_show()

func _finish() -> void:
	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 0.0, 0.2)
	tw.tween_interval(0.25)
	tw.tween_callback(func():
		finished.emit()
		queue_free())
