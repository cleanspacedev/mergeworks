extends Node
## The online copy, in the Firebase project 1.0 uses. It's a backup: the game never waits for it.
##
## 1.0's records are never changed. 2.0 keeps its whole save in one new field, `v2`, in the player's
## own record, and every write names that field only. And nothing is written until the record was
## read, or was seen not to exist, so a slow line can't put an empty save over a full one.

signal state_changed(state: String)

const AUTH := "https://identitytoolkit.googleapis.com/v1/"
const TOKEN := "https://securetoken.googleapis.com/v1/token"
const STORE := "https://firestore.googleapis.com/v1/"
const ACCOUNT := "user://account.json"

## off, looking, bringing (old progress is on its way), waiting (no connection, will try again),
## ready, lost (the old sign-in no longer works), unsure (the keychain didn't answer)
var state := "off"
var enabled := false
var uid := ""
var base := ""                         # tests point this at a stand-in server
var keychain_answer := {}              # and put the keychain's answer here
var prefs_file := ""
var retry_secs := 20.0
var _cfg := {}
var _tok := ""
var _refresh := ""
var _until := 0
var _read_ok := false                  # the record was read: writing is allowed
var _busy := false
var _push := -1.0
var _again := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# iPhone only. Test builds on a computer never touch the live data. On Android the key to an online
	# copy would live and die with the phone's save, so it could never bring one back: Android's own
	# backup does that instead (tools/android/prepare.py), and the game sends nothing.
	enabled = OS.get_name() == "iOS"
	if FileAccess.file_exists("res://config/firebase.json"):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://config/firebase.json"))
	prefs_file = Legacy.settings_file()


func start() -> void:
	if not enabled or _busy:
		return
	_busy = true
	await _start()
	_busy = false


func _set_state(s: String) -> void:
	if s in ["waiting", "unsure"]:
		_again = retry_secs
	if s != state:
		state = s
		state_changed.emit(s)


func _process(delta: float) -> void:
	if _again > 0.0:
		_again -= delta
		if _again <= 0.0:
			start()
	if _push > 0.0:
		_push -= delta
		if _push <= 0.0:
			push()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _push > 0.0:
		_push = -1.0
		push()


func push_later() -> void:
	if enabled and _read_ok and _push <= 0.0:
		_push = 15.0


# ------------------------------------------------------------------ signing in
func _start() -> void:
	if _refresh == "":
		_set_state("looking")
		var a: Variant = Save._read(ACCOUNT)
		if a is Dictionary and str(a.get("refresh", "")) != "":
			_refresh = a.refresh
		else:
			var k := keychain_answer if not keychain_answer.is_empty() else await Apple.ask("keychain", {}, "keychain", 6.0)
			if k.is_empty() or int(k.get("status", -1)) != 0:
				_set_state("unsure")           # locked, or no answer: never take that for "no old player here"
				return
			var bad := false
			for it: Dictionary in k.get("items", []):
				var raw := Marshalls.base64_to_raw(it.get("data", ""))
				if it.get("service", "") == "mergeworks2":
					_refresh = raw.get_string_from_utf8()
					break
				if str(it.get("account", "")).ends_with("_firebase_user"):
					var s := Legacy.sign_in(raw)
					if s.is_empty():
						bad = true
					elif it.get("service", "") == "firebase_auth_" + _cfg.appId or _refresh == "":
						_refresh = s.refresh
			if _refresh == "" and bad:
				_set_state("unsure")
				return
	if _refresh != "":
		match await _renew():
			"offline":
				_set_state("waiting")
				return
			"gone":
				_refresh = ""
				if Save.d.legacy == "":
					Save.d.legacy = "lost"
					Save.flush()
	if _refresh == "":
		var r := await _http(AUTH + "accounts:signUp?key=" + _cfg.apiKey, HTTPClient.METHOD_POST, {"returnSecureToken": true}, false)
		if r.code != 200:
			_set_state("waiting")
			return
		_accept(r.json.localId, r.json.idToken, r.json.refreshToken, int(r.json.expiresIn))
	await _fetch()


func _accept(id: String, tok: String, ref: String, secs: int) -> void:
	uid = id
	_tok = tok
	_until = Time.get_ticks_msec() + (secs - 120) * 1000
	if ref != _refresh or not FileAccess.file_exists(ACCOUNT):
		_refresh = ref
		Save._write(ACCOUNT, {"refresh": ref})
		Apple.send("keychain_set", {"service": "mergeworks2", "account": "player", "data": Marshalls.raw_to_base64(ref.to_utf8_buffer())})


func _renew() -> String:
	var r := await _http(TOKEN + "?key=" + _cfg.apiKey, HTTPClient.METHOD_POST, "grant_type=refresh_token&refresh_token=" + _refresh.uri_encode(), false, true)
	if r.code == 200 and r.json is Dictionary and r.json.has("id_token"):
		_accept(r.json.user_id, r.json.id_token, r.json.refresh_token, int(r.json.expires_in))
		return "ok"
	var why := str(r.json.error.get("message", "")) if r.json is Dictionary and r.json.get("error") is Dictionary else ""
	for x: String in ["TOKEN_EXPIRED", "USER_DISABLED", "USER_NOT_FOUND", "INVALID_REFRESH_TOKEN"]:
		if why.begins_with(x):
			return "gone"
	return "offline"


# ------------------------------------------------------------------ reading first
func _fetch() -> void:
	var r := await _http(_doc("player_stats/" + uid))
	if r.code != 200 and r.code != 404:
		_set_state("waiting")
		return
	var f := fields(r.json) if r.code == 200 else {}
	var v2: Variant = JSON.parse_string(str(f.v2)) if f.has("v2") else null
	if v2 is Dictionary:
		Save.absorb_cloud(v2)
	if Save.d.legacy != "done" and (f.has("totalMerges") or f.has("discoveredItems")):
		_set_state("bringing")
		var items := await _list("player_stats/%s/grid_items" % uid)
		var feats := await _list("users/%s/achievements" % uid)
		if items.is_empty() or feats.is_empty():      # each comes back as [list], so empty means it failed
			_set_state("waiting")
			return
		if (items[0] as Array).is_empty():            # the first weeks of 1.0 kept the table somewhere else
			var old := await _query({"from": [{"collectionId": "grid_items"}], "where": {"fieldFilter": {"field": {"fieldPath": "user_id"}, "op": "EQUAL", "value": {"stringValue": uid}}}})
			if not old.is_empty():
				items = old
		var prefs := Legacy.settings(prefs_file)
		Save.absorb_legacy(Legacy.convert(f, items[0], feats[0], prefs), uid)
	_read_ok = true
	_set_state("ready")
	push()


func _list(path: String) -> Array:
	var out := []
	var page := ""
	for i in 20:
		var r := await _http(_doc(path) + "?pageSize=300" + ("&pageToken=" + page.uri_encode() if page != "" else ""))
		if r.code != 200 or not r.json is Dictionary:
			return []
		for d: Dictionary in r.json.get("documents", []):
			var x := fields(d)
			if not x.has("id"):
				x.id = str(d.name).get_file()
			out.append(x)
		page = r.json.get("nextPageToken", "")
		if page == "":
			break
	return [out]


func _query(q: Dictionary) -> Array:
	var r := await _http(_doc("").trim_suffix("/") + ":runQuery", HTTPClient.METHOD_POST, {"structuredQuery": q})
	if r.code != 200 or not r.json is Array:
		return []
	var out := []
	for e: Dictionary in r.json:
		if e.has("document"):
			out.append(fields(e.document))
	return [out]


# ------------------------------------------------------------------ then writing
func push() -> bool:
	if not enabled or not _read_ok or uid == "":
		return false
	if Time.get_ticks_msec() > _until and await _renew() != "ok":
		return false
	var body := {"fields": {"v2": {"stringValue": JSON.stringify(Save.d)}, "v2At": {"timestampValue": Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system())) + "Z"}}}
	var r := await _http(_doc("player_stats/" + uid) + "?updateMask.fieldPaths=v2&updateMask.fieldPaths=v2At", HTTPClient.METHOD_PATCH, body)
	return r.code == 200


# ------------------------------------------------------------------ plumbing
func _doc(path: String) -> String:
	return STORE + "projects/%s/databases/(default)/documents/%s" % [_cfg.projectId, path]


func _http(url: String, method := HTTPClient.METHOD_GET, body: Variant = null, auth := true, form := false) -> Dictionary:
	if base != "":
		url = base + "/" + url.trim_prefix("https://")
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	var hd := PackedStringArray(["Content-Type: " + ("application/x-www-form-urlencoded" if form else "application/json"), "X-Ios-Bundle-Identifier: " + _cfg.bundle])
	if auth and _tok != "":
		hd.append("Authorization: Bearer " + _tok)
	if h.request(url, hd, method, "" if body == null else (body if form else JSON.stringify(body))) != OK:
		h.queue_free()
		return {"code": 0, "json": null}
	var r: Array = await h.request_completed
	h.queue_free()
	var t := (r[3] as PackedByteArray).get_string_from_utf8()
	return {"code": int(r[1]) if int(r[0]) == HTTPRequest.RESULT_SUCCESS else 0, "json": JSON.parse_string(t) if t != "" else null}


static func dec(v: Dictionary) -> Variant:
	for k: String in v:
		match k:
			"integerValue": return int(v[k])
			"doubleValue": return float(v[k])
			"booleanValue", "stringValue", "timestampValue": return v[k]
			"arrayValue": return (v[k].get("values", []) as Array).map(func(x: Dictionary) -> Variant: return dec(x))
			"mapValue": return fields(v[k])
	return null


static func fields(d: Dictionary) -> Dictionary:
	var o := {}
	for k: String in d.get("fields", {}):
		o[k] = dec(d.fields[k])
	return o
