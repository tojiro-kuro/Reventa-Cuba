class_name Quality
## Calidad adaptable. El juego se dibuja a la resolucion real de la pantalla
## (canvas_items), asi que se ve nitido hasta 2K. En equipos modestos se usa
## un CRT ligero (sin copiar la pantalla entera) y la mitad de particulas.
## Opciones manuales en user://options.json:
##   "calidad": "auto" | "bajo" | "alto"
##   "fps": "auto" | "30" | "60" | "120" | "144" | "0" (0 = sin limite)

static var low := false


## Decide el nivel una vez al arrancar.
static func detect() -> void:
	low = _is_low_device()
	apply_fps()


## Limite de fotogramas por segundo: el juego corre de 30 a 144 FPS.
## La fisica va a 60 pasos y la posicion se interpola, asi que mas FPS se ve mas fluido
## y la velocidad de juego no cambia.
static func apply_fps() -> void:
	var pref := str(GS.options.get("fps", "auto"))
	var target := 0
	if pref == "0":
		target = 0
	elif pref in ["30", "60", "120", "144"]:
		target = int(pref)
	else:
		target = _auto_fps()
	Engine.max_fps = target


static func _auto_fps() -> int:
	var os_name := OS.get_name()
	if os_name == "Android" or os_name == "iOS" or os_name == "Web":
		return 60
	var refresh := DisplayServer.screen_get_refresh_rate()
	if refresh <= 0.0:
		return 60
	return clampi(int(round(refresh)), 30, 144)


static func _is_low_device() -> bool:
	var pref := str(GS.options.get("calidad", "auto"))
	if pref == "bajo":
		return true
	if pref == "alto":
		return false
	var model := OS.get_model_name()
	var rx := RegEx.new()
	rx.compile("^iPhone(\\d+),")
	var m := rx.search(model)
	if m:
		# iPhone9,x = iPhone 7 y anteriores (A10 o menos); iPhone10,x = iPhone 8 en adelante.
		return int(m.get_string(1)) <= 9
	if OS.get_name() == "Android":
		return OS.get_processor_count() <= 4
	return false


## Cantidad de particulas segun el nivel.
static func fx(n: int) -> int:
	if low:
		return maxi(1, int(round(n * 0.5)))
	return n


## --- contador y limite de FPS (opciones) -----------------------------------
const FPS_CAPS := ["auto", "30", "60", "120", "144", "0"]

static func counter_on() -> bool:
	return bool(GS.options.get("fps_counter", false))

static func toggle_counter() -> void:
	GS.options["fps_counter"] = not counter_on()
	GS.save_options()

static func fps_label() -> String:
	var v := str(GS.options.get("fps", "auto"))
	if v == "auto":
		return "AUTO"
	if v == "0":
		return "SIN LÍMITE"
	return v

## Pasa al siguiente limite: AUTO > 30 > 60 > 120 > 144 > SIN LIMITE > AUTO.
static func cycle_fps() -> void:
	var cur := str(GS.options.get("fps", "auto"))
	var i := FPS_CAPS.find(cur)
	GS.options["fps"] = FPS_CAPS[(i + 1) % FPS_CAPS.size()]
	GS.save_options()
	apply_fps()

