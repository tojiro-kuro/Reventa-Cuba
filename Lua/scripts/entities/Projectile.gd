class_name Projectile
extends Node2D
## Destello de luz (del jugador) o escupitajo de piedra (enemigo).

var velocity := Vector2.ZERO
var friendly := false
var heavy := false
var life := 2.2
var sprite: Sprite2D
var room: Room
var world: Node
var t := 0.0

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

func _process(delta: float) -> void:
	t += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	position += velocity * delta
	sprite.frame = int(t * 16.0) % 2
	sprite.rotation = velocity.angle()
	if room and room.is_solid_at(position):
		world.spawn_burst(position, Color("#ffd0a0") if friendly else Color("#c08a80"), 6)
		queue_free()
		return
	if friendly:
		for e in room.targets_in(Rect2(position - Vector2(7, 7), Vector2(14, 14))):
			e.take_hit(2, position, false)
			world.spawn_burst(position, Color("#ffe0b0"), 10)
			queue_free()
			return
	else:
		if world.player and not world.player.dead:
			if Rect2(position - Vector2(6, 6), Vector2(12, 12)).intersects(world.player.visible_rect()):
				world.player.hurt(1, position)
				queue_free()
				return
	# fuera de la sala
	if room and (position.x < -30 or position.y < -30 or position.x > room.w * 16 + 30 or position.y > room.h * 16 + 30):
		queue_free()
