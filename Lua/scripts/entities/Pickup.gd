class_name Pickup
extends Node2D
## Objetos recogibles: motas, recuerdos, mejoras.

var kind := "mota"
var id := ""
var room: Room
var world: Node
var sprite: Sprite2D
var t := 0.0
var base_y := 0.0
var taken := false

func setup(k: String, pos: Vector2, pid: String, r: Room) -> void:
	kind = k
	id = pid
	room = r
	world = r.world
	position = pos + Vector2(0, -2)
	base_y = position.y

func _ready() -> void:
	t = randf() * 2.0
	# si ya se consiguio, no aparece
	match kind:
		"memory":
			if GS.memories.has(id):
				taken = true; queue_free(); return
		"wings":
			if GS.has_wings:
				taken = true; queue_free(); return
		"dash":
			if GS.has_dash:
				taken = true; queue_free(); return
		"health":
			if GS.flags.has("health_" + str(room.room_id)):
				taken = true; queue_free(); return
	var sheet := "mota"
	match kind:
		"memory": sheet = "memory"
		"wings": sheet = "wings"
		"dash": sheet = "dashup"
		"health": sheet = "mask"
	sprite = Art.sprite(sheet)
	if kind == "health":
		sprite.frame = 0
	add_child(sprite)
	z_index = 4
	if kind != "mota":
		var glow := Sprite2D.new()
		glow.texture = Art.proto("particle.png")
		glow.modulate = Color(1.4, 1.6, 2.0, 0.5)
		glow.scale = Vector2(3.5, 3.5)
		add_child(glow)

func _process(delta: float) -> void:
	if taken or sprite == null or world == null or world.paused_world:
		return
	t += delta
	match kind:
		"mota":
			Art.set_anim(sprite, "mota", "spin", t)
			position.y = base_y + sin(t * 3.0) * 1.5
		"memory":
			Art.set_anim(sprite, "memory", "idle", t)
			position.y = base_y + sin(t * 1.6) * 3.0
		_:
			position.y = base_y + sin(t * 2.0) * 2.0
	var pl: Player = world.player
	if pl == null or pl.dead:
		return
	var d := global_position.distance_to(pl.global_position)
	var reach := 12.0 if kind == "mota" else 18.0
	if d < reach:
		_collect(pl)

func _collect(pl: Player) -> void:
	taken = true
	match kind:
		"mota":
			GS.add_motas(1)
			Au.sfx("pickup", randf_range(0.95, 1.12), -12.0)
		"memory":
			GS.add_memory(id)
			Au.sfx("memory")
			world.spawn_burst(global_position, Color("#a8d0ff"), 14)
			world.open_memory(id)
		"wings":
			GS.has_wings = true
			GS.flags["got_wings"] = true
			GS.unlock("alas")
			Au.sfx("confirm")
			world.spawn_burst(global_position, Color("#cfe0ff"), 22)
			world.show_upgrade_card("ALAS DE POLVO", "Salta otra vez en el aire.\n[ESPACIO] dos veces", Art.proto("upgrade_wings.png"))
		"dash":
			GS.has_dash = true
			GS.flags["got_dash"] = true
			GS.unlock("bruma")
			Au.sfx("confirm")
			world.spawn_burst(global_position, Color("#7fe8d8"), 22)
			world.show_upgrade_card("PASO DE BRUMA", "Atraviesa el aire en un instante.\n[C]", Art.proto("upgrade_dash.png"))
		"health":
			GS.max_masks += 1
			GS.flags["health_" + str(room.room_id)] = true
			GS.heal_full()
			Au.sfx("heal")
			world.spawn_burst(global_position, Color("#ffd479"), 22)
			world.show_upgrade_card("MÁSCARA DE CENIZA", "Un latido más antes de apagarte.", null)
	GS.save_game()
	queue_free()
