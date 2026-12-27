class_name Hint
## Textos de ayuda que cambian segun el metodo de entrada activo (GS.input_mode):
## - "keyboard": la tecla real, p. ej. [E] o [ESC].
## - "touch": el nombre del boton del HUD tactil, p. ej. [Interactuar].
## Asi el movil sin teclado ve los botones que tiene, y con teclado externo ve las teclas.

const KEYS := {
	"move": "FLECHAS / WASD", "jump": "ESPACIO", "attack": "X", "dash": "C", "cast": "V",
	"focus": "F", "interact": "E", "pause": "ESC", "map": "M", "map_zoom": "R",
}
const TOUCH := {
	"jump": "Saltar", "attack": "Golpe", "dash": "Esquivar", "cast": "Destello", "focus": "Concentrar",
	"interact": "Interactuar", "map": "Mapa", "map_zoom": "Zoom", "pause": "Pausa",
}

static func is_touch() -> bool:
	return str(GS.input_mode) == "touch" or str(GS.options.get("touch", "auto")) == "on"

## Texto entre corchetes para la accion dada, segun el modo activo.
static func key(action: String) -> String:
	if is_touch():
		return "[" + str(TOUCH.get(action, action)) + "]"
	return "[" + str(KEYS.get(action, action)) + "]"
