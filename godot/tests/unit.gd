extends Node
## Checks without pictures:  godot --headless --path . res://tests/unit.tscn -- [rules] [save] [cloud] [store]
var bad := 0
var n := 0
func ok(c: bool, what: String) -> void:
	n += 1
	if not c: bad += 1; print("  FAILED: ", what)
func _ready() -> void:
	var want := OS.get_cmdline_user_args()
	for t: String in ["rules", "save", "cloud", "store"]:
		if want.is_empty() or t in want: print(t); await call(t)
	print("%d checks, %d failed" % [n, bad]); get_tree().quit(1 if bad else 0)

# ---------------------------------------------------------------- the rules of the table
func rules() -> void:
	var b := Board.new(); b.cell.fill(-1)
	for c in [0, 1, 7, 8, 14]: b.cell[c] = 4
	ok(b.group(0).size() == 5, "a group follows corners too")
	ok(b.result(PackedInt32Array([0, 1, 7])) == 5 and b.result(PackedInt32Array([0, 1, 7, 8])) == 5 and b.result(b.group(0)) == 6, "3 and 4 give one tier, 5 gives two")
	ok(b.result(PackedInt32Array([0, 1])) == 0 and b.result(PackedInt32Array([0, 1]), true) == 5, "two only with a pair charge")
	b.cell[2] = 0; ok(b.group(0).has(2) and b.result(PackedInt32Array([0, 1, 2])) == 5, "wildcards join")
	b.cell.fill(-1); for c in [0, 1, 2]: b.cell[c] = 68
	ok(b.result(PackedInt32Array([0, 1, 2])) == 0, "the last relic stays"); for c in 9: b.cell[c] = 67
	ok(b.result(b.group(0)) == 68, "never beyond the last")
	ok(Catalog.level_for(1) == 1 and Catalog.level_for(3) == 2 and Catalog.level_for(8) == 4 and Catalog.level_for(9) == 5 and Catalog.level_for(13) == 6 and Catalog.level_top(7) == 23, "levels as in 1.0")
	# whole games: never stuck, never full, 200 players from their first merge to the last relic or 1500 merges
	var stuck := 0; var full := 0; var most := 0; var slow := 0; var merges := 0; var at20 := []
	for g in 200:
		b = Board.new(); b.rng.seed = 100 + g; b.start(); var found := {}; var m := 0
		for t in b.cell: if t > 0: found[t] = true
		while m < 1500 and not found.has(68):
			b.level = Catalog.level_for(found.size()); var opts: Array[PackedInt32Array] = []
			for i in range(b.rng.randi() % 5, 36, 5):
				if b.cell[i] > 0 and b.cell[i] < 68: var x := b.group(i); if x.size() >= 3: opts.append(x)
			var pick := opts[b.rng.randi() % opts.size()] if not opts.is_empty() else b.best_group()
			if pick.size() < 3: stuck += 1; break
			var t0 := Time.get_ticks_usec(); if g % 3 == 0: pick = pick.slice(0, 3)
			var t := b.merge(pick, pick[pick.size() - 1]); ok(t > 0, "merge allowed") if t == 0 else null; found[t] = true
			b.level = Catalog.level_for(found.size()); b.refill(pick[pick.size() - 1]); slow = maxi(slow, Time.get_ticks_usec() - t0); m += 1; merges += 1
			for c in b.fresh: if b.cell[c] > 0: found[b.cell[c]] = true
			if b.empties().size() < 2: full += 1
			if m == 100: at20.append(b.highest())
		most = maxi(most, found.size())
	at20.sort(); print("  %d merges in 200 games, stuck %d, full %d, slowest %d us; best relic after 100 merges: %d to %d, middle %d; most found %d" % [merges, stuck, full, slow, at20[0], at20[-1], at20[at20.size() / 2], most])
	ok(stuck == 0, "a merge is always there"); ok(full == 0, "always room to move")
	# the full table that crashed 1.0
	b = Board.new(); b.level = 9
	for i in 36: b.cell[i] = [30, 33, 36, 39][(i % 2) + 2 * ((i / 6) % 2)] + (i * 7) % 3
	b.refill(0); b.summon(4); ok(b.best_group().size() >= 3, "a full table gets a merge")
	for k in 40: b = Board.new(); b.start(); b.shuffle(); ok(b.best_group().size() >= 3 and b.count() >= 18, "shuffling keeps a merge")
	# recipes: a year of them, each winnable by the way the helper plays, and the same every time
	var lim := []
	for d in range(20800, 21165):
		var r := Recipe.today(d); lim.append(r.limit); var again := Recipe.today(d); ok(again.board.cell == r.board.cell and again.limit == r.limit, "same recipe for everyone")
		var c := Recipe.unpack(JSON.parse_string(JSON.stringify(r.pack())))
		while not c.won and c.merges_left() > 0 and c.help(): pass
		ok(c.won, "recipe %d can be won" % d)
	lim.sort(); print("  recipe limits %d to %d, middle %d" % [lim[0], lim[-1], lim[182]])

# ---------------------------------------------------------------- the save
func save() -> void:
	Save.now_override = 1798056000; Save.d = Save.blank(); var t := Save.now(); Save.d.energy = 50; Save.d.energy_at = t
	Save.now_override = t + 299; Save.tick(); ok(int(Save.d.energy) == 50, "not before five minutes"); Save.now_override = t + 900; Save.tick(); ok(int(Save.d.energy) == 53, "energy refills while playing")
	Save.now_override = t + 1000; Save.spend("energy", 1); Save.now_override = t + 1200; Save.tick(); ok(int(Save.d.energy) == 53, "merging doesn't restart the clock")
	Save.now_override = t + 90000; Save.tick(); ok(int(Save.d.energy) == 100, "stops at the limit"); Save.give({"energy": 500}); ok(int(Save.d.energy) == 600, "a pack counts in full"); Save.tick(); ok(int(Save.d.energy) == 600, "and stays")
	# quests start from zero each day
	Save.d.merges = 5000; Save.d.highest = 20; Save.d.found = range(1, 21); Save.d.quests = {}; Save.check_in(); Save.merged(5, 3); ok(int(Save.d.quests.daily[0].at) == 1 and int(Save.d.quests.daily[1].at) == 5 and Save.waiting() == 0, "quests count today only")
	for i in 19: Save.merged(5, 3)
	ok(Save.waiting() == 1, "twenty merges finish it"); var g := int(Save.d.gems); ok(Save.collect("daily", 0) and int(Save.d.gems) == g + 15 and not Save.collect("daily", 0), "paid once")
	# streak by calendar day
	Save.d.streak = 3; Save.d.last_day = Save.today() - 1; Save.check_in(); ok(int(Save.d.streak) == 4, "yesterday counts"); Save.check_in(); ok(int(Save.d.streak) == 4, "once a day"); Save.d.last_day = Save.today() - 2; Save.check_in(); ok(int(Save.d.streak) == 1, "a missed day starts over")
	# files
	Save.d.gems = 1234; ok(Save.flush(), "saved"); Save.flush(); Save.d = {}; Save.open(); ok(int(Save.d.gems) == 1234 and not Save.is_new, "read back")
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE); f.store_string('{"v":2,"gems":12'); f.close(); Save.open(); ok(int(Save.d.gems) == 1234, "a torn file falls back to the copy")
	for p: String in [Save.PATH, Save.PATH + ".bak"]: f = FileAccess.open(p, FileAccess.WRITE); f.store_string("junk"); f.close()
	Save.open(); ok(Save.is_new and Save.broken != "" and FileAccess.file_exists(Save.broken), "an unreadable save is put aside, not written over")
	# the wheel
	Save.d.spin_day = 0; var seen := {}; for r in [0.0, 0.29, 0.31, 0.61, 0.85, 0.92, 0.98, 0.999]: Save.d.spin_day = 0; seen[Save.spin(r)] = true
	ok(seen.size() == 6, "every slice can come"); Save.d.gems = 0; ok(Save.spin() == -1, "the second costs gems")
	Save.d.gems = 900; Save.d.patron = true; Save.d.merges = 9; Save.reset(); ok(int(Save.d.gems) == 900 and Save.d.patron and int(Save.d.merges) == 0, "starting over keeps what was bought")
	Save.now_override = 0

# ---------------------------------------------------------------- old progress and the online copy
var port := int(OS.get_environment("MW_PORT")) if OS.has_environment("MW_PORT") else 8899
func ctl(d: Dictionary) -> void: await Cloud._http("https://_ctl", HTTPClient.METHOD_POST, d, false)
func fresh_phone(k := {}) -> void:
	for f in ["save.json", "save.json.bak", "account.json", "account.json.bak"]: DirAccess.remove_absolute("user://" + f)
	Save.open(); Cloud._refresh = ""; Cloud._tok = ""; Cloud.uid = ""; Cloud._read_ok = false; Cloud._busy = false; Cloud._push = -1.0; Cloud._again = -1.0; Cloud.state = "off"; Cloud.keychain_answer = k; Cloud.enabled = true; Cloud.retry_secs = 1.0
func cloud() -> void:
	var raw := FileAccess.get_file_as_bytes("res://tests/data/keychain_user.bin"); var s := Legacy.sign_in(raw); ok(s.get("uid") == "OldPlayer1" and s.get("refresh") == "old-refresh-token", "the sign-in is found in Google's entry")
	for i in 400: var j := raw.duplicate(); j[randi() % j.size()] = randi() % 256; Legacy.sign_in(j.slice(0, j.size() - (i % 7) * 20))
	ok(true, "damaged entries don't crash"); ok(Legacy.sign_in(PackedByteArray()).is_empty(), "nothing in, nothing out")
	var p := Legacy.settings("res://tests/data/settings.plist"); var st := Save.DEFAULTS.duplicate(); Legacy.apply_settings(p, st); ok(st.music == 0.0 and absf(st.sfx - 0.4) < 0.01 and st.reduced and st.big_text and not st.level_popups and not st.contrast, "1.0's settings are read")
	Cloud.base = "http://127.0.0.1:%d" % port; var docs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/old_player.json")); docs = _ints(docs)
	var key := {"status": 0, "items": [{"service": "firebase_auth_1:1019630920962:ios:d2fbdb1d4355014bf28e1b", "account": "firebase_auth_1___FIRAPP_DEFAULT_firebase_user", "data": Marshalls.raw_to_base64(raw)}]}
	var old: Dictionary = docs["player_stats/OldPlayer1"]
	# no line at first: nothing is written, a bit is played, then it all arrives
	await ctl({"mode": "down", "docs": docs, "log": []}); fresh_phone(key); await Cloud.start(); ok(Cloud.state == "waiting" and Save.d.legacy == "", "no connection: waits"); Save.d.gems = 20; Save.d.coins = 30; Save.d.merges = 4; Save.flush(); ok(not await Cloud.push(), "and doesn't write")
	await ctl({"mode": "ok"}); var end := Time.get_ticks_msec() + 9000
	while Cloud.state != "ready" and Time.get_ticks_msec() < end: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	ok(Cloud.state == "ready" and Save.d.legacy == "done", "then it comes over by itself"); ok(int(Save.d.gems) == 762 and int(Save.d.coins) == 5340 and int(Save.d.merges) == 622, "added to what was played since"); ok(int(Save.d.highest) == 23 and Save.d.found.size() == 23 and int(Save.d.max_energy) == 165 and int(Save.d.season) == 14 and int(Save.d.mastery) == 9, "levels, relics and limits")
	ok(Save.d.patron and int(Save.d.wild) == 2 and int(Save.d.bomb) == 1 and int(Save.d.auto) == 4 and int(Save.d.town_coins) == 3, "what was bought"); ok(Save.d.feats.has("merge_legend") and not Save.d.feats.has("daily_2"), "feats aren't paid twice"); ok(Save.d.board.filter(func(x: int) -> bool: return x >= 0).size() == 30 and Save.d.board.count(0) == 1, "the table as it was")
	var log_: Dictionary = (await Cloud._http("https://_log", HTTPClient.METHOD_GET, null, false)).json; var after: Dictionary = _ints(log_.docs)["player_stats/OldPlayer1"]
	for k: String in old: ok(JSON.stringify(after.get(k)) == JSON.stringify(old[k]) or str(after.get(k)) == str(old[k]), "1.0's %s is untouched" % k)
	ok(after.has("v2") and log_.log.all(func(x: Dictionary) -> bool: return x.path == "player_stats/OldPlayer1" and x.mask == ["v2", "v2At"]), "only 2.0's own field was written"); ok(int(log_.signups) == 0, "no second account")
	# starting again doesn't bring it twice
	var g := int(Save.d.gems); Cloud._read_ok = false; await Cloud.start(); ok(int(Save.d.gems) == g, "not twice")
	# deleted and installed again: 2.0's own copy comes back through the same sign-in
	Save.d.gems = 3000; Save.d.merges = 700; Save.flush(); await Cloud.push(); fresh_phone(key); await Cloud.start(); ok(int(Save.d.gems) == 3000 and int(Save.d.merges) == 700 and Save.d.legacy == "done", "a new install gets the online copy")
	# the keychain doesn't answer: never treated as a new player
	fresh_phone({"status": -25308, "items": []}); await Cloud.start(); log_ = (await Cloud._http("https://_log", HTTPClient.METHOD_GET, null, false)).json; ok(Cloud.state == "unsure" and int(log_.signups) == 0, "a locked keychain makes no new account")
	fresh_phone({"status": 0, "items": [{"service": "firebase_auth_x", "account": "a_firebase_user", "data": "AAAA"}]}); await Cloud.start(); ok(Cloud.state == "unsure", "an unreadable entry neither")
	# one read fails half way: nothing is taken, nothing is written
	await ctl({"mode": "denied", "docs": docs, "log": []}); fresh_phone(key); await Cloud.start(); ok(Cloud.state == "waiting" and int(Save.d.gems) == 0 and Save.d.legacy == "", "refused reading: waits")
	# a brand new player, and one whose old sign-in is gone
	await ctl({"mode": "ok", "docs": {}, "log": []}); fresh_phone({"status": 0, "items": []}); await Cloud.start(); ok(Cloud.state == "ready" and Cloud.uid == "New1", "a new player gets a copy too")
	await ctl({"good": "other"}); fresh_phone(key); await Cloud.start(); ok(Save.d.legacy == "lost" and Cloud.state == "ready", "a dead sign-in is said plainly"); await ctl({"good": "old-refresh-token"}); fresh_phone(); Cloud.enabled = false; Cloud._again = -1.0
func _ints(v: Variant) -> Variant:
	if v is Dictionary: for k: Variant in v: v[k] = _ints(v[k])
	elif v is Array: for i in v.size(): v[i] = _ints(v[i])
	elif v is float and v == floorf(v): return int(v)
	return v

# ---------------------------------------------------------------- buying
var sent: Array[Dictionary] = []
func store() -> void:
	Save.d = Save.blank(); Store.testing = false; Store.prices = {}; Store.ready_ = false; var said := []; Store.trouble.connect(func(t: String) -> void: said.append(t)); var pid: String = Catalog.PACKS[1].id
	Store.buy(pid); ok(int(Save.d.gems) == 0 and said.size() == 1, "no store, nothing for free")
	Store.on_event({"ev": "products", "list": [{"id": pid, "price": "$3.99"}]}); ok(Store.ready_ and Store.price(pid) == "$3.99", "prices come from the store")
	Store.buy(pid); Store.on_event({"ev": "tx", "tx": "T1", "product": pid, "state": "purchased"}); ok(int(Save.d.gems) == 500 and Store.busy == "", "delivered"); Store.on_event({"ev": "tx", "tx": "T1", "product": pid, "state": "purchased"}); ok(int(Save.d.gems) == 500, "sent again: not twice")
	Save.d = {}; Save.open(); ok(int(Save.d.gems) == 500 and Save.d.receipts.has("T1"), "it was in the file before Apple was told")
	Store.buy(pid); Store.on_event({"ev": "tx", "tx": "", "product": pid, "state": "waiting"}); ok(Store.busy == "" and int(Save.d.gems) == 500, "a parent has to agree"); Store.on_event({"ev": "tx", "tx": "T2", "product": pid, "state": "purchased"}); ok(int(Save.d.gems) == 1000, "arrives days later, shop closed")
	Store.on_event({"ev": "tx", "tx": "T3", "product": "consumable.energy.500", "state": "purchased"}); ok(int(Save.d.energy) == 550, "500 energy is 500 energy"); Store.on_event({"ev": "tx", "tx": "T4", "product": Catalog.REMOVE_ADS, "state": "restored"}); ok(Save.d.patron, "Remove Ads is honored"); ok(not Store.deliver("T5", "something.new"), "unknown things stay with Apple")
	Store.busy = pid; Store.on_event({"ev": "tx", "product": pid, "state": "failed", "canceled": true}); ok(Store.busy == "" and said.size() == 2, "canceling is quiet")
	if Apple.here():                              # with the stand-in add-on: through the real bridge and back
		var r := await Apple.ask("keychain", {}, "keychain"); ok(int(r.get("status", -1)) == 0 and r.items.size() == 1, "the bridge answers"); ok(Legacy.sign_in(Marshalls.base64_to_raw(r.items[0].data)).get("uid") == "OldPlayer1", "and carries the keychain entry whole")
		Store.prices = {}; Store.load_products(); await get_tree().create_timer(0.3).timeout; ok(Store.price(pid) == "3,99 €", "prices with odd letters"); var g := int(Save.d.gems); Store.buy(pid); await get_tree().create_timer(0.3).timeout; ok(int(Save.d.gems) == g + 500, "a purchase through the bridge"); print("  bridge used")
