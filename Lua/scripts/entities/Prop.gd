class_name Prop
extends Node2D
## Objetos interactivos del mundo: faroles, tablillas, vasijas y personajes.

var kind := "tablet"
var id := ""
var room: Room
var world: Node
var sprite: Sprite2D
var t := 0.0
var used := false
var lit := false
var broken := false
var prompt: Node2D
var _glow: Sprite2D = null   # brillo del NPC: crece cuando Lua se acerca
var _att := 0.0              # 0..1: atencion del NPC hacia Lua

func setup(k: String, pos: Vector2, pid: String, r: Room) -> void:
	kind = k
	id = pid
	room = r
	world = r.world
	position = pos

func _ready() -> void:
	t = randf() * 2.0
	match kind:
		"bench":
			sprite = Art.sprite("bench")
			lit = GS.flags.has("bench_" + str(room.room_id))
			Art.set_anim(sprite, "bench", "on" if lit else "off", t)
		"tablet":
			sprite = Art.sprite("tablet")
		"vase":
			sprite = Art.sprite("vase")
			sprite.position = Vector2(0, -7)
		"npc":
			var sheet := "portrait_lua"
			match id:
				"cenizo": sheet = "npc_cenizo"
				"liria": sheet = "npc_liria"
				"brasa": sheet = "npc_brasa"
				"polilla": sheet = "npc_polilla"
				"ferro": sheet = "npc_ferro"
				"hilo": sheet = "npc_hilo"
			sprite = Art.sprite(sheet)
	add_child(sprite)
	z_index = 2 if kind == "vase" else 3
	if kind in ["bench", "npc"]:
		var glow := Sprite2D.new()
		glow.texture = Art.proto("particle.png")
		glow.modulate = Color(1.6, 1.3, 0.7, 0.45) if kind == "bench" else Color(1.0, 1.3, 1.0, 0.25)
		glow.scale = Vector2(4, 4) if kind == "bench" else Vector2(3, 5)
		glow.position = Vector2(0, -14 if kind == "bench" else -18)
		add_child(glow)
		_glow = glow
	if kind == "vase":
		room.vases.append(self)

func _process(delta: float) -> void:
	if world == null or world.paused_world:
		return
	t += delta
	match kind:
		"bench":
			Art.set_anim(sprite, "bench", "on" if lit else "off", t)
		"memory":
			pass
		"npc":
			Art.set_anim(sprite, "npc_" + id, "idle", t)
			_npc_attend(delta)

## El NPC se gira hacia Lua cuando se acerca y su luz crece: se nota que la ha visto.
const ATTEND_RANGE := 96.0

func _npc_attend(delta: float) -> void:
	var pl: Player = world.player if world != null else null
	if pl == null:
		return
	var d := pl.global_position.distance_to(global_position)
	var near := d < ATTEND_RANGE
	_att = move_toward(_att, 1.0 if near else 0.0, delta * 2.2)
	if near and sprite != null:
		sprite.flip_h = pl.global_position.x < global_position.x
	if _glow != null:
		_glow.modulate = Color(1.0, 1.3, 1.0, 0.25 + 0.3 * _att)

func can_interact() -> bool:
	return kind in ["bench", "tablet", "npc"] and not used

func interact(_pl: Player) -> void:
	match kind:
		"bench":
			lit = true
			GS.flags["bench_" + str(room.room_id)] = true
			GS.bench_room = room.room_id
			GS.bench_pos = position + Vector2(0, -8)
			GS.heal_full()
			GS.count_stat("bench_uses")
			GS.unlock("farolero")
			GS.save_game()
			Au.sfx("bench")
			world.spawn_burst(position + Vector2(0, -12), Color("#ffd479"), 18)
			world.show_toast("FAROL ENCENDIDO", "El mundo se acuerda de ti")
			world.open_bench_menu(self)
		"tablet":
			if not GS.tablets.has(id):
				GS.tablets.append(id)
				if GS.tablets.size() >= 8:
					GS.unlock("tablillas")
			Au.sfx("select")
			world.open_text(Story.tablet(id))
		"npc":
			world.talk_to(self)

func on_hit() -> void:
	if kind == "vase" and not broken:
		broken = true
		Art.set_anim(sprite, "vase", "broken", 0.0)
		sprite.modulate.a = 0.0
		GS.count_stat("vases")
		world.spawn_burst(position + Vector2(0, -6), Color("#b0a0b8"), 10)
		Au.sfx("hit", 1.4, -6.0)
		if randf() < 0.75:
			room._spawn_pickup("mota", position + Vector2(0, -8))
		queue_free()
