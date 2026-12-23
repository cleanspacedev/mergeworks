extends "res://tests/play.gd"
## Plays a short, tidy session for a video:  godot --path . --write-movie /tmp/film.avi --fixed-fps 30 res://tests/film.tscn
var hand: TextureRect; var clock := 0.0; var began := 0
func _process(d: float) -> void:            # the game's clock follows the film, not the slow recording
	clock += d; Save.now_override = began + int(clock)
	if hand and g and g.get("menus"): hand.visible = not g.menus.is_open() or g.recipe == null and find("Play") != null
func ev(p: Vector2, down: bool) -> void:
	super(p, down); hand.position = p - Vector2(30, 6); hand.modulate.a = 1.0 if down else 0.75
func drag(p: Vector2, q: Vector2) -> void:
	for i in 9:
		var e := InputEventMouseMotion.new(); e.button_mask = MOUSE_BUTTON_MASK_LEFT; e.position = p.lerp(q, (i + 1) / 9.0); e.global_position = e.position; hand.position = e.position - Vector2(30, 6); get_viewport().push_input(e, true); await get_tree().process_frame
func go(p: Vector2) -> void:
	var t := create_tween(); t.tween_property(hand, "position", p - Vector2(30, 6), 0.35).set_trans(Tween.TRANS_SINE); await t.finished
func play(a: PackedInt32Array) -> void:
	await go(at(a[0])); await path(a); await wait(1.15)
func press(b: Button) -> void:
	await go(b.global_position + b.size / 2); await wait(0.12); b.pressed.emit()
func find(t: String) -> Button:
	for b: Node in g.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and b.text == t: return b
	return null
func five(t: int, cells: Array) -> void:
	for c: int in cells: g.board.cell[c] = t
func menu(id: String, secs: float) -> void:
	g.menus.open(id); await wait(secs); g.menus.close_top(); await wait(0.25)
func _ready() -> void:
	began = int(Time.get_unix_time_from_system()); Save.now_override = began; seed(7); Save.d = Save.blank(); Save.d.energy_at = Save.now(); Save.d.tutorial = 99; Save.d.energy = 96; Save.d.gems = 240; Save.d.coins = 1480; Save.d.merges = 90; Save.d.highest = 12; Save.d.found = range(1, 13); Save.d.streak = 4; Save.d.bomb = 1; Save.s.gfx = OS.get_environment("GFX") if OS.has_environment("GFX") else "high"; Gfx.pick(Save.s.gfx)
	Save.check_feats(); Save.d.gems = 240
	var b := Board.new(); b.level = Save.level(); b.rng.seed = 11; b.cell.fill(Board.EMPTY)
	var plan := [0, 9, 6, 0, 11, 10,  7, 9, 6, 8, 11, 0,  9, 5, 6, 8, 10, 4,  0, 5, 7, 0, 8, 12,  12, 5, 4, 5, 8, 0,  0, 7, 5, 11, 0, 8]
	for i in 36: b.cell[i] = plan[i] if plan[i] > 0 else Board.EMPTY
	Save.d.board = Array(b.cell)
	g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	hand = Kit.icon("i_auto", 74); hand.size = Vector2(74, 74); hand.mouse_filter = Control.MOUSE_FILTER_IGNORE; var l := CanvasLayer.new(); l.layer = 50; add_child(l); l.add_child(hand); hand.position = Vector2(300, 700)
	await wait(1.6)
	await play([2, 8, 14]); await shut2()
	await play([13, 19, 25, 32, 27]); await shut2()                        # five at once
	await play([1, 7, 12]); await shut2()
	var lone := -1
	for i in Board.CELLS:
		if g.board.cell[i] == 11 and g.board.group(i).size() == 1: lone = i
	if lone >= 0:                                                          # carry one over and make three
		for c: int in Board.near(10) + Board.near(4):
			if g.board.cell[c] == Board.EMPTY: await play([lone, c]); break
		var gr: PackedInt32Array = g.board.group(4)
		if gr.size() >= 3: g.picked = gr.slice(0, 3); g._pick_changed(); await wait(0.4); g.merge_now(); await wait(2.2)
	if g.menus.is_open(): await wait(1.6); await shut2()
	g.use_tool("bomb"); await go(at(21)); await wait(0.3); await tap(21); await wait(1.5); await shut2()
	await menu("collection", 1.8); await menu("quests", 1.5); await menu("spin", 0.8)
	g.menus.open("recipe"); await wait(1.6); await press(find("Play")); await wait(0.9)
	for k in 2:
		var c := chain()
		if c.size() == 3: await play(c)
	g.leave_recipe(); await wait(0.4)
	await menu("shop", 1.6)
	# later chapters
	for step: Array in [[34, [30, 31, 32, 33, 34]], [55, [50, 52, 53, 54, 55]], [66, [61, 63, 64, 65, 66]]]:
		Save.d.highest = step[0]; Save.d.found = range(1, step[0] + 1); for f in Catalog.FEATS:
			if not Save.d.feats.has(f[0]): Save.d.feats.append(f[0])
		g.board.level = 9; var r := RandomNumberGenerator.new(); r.seed = step[0]
		for i in 36: g.board.cell[i] = step[1][r.randi() % 5] if r.randf() < 0.75 else Board.EMPTY
		for c: int in [14, 15, 21, 20, 26]: g.board.cell[c] = step[1][3]
		g.table.show_board(g.board); g.table.chapter(Catalog.chapter(step[0])); g.hud.refresh(); g._rest(); await wait(0.9)
		await play([14, 15, 21, 20, 26]); await shut2(); await wait(0.3)
	await wait(0.8); get_tree().quit()
func shut2() -> void:
	if g.menus.is_open(): await wait(1.2); await shut()
