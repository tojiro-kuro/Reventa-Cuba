class_name HUD
extends CanvasLayer
## Interfaz de juego: mascaras, orbe de alma, motas, avisos, barra del jefe y fundidos.

var masks_box: Control
var soul: Control
var motas_label: Label
var zone_title: Label
var zone_sub: Label
var toast_title: Label
var toast_sub: Label
var toast_box: Control
var boss_box: Control
var boss_fill: ColorRect
var boss_name: Label
var fade: ColorRect
var flash_rect: ColorRect
var hint: Label
var _max_masks := 5
var _masks := 5
var _soul := 0.0
var _soul_max := 99.0
var toast_t := 0.0

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	masks_box = Control.new()
	masks_box.position = Vector2(8, 8)
	masks_box.size = Vector2(140, 14)
	masks_box.draw.connect(_draw_masks)
	root.add_child(masks_box)

	soul = Control.new()
	soul.position = Vector2(8, 24)
	soul.size = Vector2(22, 22)
	soul.draw.connect(_draw_soul)
	root.add_child(soul)

	motas_label = Ui.label("0", 8, Ui.GOLD)
	motas_label.position = Vector2(34, 28)
	root.add_child(motas_label)

	boss_box = Control.new()
	boss_box.position = Vector2(96, 199)
	boss_box.size = Vector2(192, 12)
	boss_box.visible = false
	boss_box.draw.connect(_draw_boss)
	root.add_child(boss_box)
	boss_name = Ui.label("EL CORAZÓN DE CENIZA", 6, Ui.RED)
	boss_name.position = Vector2(96, 188)
	boss_name.size = Vector2(192, 8)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.visible = false
	root.add_child(boss_name)

	zone_title = Ui.title_label("", 10, Ui.GOLD)
	zone_title.position = Vector2(0, 74)
	zone_title.size = Vector2(384, 16)
	zone_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_title.modulate.a = 0.0
	root.add_child(zone_title)
	zone_sub = Ui.label("", 8, Ui.PALE)
	zone_sub.position = Vector2(0, 92)
	zone_sub.size = Vector2(384, 12)
	zone_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_sub.modulate.a = 0.0
	root.add_child(zone_sub)

	var tbox := Ui.panel(Vector2(200, 30), Ui.PANEL, Ui.GOLD_DIM)
	tbox.position = Vector2(92, 30)
	tbox.modulate.a = 0.0
	toast_box = tbox
	root.add_child(tbox)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tbox.add_child(tv)
	toast_title = Ui.label("", 8, Ui.GOLD, true)
	toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(toast_title)
	toast_sub = Ui.label("", 6, Ui.PALE)
	toast_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(toast_sub)

	hint = Ui.label("", 6, Ui.PALE)
	hint.position = Vector2(120, 160)
	hint.size = Vector2(240, 10)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate.a = 0.0
	root.add_child(hint)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.02, 0.02, 0.05, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	GS.masks_changed.connect(_on_masks)
	GS.soul_changed.connect(_on_soul)
	GS.motas_changed.connect(_on_motas)
	_on_masks(GS.masks, GS.max_masks)
	_on_soul(GS.soul, GS.soul_max)
	_on_motas(GS.motas)

func _process(delta: float) -> void:
	masks_box.queue_redraw()
	soul.queue_redraw()
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			var tw := create_tween()
			tw.tween_property(toast_box, "modulate:a", 0.0, 0.4)
	if boss_box.visible:
		boss_box.queue_redraw()
	# parpadeo del indicador de interaccion
	if hint.modulate.a > 0.01:
		hint.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)

func _on_masks(v: int, mx: int) -> void:
	_masks = v
	_max_masks = mx
	masks_box.queue_redraw()

func _on_soul(v: float, mx: float) -> void:
	_soul = v
	_soul_max = mx
	soul.queue_redraw()

func _on_motas(v: int) -> void:
	motas_label.text = str(v)

func _draw_masks() -> void:
	var tex := Art.proto("mask.png")
	for i in _max_masks:
		var filled := i < _masks
		var src := Rect2(0 if filled else 12, 0, 12, 12)
		masks_box.draw_texture_rect_region(tex, Rect2(i * 14, 0, 12, 12), src)
	if _masks <= 1:
		var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 140.0)
		masks_box.draw_rect(Rect2(0, 13, _max_masks * 14, 1), Color(1, 0.3, 0.3, a * 0.8))

func _draw_soul() -> void:
	var tex := Art.proto("soul_orb.png")
	soul.draw_texture_rect(tex, Rect2(0, 0, 20, 20), false)
	var frac: float = clampf(_soul / maxf(_soul_max, 1.0), 0.0, 1.0)
	var h := 16.0 * frac
	if h > 0.5:
		soul.draw_rect(Rect2(2, 18 - h, 16, h), Color(0.75, 0.9, 1.0, 0.85))
		soul.draw_rect(Rect2(2, 18 - h, 16, 1), Color(1, 1, 1, 0.95))

func _draw_boss() -> void:
	boss_box.draw_rect(Rect2(0, 0, 192, 10), Color(0.06, 0.05, 0.09, 0.85))
	boss_box.draw_rect(Rect2(0, 0, 192, 10), Color(0.55, 0.4, 0.4, 0.8), false, 1.0)
	var frac: float = clampf(boss_fill_ratio, 0.0, 1.0)
	boss_box.draw_rect(Rect2(1, 1, 190 * frac, 8), Color(0.85, 0.3, 0.28, 1.0))
	boss_box.draw_rect(Rect2(1, 1, 190 * frac, 2), Color(1.0, 0.6, 0.5, 0.9))

var boss_fill_ratio := 1.0

func set_boss_visible(v: bool) -> void:
	boss_box.visible = v
	boss_name.visible = v

func show_zone(title: String, sub: String) -> void:
	zone_title.text = title
	zone_sub.text = sub
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(zone_title, "modulate:a", 1.0, 0.6)
	tw.tween_property(zone_sub, "modulate:a", 0.9, 0.9)
	tw.chain().tween_interval(2.4)
	tw.chain().set_parallel(true)
	tw.tween_property(zone_title, "modulate:a", 0.0, 0.9)
	tw.tween_property(zone_sub, "modulate:a", 0.0, 0.9)

func show_toast(title: String, sub: String) -> void:
	toast_title.text = title
	toast_sub.text = sub
	toast_t = 2.4
	var tw := create_tween()
	tw.tween_property(toast_box, "modulate:a", 1.0, 0.25)

func set_hint(text: String) -> void:
	if text == "":
		hint.modulate.a = 0.0
		hint.text = ""
	else:
		hint.text = text
		hint.modulate.a = 1.0

func flash(color: Color, dur := 0.18) -> void:
	flash_rect.color = color
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, dur)

func fade_to(alpha: float, dur: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, dur)
	return tw

func set_fade(alpha: float) -> void:
	fade.color.a = alpha
