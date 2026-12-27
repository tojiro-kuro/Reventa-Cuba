class_name Boss
extends CharacterBody2D
## El Corazón de Ceniza: jefe final en dos fases.

const GRAVITY := 900.0

var room: Room
var world: Node
var sprite: Sprite2D
var hp := 42
var max_hp := 42
var dead := false
var t := 0.0
var flash := 0.0
var invuln := 0.0
var state := "idle"
var state_t := 0.0
var cooldown := 1.6
var dir := -1
var volley_count := 0
var damaged_this_fight := false
var phase := 1

func setup(pos: Vector2, r: Room) -> void:
	room = r
	world = r.world
	position = pos

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(40, 40)
	cs.shape = sh
	cs.position = Vector2(0, 4)
	add_child(cs)
	sprite = Art.sprite("boss")
	sprite.position = Vector2(0, 2)
	add_child(sprite)
	z_index = 4
	if world:
		world.show_boss_bar(self)
		Au.play_music("music_boss", 1.6)
		Au.sfx("roar", 0.8, -3.0)

func _physics_process(delta: float) -> void:
	if dead or world == null or world.paused_world:
		return
	t += delta
	state_t += delta
	flash = maxf(0.0, flash - delta)
	invuln = maxf(0.0, invuln - delta)
	cooldown -= delta
	var pl: Player = world.player
	var to_pl := pl.global_position - global_position
	phase = 2 if hp <= max_hp / 2 else 1
	velocity.y = minf(velocity.y + GRAVITY * delta, 400.0)

	match state:
		"idle":
			dir = -1 if to_pl.x < 0 else 1
			velocity.x = dir * (26.0 if phase == 1 else 42.0)
			if cooldown <= 0.0:
				var roll := randf()
				if roll < 0.4:
					_set_state("volley")
				elif roll < 0.75:
					_set_state("telegraph")
				else:
					_set_state("summon")
		"telegraph":
			velocity.x = 0.0
			if state_t > 0.55:
				_set_state("slam")
		"slam":
			if state_t < 0.18:
				velocity.y = 620.0
				velocity.x = 0.0
			elif is_on_floor():
				world.shake(7.0, 0.3)
				Au.sfx("roar", 1.2, -4.0)
				for s in [-1, 1]:
					world.spawn_projectile(global_position + Vector2(s * 26, 18), Vector2(s * 210, 0), false, true)
				if phase == 2:
					world.spawn_projectile(global_position + Vector2(0, 10), Vector2(0, 260), false, true)
					world.spawn_projectile(global_position + Vector2(0, 10), Vector2(0, -260), false, true)
				_set_state("idle")
				cooldown = 1.5 if phase == 2 else 2.1
		"volley":
			velocity.x = 0.0
			if state_t > 0.35 and volley_count < (3 if phase == 1 else 5):
				if fmod(state_t, 0.16) < delta * 1.2:
					volley_count += 1
					var base := to_pl.normalized()
					var ang := randf_range(-0.35, 0.35)
					var d := base.rotated(ang)
					world.spawn_projectile(global_position + d * 24.0, d * (150.0 if phase == 1 else 190.0), false)
					Au.sfx("spell", 0.6, -8.0)
			if state_t > 0.9:
				volley_count = 0
				_set_state("idle")
				cooldown = 1.3 if phase == 2 else 1.9
		"summon":
			velocity.x = 0.0
			if state_t > 0.4 and hp > 6:
				for i in (2 if phase == 1 else 3):
					var e := Enemy.new()
					var p := global_position + Vector2(randf_range(-40, 40), -30)
					e.setup("flyer", p, room)
					room.add_child(e)
					room.enemies.append(e)
				Au.sfx("roar", 1.5, -10.0)
				_set_state("idle")
				cooldown = 2.6
	move_and_slide()
	if not pl.dead and hurt_rect().grow(-6).intersects(pl.visible_rect()):
		pl.hurt(1, global_position, "jefe")
	# animacion y estado visual
	Art.set_anim(sprite, "boss", "rage" if phase == 2 else "idle", t)
	sprite.modulate = Color(2.4, 2.2, 2.2) if flash > 0.0 else (Color(1.2, 0.9, 0.9) if state == "telegraph" else Color(1, 1, 1))
	sprite.flip_h = dir > 0

func _set_state(s: String) -> void:
	state = s
	state_t = 0.0

func hurt_rect() -> Rect2:
	return Rect2(global_position + Vector2(-24, -20), Vector2(48, 46))

func take_hit(dmg: int, from_pos: Vector2, _pogo: bool) -> void:
	if dead or invuln > 0.0:
		return
	hp -= dmg
	flash = 0.12
	invuln = 0.10
	damaged_this_fight = true
	GS.add_soul(9.0)
	world.spawn_burst(global_position, Color("#ffb0a0"), 10)
	world.hitstop(0.04)
	world.update_boss_bar(self)
	if hp <= 0:
		_die()

func _die() -> void:
	dead = true
	world.boss_defeated(self)
	queue_free()
