extends Node
## Musica con fundido y banco de efectos de sonido.

const MUSIC_DIR := "res://assets/audio/"
const SFX_DIR := "res://assets/audio/"

var _music: Array[AudioStreamPlayer] = []
var _active := 0
var _current := ""
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_idx := 0
var _cache: Dictionary = {}
var _amb: Array[AudioStreamPlayer] = []   # cama de ambiente, dos reproductores para fundir
var _amb_active := 0
var _amb_current := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -60.0
		add_child(p)
		_music.append(p)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.bus = "Master"
		a.volume_db = -60.0
		add_child(a)
		_amb.append(a)
	for i in 14:
		var s := AudioStreamPlayer.new()
		s.bus = "Master"
		add_child(s)
		_sfx.append(s)
	GS.load_options()
	_apply_volume()

func _apply_volume() -> void:
	for p in _music:
		p.volume_db = linear_to_db(maxf(0.0001, float(GS.options.get("music", 0.8)))) if p.playing else -60.0

func stream(path: String, loop := false) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStreamWAV = load(path)
	if s and loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	_cache[path] = s
	return s

func play_music(name: String, fade := 1.2) -> void:
	if name == _current:
		return
	_current = name
	# cambiar de musica apaga el ambiente: el titulo o un jefe no deben sonar con el viento de la sala
	if _amb_current != "":
		play_ambience("", fade)
	var target_vol := linear_to_db(maxf(0.0001, float(GS.options.get("music", 0.8)))) - 4.0
	var old := _music[_active]
	var newp := _music[1 - _active]
	_active = 1 - _active
	newp.stream = stream(MUSIC_DIR + name + ".wav", true)
	newp.volume_db = -60.0
	newp.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(newp, "volume_db", target_vol, fade)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade * 0.8)
	tw.chain().tween_callback(old.stop)

## Cama de ambiente en bucle (viento, agua, brasas). Va bajo la musica.
## name "" la apaga. Se funde con la anterior.
func play_ambience(name: String, fade := 2.0) -> void:
	if name == _amb_current:
		return
	_amb_current = name
	var old := _amb[_amb_active]
	if name == "":
		var tw0 := create_tween()
		tw0.tween_property(old, "volume_db", -60.0, fade)
		tw0.tween_callback(old.stop)
		return
	var target_vol := linear_to_db(maxf(0.0001, float(GS.options.get("sfx", 0.9)))) - 6.0
	_amb_active = 1 - _amb_active
	var newp := _amb[_amb_active]
	newp.stream = stream(MUSIC_DIR + name + ".wav", true)
	newp.volume_db = -60.0
	newp.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(newp, "volume_db", target_vol, fade)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade * 0.8)
	tw.chain().tween_callback(old.stop)

func current_ambience() -> String:
	return _amb_current

func current_music() -> String:
	return _current

func stop_music(fade := 0.8) -> void:
	_current = ""
	var p := _music[_active]
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -60.0, fade)
	tw.tween_callback(p.stop)

## minor: sonidos de detalle (gotas, voces, hojas). Si no hay canal libre se saltan,
## en vez de cortar un sonido importante (salto, golpe, recuerdo).
func sfx(name: String, pitch := 1.0, vol_db := 0.0, minor := false) -> void:
	var s := stream(SFX_DIR + "sfx_" + name + ".wav", false)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for c in _sfx:
		if not c.playing:
			p = c
			break
	if p == null:
		if minor:
			return
		p = _sfx[_sfx_idx]
		_sfx_idx = (_sfx_idx + 1) % _sfx.size()
	p.stream = s
	p.pitch_scale = pitch
	var base := linear_to_db(maxf(0.0001, float(GS.options.get("sfx", 0.9))))
	p.volume_db = base + vol_db
	p.play()

func set_music_volume(v: float) -> void:
	GS.options["music"] = v
	var p := _music[_active]
	if p.playing:
		p.volume_db = linear_to_db(maxf(0.0001, v)) - 4.0
	GS.save_options()

func set_sfx_volume(v: float) -> void:
	GS.options["sfx"] = v
	GS.save_options()
