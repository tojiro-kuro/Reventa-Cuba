extends Node
## Paleta, tipografias y fabricas de controles de interfaz.

const GOLD := Color("#ffd479")
const GOLD_DIM := Color("#c99b46")
const PALE := Color("#c8d2e8")
const WHITE := Color("#f4f7ff")
const INK := Color("#0b0e1a")
const PANEL := Color("#111528")
const PANEL2 := Color("#1b2140")
const RED := Color("#ff6b5e")
const CYAN := Color("#7fe8d8")
const BLUE := Color("#8fb6ff")
const DIM := Color("#6d789b")

var font_main: FontFile
var font_bold: FontFile
var font_title: FontFile
var font_soft: FontFile

func _ready() -> void:
	font_main = _load_font("res://assets/fonts/Silkscreen-Regular.ttf")
	font_bold = _load_font("res://assets/fonts/Silkscreen-Bold.ttf")
	font_title = _load_font("res://assets/fonts/PressStart2P-Regular.ttf")
	font_soft = _load_font("res://assets/fonts/VT323-Regular.ttf")

func _load_font(path: String) -> FontFile:
	var f: FontFile = load(path)
	if f:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		f.multichannel_signed_distance_field = false
	return f

func settings(size: int, color: Color = PALE, font: FontFile = null, outline: int = 0) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = font if font else font_main
	ls.font_size = size
	ls.font_color = color
	if outline > 0:
		ls.outline_size = outline
		ls.outline_color = Color(0.02, 0.03, 0.07, 0.9)
	return ls

func label(text: String, size: int = 8, color: Color = PALE, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = settings(size, color, font_bold if bold else font_main)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func title_label(text: String, size: int = 12, color: Color = GOLD) -> Label:
	var l := label(text, size, color)
	l.label_settings = settings(size, color, font_title, 2)
	return l

func panel_style(bg: Color = PANEL, border: Color = GOLD_DIM, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

func panel(size: Vector2, bg: Color = PANEL, border: Color = GOLD_DIM) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(bg, border))
	if size != Vector2.ZERO:
		p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Etiqueta de tecla estilo retro: [ESPACIO]
func key_hint(action: String) -> String:
	match action:
		"jump": return "ESPACIO"
		"attack": return "X"
		"dash": return "C"
		"cast": return "V"
		"focus": return "A"
		"interact": return "E"
		"pause": return "ESC"
	return action.to_upper()
