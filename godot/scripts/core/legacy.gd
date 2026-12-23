class_name Legacy
extends RefCounted
## Brings a player's progress over from 1.0, the Flutter app that 2.0 updates.
##
## 1.0 kept its save only online, under a sign-in without a name or password. The key to that sign-in
## is in the iPhone's keychain, where Google's library put it. An app update can still read its own
## keychain, so: the add-on hands over that entry as it is, this file finds the key in it, and
## cloud.gd uses the key to fetch the save. The old save is only ever read.

const APP := "com.mergeworks.mergeworks"
const MAX_BYTES := 4 * 1024 * 1024


## The sign-in inside Google's keychain entry: {"uid", "refresh"}, or {} when it isn't one.
## The entry is an Apple object archive: a list of objects that point at each other by number.
static func sign_in(b: PackedByteArray) -> Dictionary:
	var p: Variant = plist(b)
	if not p is Dictionary or not p.get("$objects") is Array or not p.get("$top") is Dictionary:
		return {}
	var objs: Array = p["$objects"]
	var at := func(v: Variant) -> Variant:
		if v is Dictionary and v.has("#uid"):
			var i: int = v["#uid"]
			return objs[i] if i > 0 and i < objs.size() else null
		return v
	for k: Variant in p["$top"]:
		var user: Variant = at.call(p["$top"][k])
		if not user is Dictionary or not user.has("tokenService"):
			continue
		var id: Variant = at.call(user.get("userID"))
		var ts: Variant = at.call(user.tokenService)
		var key: Variant = at.call(ts.get("refreshToken")) if ts is Dictionary else null
		if key is String and key != "":
			return {"uid": id if id is String else "", "refresh": key}
	return {}


# ------------------------------------------------------------------ Apple's binary property list
static func plist(b: PackedByteArray) -> Variant:
	var end := b.size() - 32
	if end < 9 or b.size() > MAX_BYTES or b.slice(0, 6).get_string_from_ascii() != "bplist":
		return null
	var c := {"b": b, "off": b[end + 6], "ref": b[end + 7], "n": _int(b, end + 8, 8), "table": _int(b, end + 24, 8), "end": end, "left": 200000}
	if c.off < 1 or c.off > 8 or c.ref < 1 or c.ref > 8 or c.n < 1 or c.n > 200000 or c.table < 8 or c.table + c.n * c.off > end:
		return null
	return _obj(c, _int(b, end + 16, 8), 0)


static func _int(b: PackedByteArray, at: int, size: int) -> int:
	if at < 0 or size < 1 or at + size > b.size():
		return -1
	var v := 0
	for i in size:
		v = (v << 8) | b[at + i]
	return v


static func _obj(c: Dictionary, i: int, deep: int) -> Variant:
	c.left -= 1
	if i < 0 or i >= c.n or deep > 24 or c.left < 0:
		return null
	var b: PackedByteArray = c.b
	var at := _int(b, c.table + i * c.off, c.off)
	if at < 8 or at >= c.table:
		return null
	var kind := b[at] >> 4
	var low := b[at] & 15
	match kind:
		0x0: return true if low == 9 else (false if low == 8 else null)
		0x1: return _int(b, at + 1, 1 << low) if low <= 3 else (_int(b, at + 9, 8) if low == 4 else null)
		0x2, 0x3:
			var size := 1 << low
			if size not in [4, 8] or at + size >= c.table:
				return null
			var r := b.slice(at + 1, at + 1 + size)
			r.reverse()
			return r.decode_float(0) if size == 4 else r.decode_double(0)
		0x8: return {"#uid": _int(b, at + 1, low + 1)}
	var n := low
	at += 1
	if low == 15:
		if at >= c.table or b[at] >> 4 != 1 or b[at] & 15 > 3:
			return null
		var w := 1 << (b[at] & 15)
		n = _int(b, at + 1, w)
		at += 1 + w
	if n < 0:
		return null
	match kind:
		0x4: return b.slice(at, at + n) if at + n <= c.table else null
		0x5: return b.slice(at, at + n).get_string_from_ascii() if at + n <= c.table else null
		0x6:
			if at + n * 2 > c.table:
				return null
			var r := b.slice(at, at + n * 2)
			for q in n:
				var t := r[q * 2]
				r[q * 2] = r[q * 2 + 1]
				r[q * 2 + 1] = t
			return r.get_string_from_utf16()
		0xA, 0xC:
			if at + n * c.ref > c.table:
				return null
			var o := []
			for q in n:
				o.append(_obj(c, _int(b, at + q * c.ref, c.ref), deep + 1))
			return o
		0xD:
			if at + n * 2 * c.ref > c.table:
				return null
			var o := {}
			for q in n:
				o[_obj(c, _int(b, at + q * c.ref, c.ref), deep + 1)] = _obj(c, _int(b, at + (n + q) * c.ref, c.ref), deep + 1)
			return o
	return null


# ------------------------------------------------------------------ from 1.0's records to 2.0's
static func _n(d: Dictionary, k: String, top := 1000000000, none := 0) -> int:
	var v: Variant = d.get(k)
	return clampi(int(v), 0, top) if v is int or v is float else none


## 1.0 wrote times as Google timestamps (UTC) or as plain local text.
static func _day(v: Variant) -> int:
	if not v is String or v.length() < 19:
		return 0
	var u := Time.get_unix_time_from_datetime_string(v.left(19))
	if u <= 0:
		return 0
	return Save.day_of(u) if v.ends_with("Z") else floori(u / 86400.0)


## stats: player_stats/{uid}. items: its grid_items. feats: users/{uid}/achievements. prefs: the app's own settings.
static func convert(stats: Dictionary, items: Array, feats: Array, prefs := {}) -> Dictionary:
	var o := {
		"gems": _n(stats, "gems"), "coins": _n(stats, "coins"), "merges": _n(stats, "totalMerges"), "highest": _n(stats, "highestTier", Catalog.TIERS),
		"energy": _n(stats, "energy", 100000), "max_energy": _n(stats, "maxEnergy", 9998, 100), "streak": _n(stats, "loginStreak", 100000), "last_day": _day(stats.get("lastLoginDate")),
		"wild": _n(stats, "wildcardOrbs", 9999), "bomb": _n(stats, "bombRunes", 9999), "up": _n(stats, "tierUpTokens", 9999), "auto": _n(stats, "autoSelectCount", 10),
		"season": _n(stats, "seasonLevel", 9999, 1), "season_xp": _n(stats, "seasonXp"), "mastery": _n(stats, "masteryLevel", 9999, 1), "mastery_xp": _n(stats, "masteryXp"),
		"town_coins": _n(stats, "townCoinBonusLevel", 20), "town_energy": _n(stats, "townEnergyCapLevel", 20), "shuffle_day": _day(stats.get("lastMicroShuffleAt")), "spin_day": _day(prefs.get("last_spin")),
		"patron": stats.get("adRemovalPurchased") == true, "tutorial": stats.get("hasCompletedTutorial") == true, "found": [], "feats": [], "board": [],
	}
	if stats.get("discoveredItems") is Array:
		for x: Variant in stats.discoveredItems:
			var t := str(x).trim_prefix("tier_").to_int()
			if str(x).begins_with("tier_") and t >= 1 and t <= Catalog.TIERS and not o.found.has(t):
				o.found.append(t)
	for f: Variant in feats:
		if f is Dictionary and f.get("isCompleted") == true and f.get("id") is String:
			o.feats.append(f.id)
	var cells := []
	cells.resize(Board.CELLS)
	cells.fill(Board.EMPTY)
	var any := false
	for it: Variant in items:             # two on one spot: 1.0 only ever showed the first
		if it is Dictionary and it.get("gridX") is int and it.get("gridY") is int:
			var i := Board.at(it.gridX, it.gridY)
			if i >= 0 and cells[i] == Board.EMPTY:
				cells[i] = Catalog.WILD if it.get("isWildcard") == true else clampi(_n(it, "tier"), 1, Catalog.TIERS)
				any = true
				if cells[i] > 0 and not o.found.has(cells[i]):
					o.found.append(cells[i])
	if any:
		o.board = cells
	return o


# ------------------------------------------------------------------ 1.0's settings, which are a file in the app's own space
static func settings_file() -> String:
	return OS.get_user_data_dir().get_base_dir().path_join("Library/Preferences/%s.plist" % APP) if OS.get_name() == "iOS" else ""


static func settings(file: String) -> Dictionary:
	var o := {}
	if file == "" or not FileAccess.file_exists(file):
		return o
	var p: Variant = plist(FileAccess.get_file_as_bytes(file))
	if p is Dictionary:
		for k: Variant in p:
			if k is String and k.begins_with("flutter."):
				o[k.trim_prefix("flutter.")] = p[k]
	return o


static func apply_settings(p: Dictionary, s: Dictionary) -> void:
	if p.get("music_enabled") == false:
		s.music = 0.0
	elif p.get("music_volume") is float:
		s.music = clampf(p.music_volume, 0.0, 1.0)
	if p.get("sound_enabled") == false:
		s.sfx = 0.0
	elif p.get("sfx_volume") is float:
		s.sfx = clampf(p.sfx_volume, 0.0, 1.0)
	if p.get("settings_level_up_popups_enabled") is bool:
		s.level_popups = p.settings_level_up_popups_enabled
	var a: Variant = p.get("a11y_settings")
	if a is Array:
		for pair: Array in [["larger_text", "big_text"], ["high_contrast", "contrast"], ["differentiate_without_color", "marks"], ["reduced_motion", "reduced"], ["captions_enabled", "captions"]]:
			if pair[0] in a:
				s[pair[1]] = true
