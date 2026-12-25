class_name Player
extends CharacterBody2D
## Lua: controlador de plataformas con farol (movimiento, ataque, dash, alma, curacion).

const SPEED := 112.0
const ACCEL := 1100.0
const AIR_ACCEL := 780.0
const FRICTION := 1000.0   # frenado mas suave: el cuerpo tarda ~0.1 s en parar
const GRAVITY := 1020.0
const MAX_FALL := 430.0
const JUMP_V := -332.0
const DOUBLE_V := -300.0
const WALL_SLIDE := 78.0
const WALL_JUMP_X := 190.0
const DASH_SPEED := 340.0
const DASH_TIME := 0.15
const ATTACK_CD := 0.30
const ATTACK_ACTIVE := 0.18
const INVULN := 1.05
const FOCUS_TIME := 0.85
const SOUL_COST := 33.0
const SOUL_PER_HIT := 11.0

var world: Node = null
var room: Room = null
var sprite: Sprite2D
var shape: CollisionShape2D

var facing := 1
var anim_t := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var can_double := true
var can_dash := true
var dash_timer := 0.0
var dash_cd := 0.0
var dash_dir := 1
var attack_cd := 0.0
var attack_timer := 0.0
var attack_dir := "side"
var invuln := 0.0
var control_lock := 0.0
var focus_timer := 0.0
var dead := false
var frozen := false
var land_timer := 0.0
var step_timer := 0.0
var _hit_ids: Array = []

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	shape = CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(10, 18)
	shape.shape = sh
	shape.position = Vector2(0, -1)
	add_child(shape)
	var glow := Sprite2D.new()
	glow.texture = Art.proto("particle.png")
	glow.modulate = Color(1.5, 1.15, 0.6, 0.30)
	glow.scale = Vector2(9, 9)
	glow.position = Vector2(6, 2)
	glow.z_index = -1
	add_child(glow)
	sprite = Art.sprite("player")
	sprite.position = Vector2(0, -1)
	add_child(sprite)
	halo = _make_halo()
	add_child(halo)
	anchors = _load_anchors()
	z_index = 5

func set_room(r: Room) -> void:
	room = r

func _physics_process(delta: float) -> void:
	if frozen or dead:
		if dead:
			_update_anim(delta)
		velocity.x = 0
		if not is_on_floor():
			velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		move_and_slide()
		return

	# --- temporizadores ---
	coyote = maxf(0.0, coyote - delta) if not is_on_floor() else 0.10
	jump_buffer = maxf(0.0, jump_buffer - delta)
	attack_cd = maxf(0.0, attack_cd - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	invuln = maxf(0.0, invuln - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	control_lock = maxf(0.0, control_lock - delta)
	land_timer = maxf(0.0, land_timer - delta)

	var on_floor := is_on_floor()
	if on_floor:
		can_double = true
		can_dash = true

	# --- entrada horizontal ---
	var ix := Input.get_axis("move_left", "move_right")
	if Input.is_action_just_pressed("move_left"):
		facing = -1
	elif Input.is_action_just_pressed("move_right"):
		facing = 1
	if absf(ix) > 0.1:
		facing = 1 if ix > 0.0 else -1   # analogico: 0.3 de fuerza tambien mira a un lado

	if control_lock <= 0.0 and focus_timer <= 0.0:
		if Input.is_action_just_pressed("jump"):
			jump_buffer = 0.12
		_handle_movement(delta, ix, on_floor)
		_handle_actions(delta, ix, on_floor)

	# --- dash ---
	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = Vector2(dash_dir * DASH_SPEED, 0)
		if dash_timer <= 0.0:
			velocity.x = dash_dir * SPEED * 1.15
			dash_cd = 0.12
	else:
		# --- gravedad ---
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		if is_on_wall() and velocity.y > 0 and absf(ix) > 0.1 and signf(ix) == -signf(get_wall_normal().x):
			velocity.y = minf(velocity.y, WALL_SLIDE)
			if randf() < 0.25:
				world.spawn_dust(global_position + Vector2(-get_wall_normal().x * 6, 0), Color("#9fb4d8"), 1)

	move_and_slide()

	# --- pinchos ---
	if room and room.is_hazard_at(global_position + Vector2(0, 8)):
		hurt(1, global_position - Vector2(facing * 10, 0))

	# --- caida fuera de la sala ---
	if world:
		world.check_bounds(self)

	_update_anim(delta)

func _handle_movement(delta: float, ix: float, on_floor: bool) -> void:
	var target := ix * SPEED
	if dash_timer > 0.0:
		return
	if absf(ix) > 0.1:
		if not GS.flags.has("moved_once"):
			GS.flags["moved_once"] = true
			GS.unlock("primer_paso")
		var acc := ACCEL if on_floor else AIR_ACCEL
		velocity.x = move_toward(velocity.x, target, acc * delta)
	else:
		var fr := FRICTION if on_floor else FRICTION * 0.35
		velocity.x = move_toward(velocity.x, 0.0, fr * delta)

	# salto (con coyote y buffer)
	if jump_buffer > 0.0:
		if coyote > 0.0 and on_floor:
			_do_jump(JUMP_V)
		elif is_on_wall() and not on_floor:
			var n := get_wall_normal()
			velocity.x = -n.x * WALL_JUMP_X
			velocity.y = JUMP_V * 0.92
			can_double = true
			jump_buffer = 0.0
			Au.sfx("jump", 1.15)
			world.spawn_dust(global_position, Color("#cfe0ff"), 4)
		elif can_double and GS.has_wings:
			_do_jump(DOUBLE_V)
			can_double = false
			world.spawn_dust(global_position + Vector2(0, 8), Color("#cfe0ff"), 5)

	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= 0.45

func _do_jump(v: float) -> void:
	velocity.y = v
	coyote = 0.0
	jump_buffer = 0.0
	land_timer = 0.0
	Au.sfx("jump", randf_range(0.96, 1.06))
	world.spawn_dust(global_position + Vector2(0, 9), Color("#b9c8e8"), 3)

func _handle_actions(delta: float, ix: float, on_floor: bool) -> void:
	# dash
	if Input.is_action_just_pressed("dash") and GS.has_dash and can_dash and dash_cd <= 0.0:
		dash_dir = facing
		dash_timer = DASH_TIME
		can_dash = false
		invuln = maxf(invuln, DASH_TIME + 0.05)
		Au.sfx("dash", randf_range(0.94, 1.05))
		world.spawn_dust(global_position, Color("#7fe8d8"), 8)
		world.shake(2.0, 0.12)
	# ataque
	if Input.is_action_just_pressed("attack") and attack_cd <= 0.0:
		_start_attack()
	# hechizo
	if Input.is_action_just_pressed("cast") and GS.soul >= SOUL_COST:
		GS.add_soul(-SOUL_COST)
		Au.sfx("spell")
		world.spawn_projectile(global_position + Vector2(facing * 8, -2), Vector2(facing * 260, 0), true)
		world.hitstop(0.03)
	# curacion (mantener)
	if Input.is_action_pressed("focus") and GS.soul >= SOUL_COST and on_floor and GS.masks < GS.max_masks:
		focus_timer += delta
		if focus_timer >= FOCUS_TIME:
			focus_timer = 0.0
			GS.add_soul(-SOUL_COST)
			GS.set_masks(GS.masks + 1)
			if not GS.damage_taken_this_run:
				GS.unlock("motera")
			Au.sfx("heal")
			world.spawn_burst(global_position, Color("#ffe6b4"), 16)
			world.float_text(global_position + Vector2(0, -18), "+1", Color("#ffd479"))
	else:
		if focus_timer > 0.0:
			focus_timer = 0.0
	# interaccion
	if Input.is_action_just_pressed("interact"):
		world.try_interact(self)

func _start_attack() -> void:
	attack_cd = ATTACK_CD
	attack_timer = ATTACK_ACTIVE
	_hit_ids.clear()
	if Input.is_action_pressed("move_up"):
		attack_dir = "up"
	elif Input.is_action_pressed("move_down") and not is_on_floor():
		attack_dir = "down"
	else:
		attack_dir = "side"
	Au.sfx("hit", randf_range(0.9, 1.1), -6.0)
	world.shake(1.2, 0.08)
	_apply_attack()

func attack_rect() -> Rect2:
	var p := global_position
	match attack_dir:
		"up": return Rect2(p.x - 10, p.y - 26, 20, 22)
		"down": return Rect2(p.x - 10, p.y + 2, 20, 22)
		_: return Rect2(p.x + (4 if facing > 0 else -26), p.y - 12, 22, 22)

func _apply_attack() -> void:
	if room == null:
		return
	var hit_any := false
	var pogo := attack_dir == "down"
	for t in room.targets_in(attack_rect()):
		if _hit_ids.has(t.get_instance_id()):
			continue
		_hit_ids.append(t.get_instance_id())
		t.take_hit(GS.nail_damage, global_position, pogo)
		hit_any = true
	# vasijas y muros falsos
	if room.hit_props(attack_rect()):
		hit_any = true
	if room.break_secret_walls_near(attack_rect()):
		hit_any = true
		world.hitstop(0.08)
	if hit_any:
		world.hitstop(0.055)
		world.shake(2.4, 0.1)
		if pogo:
			velocity.y = -300
			can_double = true
			can_dash = true
			GS.count_stat("pogos")
			GS.add_soul(SOUL_PER_HIT)
		elif GS.soul < GS.soul_max:
			GS.add_soul(SOUL_PER_HIT)

func hurt(amount: int, from_pos: Vector2) -> void:
	if invuln > 0.0 or dead:
		return
	GS.set_masks(GS.masks - amount)
	GS.damage_taken_this_run = true
	invuln = INVULN
	control_lock = 0.22
	var dir := 1.0 if global_position.x >= from_pos.x else -1.0
	velocity = Vector2(dir * 150.0, -180.0)
	attack_timer = 0.0
	focus_timer = 0.0
	Au.sfx("hurt")
	world.shake(5.0, 0.25)
	world.hitstop(0.09)
	world.flash(Color(1, 0.35, 0.35, 0.35))
	world.spawn_burst(global_position, Color("#ff8a7a"), 12)
	if GS.masks <= 0:
		_die()

func _die() -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	anim_t = 0.0
	Au.sfx("death")
	world.on_player_death()

func revive_at(pos: Vector2) -> void:
	dead = false
	invuln = 1.2
	global_position = pos
	velocity = Vector2.ZERO
	anim_t = 0.0
	move_to_front_z()

func move_to_front_z() -> void:
	z_index = 5

var land_t := 0.0
var was_on_floor := true
var idle_clock := 0.0   # segundos seguidos quieta (activa "fidget")
var skid_t := 0.0       # tiempo restante de la animacion de frenado
var was_run := false    # estaba corriendo en el cuadro anterior
var run_t := 0.0        # reloj de la carrera: va al ritmo de la velocidad real
var halo: Sprite2D
var anchors: Array = []   # posicion de la lampara por cuadro (player_anchors.json)

## Halo calido aditivo: ilumina un poco el mapa alrededor de la lampara.
func _make_halo() -> Sprite2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 80
	t.height = 80
	var s := Sprite2D.new()
	s.texture = t
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	s.modulate = Color(1.0, 0.72, 0.36, 0.0)
	s.z_index = 1
	return s

func _load_anchors() -> Array:
	if not FileAccess.file_exists("res://assets/sprites/player_anchors.json"):
		return []
	var f := FileAccess.open("res://assets/sprites/player_anchors.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) == TYPE_DICTIONARY:
		return data.get("rows", [])
	return []

## Sigue la lampara en el cuadro actual y se inclina hacia donde mira.
func _update_halo() -> void:
	if halo == null or anchors.is_empty() or sprite.hframes <= 0:
		return
	var row := sprite.frame / sprite.hframes
	var col := sprite.frame % sprite.hframes
	if row >= anchors.size() or col >= anchors[row].size():
		return
	var a: Array = anchors[row][col]
	var ax := float(a[0]) - 16.0
	var ay := float(a[1]) - 16.0
	var aim := float(a[2]) * 7.0
	if sprite.flip_h:
		ax = -ax
		aim = -aim
	halo.position = Vector2(ax + aim, ay - 1.0)
	halo.modulate.a = float(a[3])

func _update_anim(delta: float) -> void:
	anim_t += delta
	land_t = maxf(0.0, land_t - delta)
	skid_t = maxf(0.0, skid_t - delta)
	if absf(velocity.x) > 1.0 or not is_on_floor() or attack_timer > 0.0 or dash_timer > 0.0 or focus_timer > 0.0:
		idle_clock = 0.0
	var row := 0
	if dead:
		Art.set_anim(sprite, "player", "death", anim_t)
		sprite.flip_h = facing < 0
		return
	# frenado: si venias corriendo y ya casi no te mueves, deslizas los pies
	if was_run and absf(velocity.x) <= 12.0 and is_on_floor() and dash_timer <= 0.0 and attack_timer <= 0.0:
		skid_t = 0.2
	was_run = absf(velocity.x) > 12.0 and is_on_floor()
	# aterrizaje: al pasar de aire a suelo, un instante de aplastamiento
	if is_on_floor() and not was_on_floor and velocity.y >= -20.0:
		land_t = 0.11
	was_on_floor = is_on_floor()
	if focus_timer > 0.0:
		Art.set_anim(sprite, "player", "focus", anim_t)
	elif attack_timer > 0.0:
		var an := "attack"
		if attack_dir == "up":
			an = "up"
		elif attack_dir == "down":
			an = "down"
		Art.set_anim(sprite, "player", an, ATTACK_ACTIVE - attack_timer)
	elif dash_timer > 0.0:
		Art.set_anim(sprite, "player", "dash", anim_t)
	elif is_on_wall() and not is_on_floor() and velocity.y > 0:
		Art.set_anim(sprite, "player", "wall", anim_t)
	elif not is_on_floor():
		Art.set_anim(sprite, "player", "jump" if velocity.y < 0 else "fall", anim_t)
	elif land_t > 0.0:
		Art.set_anim(sprite, "player", "land", 0.11 - land_t)
	elif skid_t > 0.0 and absf(velocity.x) <= 12.0:
		Art.set_anim(sprite, "player", "skid", 0.2 - skid_t)
	elif absf(velocity.x) > 12.0:
		# el ciclo de la carrera depende de la velocidad real: no hay saltos de pasos
		run_t += delta * clampf(absf(velocity.x) / SPEED, 0.45, 1.25)
		Art.set_anim(sprite, "player", "run", run_t)
		step_timer -= delta
		if step_timer <= 0.0:
			step_timer = 0.26
			if is_on_floor():
				world.spawn_dust(global_position + Vector2(0, 9), Color("#8a94b4"), 1)
	else:
		idle_clock += delta
		if idle_clock > 4.0:
			Art.set_anim(sprite, "player", "fidget", idle_clock - 4.0)
		else:
			Art.set_anim(sprite, "player", "idle", anim_t)
	sprite.flip_h = facing < 0
	_update_halo()
	# parpadeo al ser invulnerable
	sprite.modulate.a = 1.0 if invuln <= 0.0 or fmod(invuln, 0.16) < 0.09 else 0.35

func visible_rect() -> Rect2:
	return Rect2(global_position - Vector2(5, 10), Vector2(10, 20))
