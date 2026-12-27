class_name FpsCounter
extends CanvasLayer
## Contador de FPS con el estilo del juego: fuente pixel, panel dorado discreto.
## Va en una capa por debajo de los menus y por encima del HUD, asi que el CRT lo
## cubre como al resto de la pantalla. Se activa en Opciones > Contador de FPS.
## Con --fpslog imprime la media y el minimo cada segundo (para medir en la consola).

const WINDOW := 0.5     # segundos de media para el texto (mas estable que el fotograma)

var _panel: PanelContainer
var _lbl: Label
var _t := 0.0
var _frames := 0
var _worst := 0.0       # peor fotograma (ms) de la ventana
var _log_t := 0.0
var _log := false
var _log_frames := 0
var _log_worst := 0.0

func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_log = OS.get_cmdline_user_args().has("--fpslog")
	_panel = Ui.panel(Vector2.ZERO, Color(0.07, 0.08, 0.16, 0.88), Ui.GOLD_DIM)
	_panel.position = Vector2(164, 3)
	add_child(_panel)
	_lbl = Ui.label("", 6, Ui.GOLD)
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.custom_minimum_size = Vector2(40, 8)
	_panel.add_child(_lbl)
	visible = false

func _process(delta: float) -> void:
	var on := Quality.counter_on()
	visible = on
	if delta > 0.0:
		_worst = maxf(_worst, delta)
		_log_worst = maxf(_log_worst, delta)
	_frames += 1
	_log_frames += 1
	_t += delta
	_log_t += delta
	if on and _t >= WINDOW:
		var fps := float(_frames) / _t
		var worst_fps := 1.0 / maxf(_worst, 0.0001)
		_lbl.text = "%d FPS" % int(round(fps))
		_lbl.label_settings.font_color = Ui.GOLD if worst_fps >= fps * 0.6 else Ui.RED
		_t = 0.0
		_frames = 0
		_worst = 0.0
	if _log and _log_t >= 1.0:
		print("FPS media=%.1f peor_fotograma=%.1f ms limite=%d" % [
			float(_log_frames) / _log_t, _log_worst * 1000.0, Engine.max_fps])
		_log_t = 0.0
		_log_frames = 0
		_log_worst = 0.0
