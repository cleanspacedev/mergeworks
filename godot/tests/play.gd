extends Node
## Plays the real game with real touches, then presses things at random:  res://tests/play.tscn -- [seed] [presses]
var g: Node; var n := 0; var bad := 0
func ok(c: bool, what: String) -> void:
	n += 1
	if not c: bad += 1; print("  FAILED: ", what)
func frames(k: int) -> void:
	for i in k: await get_tree().process_frame
func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func ev(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = p; e.global_position = p; get_viewport().push_input(e, true)
func drag(p: Vector2, q: Vector2) -> void:
	for i in 6:
		var e := InputEventMouseMotion.new(); e.button_mask = MOUSE_BUTTON_MASK_LEFT; e.position = p.lerp(q, (i + 1) / 6.0); e.global_position = e.position; e.relative = (q - p) / 6.0; get_viewport().push_input(e, true); await get_tree().process_frame
func at(c: int) -> Vector2: return g.table.screen_of(c, 0.3 if g.b().cell[c] > 0 else 0.0)
func tap(c: int) -> void: ev(at(c), true); await frames(2); ev(at(c), false); await frames(2)
func path(a: PackedInt32Array) -> void:
	ev(at(a[0]), true); await frames(1)
	for i in range(1, a.size()): await drag(at(a[i - 1]), at(a[i]))
	ev(at(a[-1]), false); await frames(2)
func chain(k := 3) -> PackedInt32Array:     # a group in an order a finger can follow
	for i in Board.CELLS:
		if g.b().cell[i] <= 0: continue
		var o := PackedInt32Array([i])
		for a in Board.near(i):
			if g.b().cell[a] != g.b().cell[i]: continue
			for c in Board.near(a):
				if c != i and g.b().cell[c] == g.b().cell[i]: return PackedInt32Array([i, a, c])
	return PackedInt32Array()
func shut() -> void:
	await wait(0.35)
	while g.menus.is_open(): g.menus.close_top(); await wait(0.4)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() > 0 else 1; var presses := int(a[1]) if a.size() > 1 else 250
	seed(sd); get_window().size = Vector2i(500, 1040); Save.d = Save.blank(); Save.d.energy_at = Save.now()
	g = load("res://scenes/main.tscn").instantiate(); add_child(g); Engine.time_scale = 3.0; await wait(1.0); await shut()
	# the first minutes, by touch
	for k in 2:
		var m := int(Save.d.merges); var c := chain(); ok(c.size() == 3, "a chain is there"); await path(c); await wait(1.3); ok(int(Save.d.merges) == m + 1, "dragging across three merges %s" % [[c, g.picked, g._mode]]); await shut()
	ok(int(Save.d.tutorial) == 2, "the first steps move on: %d" % int(Save.d.tutorial)); ok(int(Save.d.energy) == 48, "two energy spent")
	var from := -1; var to: int = g.board.empties()[0]
	for i in Board.CELLS:
		if g.board.cell[i] > 0 and not (g.board.group(i).size() > 1): from = i
	if from >= 0:
		var t: int = g.board.cell[from]; await path(PackedInt32Array([from, to])); ok(g.board.cell[to] == t and g.board.cell[from] == Board.EMPTY, "carrying to a free square"); ok(int(Save.d.tutorial) == 99, "the first steps end")
	await wait(0.5)
	var c := chain(); var m := int(Save.d.merges); await tap(c[0]); await tap(c[1]); await tap(c[2]); ok(g.picked.size() == 3, "tapping picks three: %d" % g.picked.size()); await tap(c[2]); await wait(1.3); ok(int(Save.d.merges) == m + 1, "a second tap merges"); await shut()
	Save.d.auto = 5; c = chain(); m = int(Save.d.merges); ev(at(c[0]), true); await wait(0.7); ev(at(c[0]), false); await wait(1.2); ok(int(Save.d.merges) == m + 1, "holding merges with the quick hand"); await shut()
	Save.d.coins = 5000; Save.d.wild = 1; Save.d.bomb = 1; Save.d.up = 1
	for t: String in ["summon", "dup", "clear", "shuffle", "power", "wild", "bomb", "up"]:
		var before := int(Save.d.coins); g.use_tool(t); await frames(2)
		if g.armed != "":
			var want: int = g.board.empties()[0] if t == "wild" else -1
			for i in Board.CELLS:
				if want < 0 and g.board.cell[i] > 0: want = i
			await tap(want)
		ok(g.armed == "", t + " finishes"); await wait(1.0); ok(g.board.best_group().size() >= 3, "a merge is there after " + t)
		if t in ["summon", "dup", "clear", "power"]: ok(int(Save.d.coins) < before, t + " costs coins")
		await shut()
		for i in Board.CELLS: ok((g.board.cell[i] != Board.EMPTY) == g.table.relics.has(i), "the picture matches the rules after %s at %d" % [t, i])
	g.open_recipe(); await wait(0.6); var gems := int(Save.d.gems)
	while not g.recipe.won:
		var r: Recipe = Recipe.unpack(JSON.parse_string(JSON.stringify(g.recipe.pack()))); var was := g.recipe.board.cell.duplicate() as PackedInt32Array; var pick := PackedInt32Array()
		for need in [5, 3]:
			for t in range(r.goal - 1, 0, -1):
				if pick.is_empty() and was.count(t) >= need and t + (need - 1) / 2 <= r.goal:
					for i in Board.CELLS:
						if was[i] == t and pick.size() < need: pick.append(i)
		pick.reverse(); g._recipe_merge(pick, pick[-1]); await wait(0.45)
	await wait(1.4); ok(int(Save.d.gems) > gems, "winning the recipe pays"); ok(g.menus.is_open(), "and says so"); await shut()
	if g.recipe: g.leave_recipe()
	gems = int(Save.d.gems); g.open_recipe(); g.recipe.used = g.recipe.limit - 1; var three := PackedInt32Array()
	for i in Board.CELLS:
		if g.recipe.board.cell[i] == 1 and three.size() < 3: three.append(i)
	g._recipe_merge(three, three[0]); await wait(1.6); ok(int(Save.d.gems) == gems, "losing pays nothing"); await shut()
	if g.recipe: g.leave_recipe()
	Save.d.energy = 1; Save.d.energy_at = Save.now(); await path(chain()); await wait(2.4); ok(int(Save.d.energy) == 0 and g.menus.is_open(), "running out opens the help"); await shut(); m = int(Save.d.merges); await path(chain()); await wait(1.0); ok(int(Save.d.merges) == m, "no merge without energy"); await shut()
	Save.d.energy = 5000; Save.d.gems = 5000; Save.d.coins = 90000
	if sd % 2 == 0:                              # a player who has been at it for a while
		Save.d.highest = 60; Save.d.found = range(1, 61); Save.d.merges = 9000; Save.d.board = []; g.board.level = Save.level(); g.board.cell.fill(Board.EMPTY); g.board.cell[14] = 60; g.board.cell[0] = 68; g.board._populate(); g.board.ensure(); g.table.show_board(g.board)
	print("play: %d checks, %d failed" % [n, bad])
	# anything, anywhere
	Engine.time_scale = 5.0; var hits := 0
	for k in presses:
		var all := []
		for b: Node in g.find_children("*", "Button", true, false):
			if (b as Button).is_visible_in_tree() and not b.disabled and b.get_mouse_filter_with_override() != Control.MOUSE_FILTER_IGNORE and not b.text in ["Quit"]: all.append(b)
		var r := randf()
		if r < 0.35 and all.size() > 0:
			var b: Button = all[randi() % all.size()]; b.pressed.emit(); hits += 1
		elif r < 0.6:
			var cc := chain()
			if cc.size() == 3: await path(cc)
		elif r < 0.75: await tap(randi() % 36)
		elif r < 0.85: await path(PackedInt32Array([randi() % 36, randi() % 36]))
		elif r < 0.95: g.menus.close_top()
		else: get_window().size = [Vector2i(500, 1040), Vector2i(1280, 720), Vector2i(900, 1200), Vector2i(360, 640)][randi() % 4]
		await wait(0.2)
	await shut(); await wait(3.0)
	if g.recipe: g.leave_recipe()
	for i in Board.CELLS: ok((g.board.cell[i] != Board.EMPTY) == g.table.relics.has(i), "picture and rules agree at the end, %d" % i)
	print("random: %d buttons pressed, %d merges, best tier %d; %d checks, %d failed" % [hits, int(Save.d.merges), int(Save.d.highest), n, bad]); get_tree().quit()
