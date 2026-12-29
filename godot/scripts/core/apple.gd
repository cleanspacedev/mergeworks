extends Node
## The way to the phone's own services. On iPhone the add-on in native/ answers: the App Store, Game
## Center, the keychain and the finer taps. On Android native/android/ does: Google Play buying and the
## taps. Anywhere else nothing answers, and the game carries on.
## Messages go both ways as JSON.

signal event(e: Dictionary)

var _n: Object = null
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ClassDB.class_exists("MWApple"):
		_n = ClassDB.instantiate("MWApple")
	elif Engine.has_singleton("MWAndroid"):
		_n = Engine.get_singleton("MWAndroid")


func here() -> bool:
	return _n != null


## Game Center. Android has no scoreboards yet: they need a Play Games project first.
func games() -> bool:
	return _n != null and OS.get_name() != "Android"


func send(what: String, more := {}) -> void:
	if _n:
		more["do"] = what
		_n.call("send", JSON.stringify(more))


func _process(delta: float) -> void:
	if _n == null:
		return
	_t += delta
	if _t < 0.05:
		return
	_t = 0.0
	for i in 32:
		var m: String = _n.call("poll")
		if m == "":
			return
		var e: Variant = JSON.parse_string(m)
		if e is Dictionary:
			event.emit(e)


## One answer to one question, or {} after a while.
func ask(what: String, more: Dictionary, answer: String, secs := 5.0) -> Dictionary:
	if _n == null:
		return {}
	var got: Array[Dictionary] = []
	var f := func(e: Dictionary) -> void:
		if e.get("ev", "") == answer:
			got.append(e)
	event.connect(f)
	send(what, more)
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while got.is_empty() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	event.disconnect(f)
	return got[0] if not got.is_empty() else {}


func tap(kind := "light") -> void:
	if not Save.s.get("haptics", true):
		return
	if _n:
		send("haptic", {"kind": kind})
	elif OS.has_feature("mobile"):
		Input.vibrate_handheld({"light": 12, "medium": 22, "heavy": 38}.get(kind, 12))


# ------------------------------------------------------------------ Game Center
func start_games() -> void:
	if games():
		send("gc_auth")


func report() -> void:
	if not games():
		return
	var d: Dictionary = Save.d
	for k: String in Catalog.BOARDS:
		send("gc_score", {"id": Catalog.BOARDS[k], "value": Save.level() if k == "level" else int(d[k])})
	for f: Array in [["first", int(d.merges) >= 1], ["tier5", int(d.highest) >= 5], ["tier10", int(d.highest) >= 10], ["tier15", int(d.highest) >= 15], ["level5", Save.level() >= 5], ["level10", Save.level() >= 10]]:
		if f[1]:
			send("gc_feat", {"id": Catalog.GC_FEATS[f[0]]})


func show_games() -> void:
	send("gc_show")
