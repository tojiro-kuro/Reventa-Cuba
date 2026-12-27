class_name Projectile
extends Node2D
## Destello de luz (del jugador) o escupitajo de piedra (enemigo).
##
## Pulido: estela que se desvanece, halo que palpita, la piedra rueda y se balancea,
## y el impacto o el fin de vida no cortan en seco: se encogen y se apagan en unos 0,2 s.
## La logica de choque (sala, jugador, enemigos) no cambia.

const TRAIL_LEN := 7        # posiciones guardadas para la estela
const FADE_TIME := 0.2      # duracion del desvanecimiento al impactar o caducar

var velocity := Vector2.ZERO
var friendly := false
var heavy := false
var life := 2.2
var sprite: Sprite2D
var room: Room
var world: Node
var t := 0.0

var _trail: Array[Vector2] = []
var _fade := -1.0           # >= 0 mientras se desvanece: segundos restantes
var _k := 1.0               # opacidad/escala actual (0..1)

func setup(pos: Vector2, vel: Vector2, is_friendly: bool, r: Room, w: Node, is_heavy := false) -> void:
	position = pos
	velocity = vel
	friendly = is_friendly
	heavy = is_heavy
	room = r
	world = w

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = Art.proto("projectile.png")
	sprite.hframes = 2
	sprite.vframes = 1
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if friendly:
		sprite.modulate = Color(1.6, 1.5, 1.2)
	else:
		sprite.modulate = Color(1.5, 0.7, 0.55)
		sprite.scale = Vector2(1.3, 1.3) if heavy else Vector2(1.0, 1.0)
	add_child(sprite)
	z_index = 6
	if not friendly:
		add_to_group("enemy_proj")

func reflect() -> void:
	# el golpe de Lua devuelve el escupitajo contra quien lo lanzo
	if friendly:
		return
	friendly = true
	remove_from_group("enemy_proj")
	add_to_group("player_proj")
	velocity = -velocity * 1.25
	life = 2.0
	_trail.clear()
	sprite.modulate = Color(1.6, 1.5, 1.2)
	sprite.scale = Vector2(1.0, 1.0)
	world.spawn_burst(position, Color("#fff6d8"), 8)

## Empieza el desvanecimiento: deja de moverse y de chocar, y se apaga en FADE_TIME.
func _fade_out() -> void:
	if _fade >= 0.0:
		return
	_fade = FADE_TIME
	velocity = Vector2.ZERO

func _process(delta: float) -> void:
	t += delta
	if _fade >= 0.0:
		_fade -= delta
		if _fade <= 0.0:
			queue_free()
			return
		_draw_state()
		return
	life -= delta
	if life <= 0.0:
		_fade_out()
		return
	position += velocity * delta
	_trail.push_front(position)
	if _trail.size() > TRAIL_LEN:
		_trail.resize(TRAIL_LEN)
	# la piedra rueda; la luz apunta a donde va y se balancea un poco
	if friendly:
		sprite.rotation = velocity.angle()
		sprite.position = Vector2.ZERO
	else:
		sprite.rotation = t * 7.0
		sprite.position = Vector2(0.0, sin(t * 14.0) * 0.7)
	sprite.frame = int(t * 16.0) % 2
	_draw_state()
	if room and room.is_solid_at(position):
		world.spawn_burst(position, Color("#ffd0a0") if friendly else Color("#c08a80"), 6)
		_fade_out()
		return
	if friendly:
		for e in room.targets_in(Rect2(position - Vector2(7, 7), Vector2(14, 14))):
			e.take_hit(2, position, false)
			world.spawn_burst(position, Color("#ffe0b0"), 10)
			_fade_out()
			return
	else:
		if world.player and not world.player.dead:
			if Rect2(position - Vector2(6, 6), Vector2(12, 12)).intersects(world.player.visible_rect()):
				world.player.hurt(1, position, "proyectil")
				_fade_out()
				return
	# fuera de la sala: no hace falta desvanecerse, ya no se ve
	if room and (position.x < -30 or position.y < -30 or position.x > room.w * 16 + 30 or position.y > room.h * 16 + 30):
		queue_free()

## Actualiza escala y opacidad del destello y pide redibujar la estela y el halo.
func _draw_state() -> void:
	var k := 1.0
	if _fade >= 0.0:
		k = clampf(_fade / FADE_TIME, 0.0, 1.0)
	_k = k
	sprite.scale = (Vector2(1.3, 1.3) if (heavy and not friendly) else Vector2.ONE) * lerpf(0.35, 1.0, k)
	sprite.modulate.a = k
	queue_redraw()

## Estela y halo, en coordenadas locales (la estela se queda atras al moverse).
func _draw() -> void:
	var k := _k
	var col := Color(1.0, 0.95, 0.75) if friendly else Color(1.0, 0.55, 0.42)
	var n := _trail.size()
	for i in range(1, n):
		var a := (1.0 - float(i) / float(TRAIL_LEN)) * 0.42 * k
		var w := (1.0 - float(i) / float(TRAIL_LEN)) * 2.4 + 0.6
		draw_line(_trail[i - 1] - position, _trail[i] - position, Color(col.r, col.g, col.b, a), w)
	var glow := (0.2 + 0.08 * sin(t * 12.0)) * k
	draw_circle(Vector2.ZERO, (6.0 if friendly else 5.0) * lerpf(0.6, 1.0, k), Color(col.r, col.g, col.b, glow))
