class_name Enemy
extends CharacterBody2D
## Criaturas de piedra: cascaron (walker), polilla (flyer), espina (spitter) y guardian.

const GRAVITY := 980.0

var kind := "walker"
var room: Room = null
var world: Node = null
var sprite: Sprite2D
var hp := 2
var max_hp := 2
var damage := 1
var dir := -1
var t := 0.0
var dead := false
var flash := 0.0
var invuln := 0.0
var cooldown := 0.0
var shoot_t := 0.0   # tiempo restante de la animacion de disparo
var home := Vector2.ZERO
var aggro := false
var dash_state := 0.0
var dust_t := 0.0

func setup(k: String, pos: Vector2, r: Room) -> void:
	kind = k
	room = r
	world = r.world
	home = pos
	position = pos
	match kind:
		"walker":
			hp = 2; damage = 1
		"flyer":
			hp = 2; damage = 1
		"spitter":
			hp = 3; damage = 1
		"guardian":
			hp = 14; damage = 1
	max_hp = hp

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	match kind:
		"walker":
			sh.size = Vector2(13, 11); cs.position = Vector2(0, 0)
		"flyer":
			sh.size = Vector2(12, 10); cs.position = Vector2(0, 0)
		"spitter":
			sh.size = Vector2(14, 18); cs.position = Vector2(0, -2)
		"guardian":
			sh.size = Vector2(20, 26); cs.position = Vector2(0, -2)
	cs.shape = sh
	add_child(cs)
	sprite = Art.sprite(kind)
	sprite.position = Vector2(0, -1)
	add_child(sprite)
	z_index = 3
	t = randf() * 3.0
	cooldown = randf() * 1.5

func _physics_process(delta: float) -> void:
	if world == null or world.paused_world:
		return
	t += delta
	flash = maxf(0.0, flash - delta)
	invuln = maxf(0.0, invuln - delta)
	cooldown = maxf(0.0, cooldown - delta)
	if dead:
		return
	var pl: Player = world.player if world else null
	var to_player: Vector2 = (pl.global_position - global_position) if pl else Vector2.ZERO
	var dist: float = to_player.length()

	match kind:
		"walker":
			velocity.y = minf(velocity.y + GRAVITY * delta, 400.0)
			velocity.x = dir * 34.0
			var tx := int(floor((global_position.x + dir * 10) / 16.0))
			var ty := int(floor((global_position.y + 10) / 16.0))
			if room.is_solid_tile(tx, ty) or not room.is_solid_tile(tx, ty + 1):
				dir = -dir
			_far_off_screen_cull(pl)
		"flyer":
			var base := home + Vector2(sin(t * 1.4) * 22.0, cos(t * 1.9) * 14.0)
			if dist < 150.0:
				base = pl.global_position + Vector2(-24.0 * signf(to_player.x), -8)
			global_position = global_position.lerp(base, clampf(delta * 2.2, 0.0, 1.0))
			velocity = Vector2.ZERO
			dir = -1 if to_player.x < 0 else 1
		"spitter":
			velocity = Vector2.ZERO
			if dist < 190.0:
				aggro = true
			if aggro and cooldown <= 0.0:
				cooldown = 1.9
				shoot_t = 0.4
				var d := to_player.normalized()
				world.spawn_projectile(global_position + d * 10.0, d * 135.0, false)
				world.spawn_burst(global_position + d * 8.0, Color("#ff8a6b"), 5)
				Au.sfx("spell", 0.7, -8.0)
		"guardian":
			velocity.y = minf(velocity.y + GRAVITY * delta, 460.0)
			if dash_state > 0.0:
				dash_state -= delta
				velocity.x = dir * 210.0
				dust_t -= delta
				if dust_t <= 0.0:
					dust_t = 0.05
					world.spawn_dust(global_position + Vector2(0, 12), Color("#8a94b4"), 1)
			else:
				if dist < 220.0:
					dir = -1 if to_player.x < 0 else 1
				velocity.x = dir * 34.0
				if cooldown <= 0.0 and dist < 130.0 and absf(to_player.y) < 40.0:
					cooldown = 2.4
					dash_state = 0.45
					Au.sfx("roar", 1.6, -14.0)
					world.shake(2.0, 0.15)
			var tx2 := int(floor((global_position.x + dir * 14) / 16.0))
			var ty2 := int(floor((global_position.y + 12) / 16.0))
			if room.is_solid_tile(tx2, ty2) or not room.is_solid_tile(tx2, ty2 + 1):
				dir = -dir
	move_and_slide()
	# daño por contacto
	if pl and not pl.dead and hurt_rect().grow(-2).intersects(pl.visible_rect()):
		pl.hurt(damage, global_position)
	_update_anim(delta)

func _far_off_screen_cull(_pl: Player) -> void:
	if kind == "walker" and global_position.y > room.h * 16 + 60:
		queue_free()

func _update_anim(delta: float) -> void:
	shoot_t = maxf(0.0, shoot_t - delta)
	# golpeado: fila de daño mientras dura el destello
	if flash > 0.0 and kind in ["walker", "spitter", "guardian"]:
		Art.set_anim(sprite, kind, "hurt", 0.14 - flash)
	else:
		match kind:
			"walker":
				Art.set_anim(sprite, "walker", "walk" if absf(velocity.x) > 1.0 else "idle", t)
			"flyer":
				Art.set_anim(sprite, "flyer", "fly", t)
			"spitter":
				if shoot_t > 0.0:
					Art.set_anim(sprite, "spitter", "shoot", 0.4 - shoot_t)
				else:
					Art.set_anim(sprite, "spitter", "idle", t)
			"guardian":
				Art.set_anim(sprite, "guardian", "walk" if absf(velocity.x) > 5.0 else "idle", t)
	sprite.flip_h = dir > 0
	sprite.modulate = Color(2.2, 2.2, 2.4) if flash > 0.0 else Color(1, 1, 1)

func hurt_rect() -> Rect2:
	match kind:
		"walker": return Rect2(global_position + Vector2(-8, -8), Vector2(16, 14))
		"flyer": return Rect2(global_position + Vector2(-9, -8), Vector2(18, 14))
		"spitter": return Rect2(global_position + Vector2(-8, -11), Vector2(16, 20))
		"guardian": return Rect2(global_position + Vector2(-12, -16), Vector2(24, 30))
	return Rect2(global_position - Vector2(8, 8), Vector2(16, 16))

func take_hit(dmg: int, from_pos: Vector2, pogo: bool) -> void:
	if dead or invuln > 0.0:
		return
	hp -= dmg
	flash = 0.14
	invuln = 0.12
	GS.add_soul(11.0)
	world.spawn_burst(global_position, Color("#ffd0a0"), 8)
	world.hitstop(0.04)
	if kind != "guardian" or pogo:
		var d := 1.0 if global_position.x >= from_pos.x else -1.0
		velocity = Vector2(d * (60.0 if kind != "guardian" else 10.0), -70.0 if kind != "guardian" else 0.0)
	if hp <= 0:
		_die()

func _die() -> void:
	dead = true
	GS.count_stat("kills")
	world.spawn_burst(global_position, Color("#c8d2e8"), 18)
	world.shake(2.5, 0.12)
	Au.sfx("hit", 0.7)
	if kind == "guardian":
		GS.flags["guardian_dead"] = true
		world.on_guardian_dead(self)
		for i in 6:
			room._spawn_pickup("mota", global_position + Vector2(randf_range(-14, 14), randf_range(-14, 0)))
	else:
		room._spawn_pickup("mota", global_position)
	queue_free()
