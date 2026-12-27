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
var windup := 0.0        # aviso antes del disparo del lanzador
## Pruebas A/B del bot: BOT_LEGACY=1 usa el lanzador anterior (apunta al disparar, sin linea de vision).
static var legacy_spitter := false
var aim := Vector2.LEFT  # direccion fijada al empezar el aviso (se ve en la linea de puntos)
var stun := 0.0          # aturdido por un golpe: no obedece a su IA
var knock := Vector2.ZERO  # empuje del golpe, se frena con el tiempo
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

	if stun > 0.0:
		# aturdido: solo empuje y gravedad, sin IA
		stun -= delta
		if kind == "flyer":
			global_position += knock * delta
		else:
			velocity.x = knock.x
			velocity.y = minf(velocity.y + GRAVITY * delta, 400.0)
			move_and_slide()
		knock.x = move_toward(knock.x, 0.0, 900.0 * delta)
		knock.y = move_toward(knock.y, 0.0, 600.0 * delta)
		if pl and not pl.dead and hurt_rect().grow(-2).intersects(pl.visible_rect()):
			pl.hurt(damage, global_position, "contacto_" + kind)
		_update_anim(delta)
		return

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
			if aggro and cooldown <= 0.0 and windup <= 0.0 and pl and not pl.dead and (legacy_spitter or _has_los(pl.global_position)):
				# aviso legible: fija la direccion ya y la muestra durante 0,42 s; solo si hay linea libre
				windup = 0.42
				cooldown = 2.1
				aim = to_player.normalized()
			if windup > 0.0:
				windup -= delta
				shoot_t = 0.1
				queue_redraw()
				if windup <= 0.0 and pl and not pl.dead:
					var d := to_player.normalized() if legacy_spitter else aim
					world.spawn_projectile(global_position + d * 10.0, d * 135.0, false)
					world.spawn_burst(global_position + d * 8.0, Color("#ff8a6b"), 5)
					shoot_t = 0.25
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
		pl.hurt(damage, global_position, "contacto_" + kind)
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
	# aturdimiento y empuje (como un golpe de caballero: el enemigo retrocede y no reacciona)
	var d := 1.0 if global_position.x >= from_pos.x else -1.0
	var big := kind == "guardian"
	stun = 0.08 if big else 0.2
	windup = 0.0            # un golpe interrumpe el disparo en preparacion
	queue_redraw()
	dash_state = 0.0        # y la embestida del guardian
	knock = Vector2(d * (40.0 if big else 190.0), -20.0 if big else -110.0)
	if pogo:
		knock = Vector2.ZERO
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

## Linea libre de muros entre el lanzador y el objetivo (muestreo cada 1/7 del trayecto).
func _has_los(target: Vector2) -> bool:
	if room == null:
		return true
	for i in range(1, 7):
		if room.is_solid_at(global_position.lerp(target, float(i) / 7.0)):
			return false
	return true

## Linea de puntos hacia la direccion comprometida, que se va apagando al disparar.
func _draw() -> void:
	if kind != "spitter" or windup <= 0.0 or legacy_spitter:
		return
	var k := 1.0 - windup / 0.42   # 0 al empezar el aviso, 1 al disparar
	var col := Color(1.0, 0.55, 0.42, 0.25 + 0.5 * k)
	var d := aim
	var p := 12.0
	while p < 74.0:
		draw_line(d * p, d * minf(p + 4.0, 74.0), col, 1.0)
		p += 8.0
