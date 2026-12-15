extends Node
## Звук и музыка. Sfx.play("gun"), Sfx.music("music_flight"), Sfx.engine(...)
## Звуки лежат в audio/*.wav (их генерирует tools/gen_audio.py).

const NAMES = ["gun", "cannon", "rocket", "explosion", "hit", "hurt", "lock", "reload", "click", "buy",
	"error", "step", "alarm", "falling", "slowmo", "voice_0", "voice_1", "voice_2", "voice_3", "voice_4",
	"engine_prop", "engine_jet", "music_hangar", "music_flight", "music_room"]

var streams = {}
var pool = []
var pool_i = 0
var music_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer
var current_music = ""
var last_play = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var path = "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			streams[n] = load(path)
	for i in 16:
		var p = AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	music_player.finished.connect(func(): music_player.play())
	engine_player = AudioStreamPlayer.new()
	add_child(engine_player)
	engine_player.finished.connect(func(): engine_player.play())
	apply_volume()


func apply_volume() -> void:
	var mv = float(Save.data.get("music_vol", 0.6))
	var sv = float(Save.data.get("sfx_vol", 0.8))
	music_player.volume_db = linear_to_db(max(0.001, mv)) - 6.0
	for p in pool:
		p.volume_db = linear_to_db(max(0.001, sv))
	engine_player.volume_db = linear_to_db(max(0.001, sv)) - 10.0


## Сыграть звук. min_gap — не чаще, чем раз в столько секунд (для пулемётов).
func play(name: String, volume: float = 1.0, pitch: float = 1.0, rand_pitch: float = 0.06, min_gap: float = 0.0) -> void:
	if not streams.has(name) or volume <= 0.01:
		return
	var now = Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(last_play.get(name, -10.0)) < min_gap:
		return
	last_play[name] = now
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = streams[name]
	p.pitch_scale = max(0.05, pitch * (1.0 + randf_range(-rand_pitch, rand_pitch)))
	var sv = float(Save.data.get("sfx_vol", 0.8))
	p.volume_db = linear_to_db(max(0.001, sv * volume))
	p.play()


## Звук в мире: тише с расстоянием от камеры.
func play_at(name: String, pos: Vector3, volume: float = 1.0, min_gap: float = 0.0) -> void:
	var cam = get_viewport().get_camera_3d()
	var v = volume
	if cam:
		var d = cam.global_position.distance_to(pos)
		v *= clamp(1.0 - d / 1200.0, 0.0, 1.0)
	play(name, v, 1.0, 0.08, min_gap)


func music(name: String) -> void:
	if name == current_music:
		return
	current_music = name
	if name == "" or not streams.has(name):
		music_player.stop()
		return
	music_player.stream = streams[name]
	music_player.play()


## Звук мотора. kind: "prop" / "jet" / "" (выключить). rate 0..1 — обороты.
func engine(kind: String, rate: float = 0.5) -> void:
	if kind == "":
		engine_player.stop()
		return
	var n = "engine_jet" if kind == "jet" else "engine_prop"
	if not streams.has(n):
		return
	if engine_player.stream != streams[n]:
		engine_player.stream = streams[n]
		engine_player.play()
	elif not engine_player.playing:
		engine_player.play()
	engine_player.pitch_scale = 0.7 + rate * 0.8
	var sv = float(Save.data.get("sfx_vol", 0.8))
	engine_player.volume_db = linear_to_db(max(0.001, sv * (0.35 + rate * 0.4)))


## «Голос» NPC — короткий слог; pitch задаёт характер голоса.
func voice(pitch: float) -> void:
	play("voice_%d" % randi_range(0, 4), 0.7, pitch, 0.12)
