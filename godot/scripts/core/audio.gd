extends Node
## Music and sounds. The recordings are 1.0's own.

const SFX := {"pick": "selectitem", "merge1": "merge1", "merge2": "merge2", "merge3": "merge3", "bomb": "bomb", "use": "abilityuse", "buy": "boughtfromshop", "level": "levelup"}
const WORDS := {"merge1": "Merge", "merge2": "Big merge", "merge3": "Huge merge", "bomb": "Explosion", "use": "Magic hum", "buy": "Coins", "level": "Level up fanfare"}

signal caption(text: String)

var _p: Array[AudioStreamPlayer] = []
var _i := 0
var _music: AudioStreamPlayer
var _s := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Music", "Sfx"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for k: String in SFX:
		_s[k] = load("res://assets/audio/%s.wav" % SFX[k])
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_p.append(p)
	_music = AudioStreamPlayer.new()
	var m: AudioStreamOggVorbis = load("res://assets/audio/music.ogg")
	m.loop = true
	_music.stream = m
	_music.bus = "Music"
	add_child(_music)
	apply()


func apply() -> void:
	for k: Array in [["Music", "music", 0.55], ["Sfx", "sfx", 1.0]]:
		var v := float(Save.s[k[1]]) * float(k[2])
		var b := AudioServer.get_bus_index(k[0])
		AudioServer.set_bus_mute(b, v < 0.01)
		AudioServer.set_bus_volume_linear(b, maxf(v, 0.001))
	if float(Save.s.music) > 0.01 and not _music.playing:
		_music.play()
	elif float(Save.s.music) <= 0.01:
		_music.stop()


func play(k: String, pitch := 1.0, db := 0.0) -> void:
	var p := _p[_i]
	_i = (_i + 1) % _p.size()
	p.stream = _s[k]
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()
	if WORDS.has(k):
		caption.emit(WORDS[k])


## Higher relics ring higher, bigger merges louder.
func merge(tier: int, n: int) -> void:
	play("merge1" if n < 5 else ("merge2" if n < 7 else "merge3"), pow(2.0, [0, 2, 4, 7, 9, 12, 14, 16][tier % 8] / 12.0) * 0.85, minf(n - 3.0, 4.0))


func pick(n: int) -> void:
	play("pick", 1.0 + 0.09 * mini(n, 9), -4.0)
