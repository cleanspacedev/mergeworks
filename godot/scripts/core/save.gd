extends Node
## Everything the player owns, kept on the phone. The phone's copy is always the one that counts:
## it is written the moment something changes, and the online copy (cloud.gd) follows when it can.
##
## Nothing is ever written before the file on the phone was read, or was seen not to exist.

signal changed                        # any number moved
signal gained(what: Dictionary, why: String)
signal leveled(level: int)
signal found_new(tier: int)
signal feat_done(id: String)
signal quest_done(id: String)

const PATH := "user://save.json"
const PREFS := "user://settings.json"

var d := {}
var s := {}
var is_new := true                    # no save was on this phone when the game started
var broken := ""                      # where an unreadable save was put aside
var now_override := 0                 # tests set the clock here
var _dirty := false
var _wait := 0.0


static func blank() -> Dictionary:
	return {
		"v": 2, "install": "%08x%08x" % [randi(), randi()], "seq": 0,
		"energy": Catalog.START.energy, "max_energy": Catalog.START.max_energy, "energy_at": 0,
		"gems": 0, "coins": 0, "merges": 0, "highest": 0, "found": [],
		"streak": 0, "last_day": 0, "tutorial": 0, "patron": false,
		"wild": 0, "bomb": 0, "up": 0, "auto": 0, "power": 0,
		"season_xp": 0, "season": 1, "mastery_xp": 0, "mastery": 1, "town_coins": 0, "town_energy": 0,
		"shuffle_day": 0, "spin_day": 0, "recipes": 0, "recipe": {}, "recipe_day": 0,
		"board": [], "quests": {}, "feats": [], "receipts": [], "legacy": "", "legacy_uid": "",
	}


const DEFAULTS := {"music": 0.6, "sfx": 0.85, "haptics": true, "level_popups": true, "big_text": false, "contrast": false, "marks": false, "reduced": false, "captions": false, "gfx": "auto", "full": false}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p: Variant = _read(PREFS)
	s = DEFAULTS.duplicate()
	if p is Dictionary:
		for k: String in p:
			if s.has(k) and (typeof(p[k]) == typeof(s[k])):
				s[k] = p[k]
	open()


func open() -> void:
	d = blank()
	is_new = true
	broken = ""
	var any := FileAccess.file_exists(PATH) or FileAccess.file_exists(PATH + ".bak")
	for p: String in [PATH, PATH + ".bak"]:
		var j: Variant = _read(p)
		if j is Dictionary and int(j.get("v", 0)) >= 2:
			d = fill(j)
			is_new = false
			break
	if is_new and any:                 # there is a save, but it can't be read: keep it for later, never write over it
		broken = "user://save.broken.%d.json" % now()
		DirAccess.rename_absolute(PATH if FileAccess.file_exists(PATH) else PATH + ".bak", broken)
	if int(d.energy_at) == 0:
		d.energy_at = now()
	tick()


static func fill(j: Dictionary) -> Dictionary:
	var o := blank()
	for k: String in j:
		var v: Variant = j[k]
		if o.has(k):
			if o[k] is int and v is float:
				v = int(v)
			if typeof(v) != typeof(o[k]):
				continue
		o[k] = v
	o.found = ints(o.found)
	o.board = ints(o.board)
	return o


static func ints(a: Array) -> Array:
	return a.map(func(x: Variant) -> int: return int(x) if x is float or x is int else 0)


static func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var j := JSON.new()
	return j.data if j.parse(f.get_as_text()) == OK else null


## Written beside the old file and swapped in, so a crash can't leave half a save.
static func _write(p: String, v: Dictionary) -> bool:
	var f := FileAccess.open(p + ".new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(v))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return false
	if FileAccess.file_exists(p):
		DirAccess.rename_absolute(p, p + ".bak")
	return DirAccess.rename_absolute(p + ".new", p) == OK


func flush() -> bool:
	_dirty = false
	d.seq = int(d.seq) + 1
	var ok := _write(PATH, d)
	if ok:
		is_new = false
		Cloud.push_later()
	return ok


func touch() -> void:
	_dirty = true
	changed.emit()


func keep_settings() -> void:
	_write(PREFS, s)


func _process(delta: float) -> void:
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		tick()
		if _dirty:
			flush()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and not d.is_empty() and _dirty:
		flush()
	if what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN] and not d.is_empty():
		tick()


# ------------------------------------------------------------------ time
func now() -> int:
	return now_override if now_override > 0 else int(Time.get_unix_time_from_system())


## Days counted on the player's own calendar.
func today() -> int:
	return day_of(now())


static func day_of(unix: int) -> int:
	return floori((unix + int(Time.get_time_zone_from_system().bias) * 60) / 86400.0)


static func week_of(day: int) -> int:
	return floori((day + 3) / 7.0)          # weeks start on Monday


func secs_to_midnight() -> int:
	return 86400 - posmod(now() + int(Time.get_time_zone_from_system().bias) * 60, 86400)


## Energy comes back while the game is open as well as while it's closed, up to the limit.
func tick() -> void:
	var t := now()
	if int(d.energy) >= int(d.max_energy) or t < int(d.energy_at):
		d.energy_at = t
	else:
		var n := (t - int(d.energy_at)) / Catalog.ENERGY_SECS
		if n > 0:
			d.energy = mini(int(d.energy) + n, int(d.max_energy))
			d.energy_at = int(d.energy_at) + n * Catalog.ENERGY_SECS
			touch()


func next_energy_in() -> int:
	return maxi(0, Catalog.ENERGY_SECS - (now() - int(d.energy_at)))


## Call when the game opens and when it comes back: streak, and the quests of a new day or week.
func check_in() -> bool:
	var t := today()
	var is_new_day := int(d.last_day) != t
	if is_new_day:
		d.streak = int(d.streak) + 1 if int(d.last_day) == t - 1 else 1
		d.last_day = t
		check_feats()
		touch()
	_quests()
	return is_new_day


# ------------------------------------------------------------------ having and spending
func level() -> int:
	return Catalog.level_for(d.found.size())


func give(what: Dictionary, why := "") -> void:
	for k: String in what:
		if k == "energy":
			d.energy = int(d.energy) + int(what[k])       # packs and prizes count in full, even above the limit
		else:
			d[k] = int(d.get(k, 0)) + int(what[k])
	touch()
	gained.emit(what, why)


func spend(k: String, n: int) -> bool:
	if int(d[k]) < n:
		return false
	if k == "energy" and int(d.energy) >= int(d.max_energy) and int(d.energy) - n < int(d.max_energy):
		d.energy_at = now()                                # the five minutes start when you drop below the limit, not at every merge
	d[k] = int(d[k]) - n
	touch()
	return true


func discover(t: int) -> void:
	if t > 0 and not d.found.has(t):
		var before := level()
		d.found.append(t)
		progress("found", 1)
		found_new.emit(t)
		if level() > before:
			leveled.emit(level())
	if t > int(d.highest):
		d.highest = t
	touch()


## Book-keeping for one merge on the main table.
func merged(tier: int, count: int) -> Dictionary:
	d.merges = int(d.merges) + 1
	var c := Catalog.merge_coins(tier, count, d.mastery, d.town_coins)
	d.coins = int(d.coins) + c
	add_mastery(Catalog.merge_mastery(tier, count))
	var up := add_season(Catalog.merge_season(tier, count))
	progress("merges", 1)
	progress("tier", tier)
	if count >= 5:
		progress("big", 1)
	discover(tier)
	check_feats()
	touch()
	return {"coins": c, "season": up}


func add_mastery(n: int) -> void:
	d.mastery_xp = int(d.mastery_xp) + n
	while int(d.mastery_xp) >= Catalog.mastery_need(d.mastery):
		d.mastery_xp = int(d.mastery_xp) - Catalog.mastery_need(d.mastery)
		d.mastery = int(d.mastery) + 1
		if int(d.mastery) % 3 == 0:
			d.max_energy = int(d.max_energy) + 5


func add_season(n: int) -> int:
	var before := int(d.season)
	d.season_xp = int(d.season_xp) + n
	while int(d.season_xp) >= Catalog.season_need(d.season):
		d.season_xp = int(d.season_xp) - Catalog.season_need(d.season)
		d.season = int(d.season) + 1
		d.coins = int(d.coins) + Catalog.season_coins(d.season) + (120 if int(d.season) % 10 == 0 else 0)
		if int(d.season) % 5 == 0:
			d.gems = int(d.gems) + 10
	return int(d.season) - before


func buy_town(kind: String) -> bool:
	var k := "town_coins" if kind == "coins" else "town_energy"
	if int(d[k]) >= 20 or not spend("coins", Catalog.town_cost(kind, int(d[k]) + 1)):
		return false
	d[k] = int(d[k]) + 1
	if kind == "energy":
		d.max_energy = int(d.max_energy) + 10
	touch()
	return true


func buy_special(id: String) -> bool:
	for x in Catalog.SPECIALS:
		if x.id == id:
			if level() < int(x.level) or (id == "auto" and int(d.auto) >= 10) or not spend("gems", x.gems):
				return false
			match id:
				"wild", "bomb", "up": d[id] = int(d[id]) + 1
				"power": d.power = int(d.power) + 3
				"warp": give({"energy": 100}, "warp")
				"auto": d.auto = 3 if int(d.auto) == 0 else mini(int(d.auto) + 1, 10)
				"booster":
					d.max_energy = int(d.max_energy) + 50
					give({"energy": 50}, "booster")
			flush()
			changed.emit()
			return true
	return false


# ------------------------------------------------------------------ quests: what you do today and this week, from zero
func _quests() -> void:
	var t := today()
	var w := week_of(t)
	var q: Dictionary = d.quests
	if int(q.get("day", -1)) != t:
		_pay_out("daily")
		q.day = t
		q.daily = [_quest("merges", 20, 15, 45), _quest("tier", clampi(int(d.highest) - 1, 7, 67), 25, 60), _quest("found", 3, 20, 50) if d.found.size() <= Catalog.TIERS - 3 else _quest("big", 4, 20, 50)]
		touch()
	if int(q.get("week", -1)) != w:
		_pay_out("weekly")
		q.week = w
		q.weekly = [_quest("merges", 120, 90, 260), _quest("tier", clampi(int(d.highest) + 2, 12, 68), 120, 320), _quest("found", 10, 110, 290) if d.found.size() <= Catalog.TIERS - 10 else _quest("big", 20, 110, 290)]
		touch()


static func _quest(kind: String, n: int, gems: int, coins: int) -> Dictionary:
	return {"kind": kind, "need": n, "at": 0, "gems": gems, "coins": coins, "paid": false}


func _pay_out(which: String) -> void:           # finished but not collected before midnight: it's yours anyway
	for x: Dictionary in d.quests.get(which, []):
		if int(x.at) >= int(x.need) and not x.paid:
			x.paid = true
			give({"gems": int(x.gems), "coins": int(x.coins)}, "quest")


func progress(kind: String, n: int) -> void:
	_quests()
	for which: String in ["daily", "weekly"]:
		for x: Dictionary in d.quests.get(which, []):
			if x.kind == kind and int(x.at) < int(x.need):
				x.at = mini(maxi(int(x.at), n) if kind == "tier" else int(x.at) + n, int(x.need))
				if int(x.at) >= int(x.need):
					quest_done.emit(which)


func collect(which: String, i: int) -> bool:
	var x: Dictionary = d.quests[which][i]
	if x.paid or int(x.at) < int(x.need):
		return false
	x.paid = true
	give({"gems": int(x.gems), "coins": int(x.coins)}, "quest")
	flush()
	return true


func waiting() -> int:
	var n := 0
	for which: String in ["daily", "weekly"]:
		for x: Dictionary in d.quests.get(which, []):
			n += 1 if int(x.at) >= int(x.need) and not x.paid else 0
	return n


static func quest_text(x: Dictionary) -> String:
	match x.kind:
		"merges": return "Make %d merges" % int(x.need)
		"tier": return "Make a tier %d relic: %s" % [int(x.need), Catalog.relic(int(x.need))]
		"found": return "Find %d new relics" % int(x.need)
	return "Merge 5 or more at once, %d times" % int(x.need)


func feat_value(kind: String) -> int:
	return d.found.size() if kind == "found" else int(d[kind])


func check_feats() -> void:
	for f in Catalog.FEATS:
		if not d.feats.has(f[0]) and feat_value(f[3]) >= int(f[4]):
			d.feats.append(f[0])
			d.gems = int(d.gems) + int(f[5])
			feat_done.emit(f[0])


# ------------------------------------------------------------------ the spin and the recipe
func spin_free() -> bool:
	return int(d.spin_day) != today()


## Which slice, or -1 when it can't be paid. The prize is saved before the wheel starts to turn.
func spin(roll := -1.0) -> int:
	if spin_free():
		d.spin_day = today()
	elif not Catalog.paid_spins() or not spend("gems", Catalog.SPIN_GEMS):
		return -1
	var r := (randf() if roll < 0.0 else roll) * 100.0
	var i := 0
	while i < Catalog.SPIN.size() - 1 and r >= float(Catalog.SPIN[i].odds):
		r -= float(Catalog.SPIN[i].odds)
		i += 1
	var prize := Catalog.SPIN[i].duplicate()
	prize.erase("odds")
	for k: String in prize:
		d[k] = int(d[k]) + int(prize[k])
	flush()
	return i


func recipe_won(day: int) -> bool:
	if int(d.recipe_day) == day:
		return false
	d.recipe_day = day
	d.recipes = int(d.recipes) + 1
	give({"gems": 25, "coins": 100}, "recipe")
	check_feats()
	flush()
	return true


## Starts over. Things bought with money stay: gems, tools, the higher energy limit, the gold rim.
func reset() -> void:
	var o := blank()
	for k: String in ["install", "seq", "gems", "wild", "bomb", "up", "auto", "power", "patron", "receipts", "legacy", "legacy_uid", "tutorial", "spin_day", "recipe_day", "max_energy", "feats"]:
		o[k] = d[k]
	o.quests = d.quests
	o.energy_at = now()
	o.reset_at = now()
	d = o
	flush()
	changed.emit()


# ------------------------------------------------------------------ joining another copy
## Puts a 1.0 save under what was already played in 2.0. `o` comes from Legacy.convert.
func absorb_legacy(o: Dictionary, uid: String) -> void:
	var b := blank()
	for k: String in ["gems", "coins", "merges", "wild", "bomb", "up", "power"]:
		d[k] = int(d[k]) + int(o.get(k, 0))
	for k: String in ["highest", "auto", "town_coins", "town_energy", "max_energy"]:
		d[k] = maxi(int(d[k]), int(o.get(k, 0)))
	d.energy = maxi(int(d.energy), mini(int(o.get("energy", 0)), int(d.max_energy)))
	d.patron = d.patron or bool(o.get("patron", false))
	for t: int in o.get("found", []):
		if not d.found.has(t):
			d.found.append(t)
	for k: String in ["season", "mastery"]:
		if int(o.get(k, 1)) > int(d[k]):
			d[k] = int(o[k])
			d[k + "_xp"] = int(o.get(k + "_xp", 0))
	for f: String in o.get("feats", []):
		if not d.feats.has(f):
			d.feats.append(f)
	if int(o.get("last_day", 0)) >= today() - 1 and int(o.streak) >= int(d.streak):
		d.streak = int(o.streak) + (1 if int(o.last_day) == today() - 1 else 0)
	d.spin_day = maxi(int(d.spin_day), int(o.get("spin_day", 0)))
	d.shuffle_day = maxi(int(d.shuffle_day), int(o.get("shuffle_day", 0)))
	if o.get("tutorial", false):
		d.tutorial = 99
	if (o.get("board", []) as Array).size() == Board.CELLS:
		d.board = o.board
	d.legacy = "done"
	d.legacy_uid = uid
	d.quests = {}
	_quests()
	flush()
	changed.emit()


## Joins 2.0's own online copy with this phone's. True when the online one was taken in.
func absorb_cloud(o: Dictionary) -> bool:
	if o.get("install", "") == d.install or int(o.get("v", 0)) < 2:
		return false
	var c := fill(o)
	var mine := d
	var base := c if int(c.merges) >= int(mine.merges) else mine
	var other := mine if base == c else c
	var j: Dictionary = base.duplicate(true)
	if int(mine.merges) > 5:                      # both were really played: never lose what was bought on either
		for k: String in ["gems", "wild", "bomb", "up", "auto", "power", "max_energy", "coins"]:
			j[k] = maxi(int(base[k]), int(other[k]))
	j.patron = base.patron or other.patron
	for t: int in other.found:
		if not j.found.has(t):
			j.found.append(t)
	for k: String in ["feats", "receipts"]:
		for f: Variant in other[k]:
			if not j[k].has(f):
				j[k].append(f)
	j.highest = maxi(int(base.highest), int(other.highest))
	j.install = mine.install
	j.legacy = "done" if "done" in [base.legacy, other.legacy] else base.legacy
	d = j
	flush()
	changed.emit()
	return true
