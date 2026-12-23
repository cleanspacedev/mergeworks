extends Node
## Pictures of the game:  res://tests/shot.tscn -- prefix [step ...]
## steps: play, wide, deep, merge, collection, quests, shop, tools, spin, settings, level, relic, recipe, playrecipe, energy, new, lvl, back
var g: Node
var pre := ""
func snap(n: String, wait := 14) -> void:
	for i in wait: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, n]); print("shot ", n)
func deep() -> void:
	Save.d.merges = 412; Save.d.coins = 3460; Save.d.gems = 385; Save.d.energy = 87; Save.d.tutorial = 99; Save.d.streak = 5; Save.d.season = 12; Save.d.wild = 1; Save.d.bomb = 2; Save.d.auto = 5
	Save.d.highest = 26; Save.d.found = range(1, 27); Save.d.board = []
	var b := Board.new(); b.rng.seed = 5; b.level = Save.level()
	for i in Board.CELLS: b.cell[i] = [21, 22, 23, 24, 25, 26, 20, 14, 13, 16, 18, 15][b.rng.randi() % 12] if b.rng.randf() < 0.8 else Board.EMPTY
	b.ensure(); Save.d.board = Array(b.cell)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); pre = a[0]
	Engine.max_fps = 30; Engine.time_scale = 1.0
	Save.d = Save.blank(); Save.d.energy_at = Save.now()
	if a.has("big"): Save.s.big_text = true
	if a.has("deep"): deep()
	if a.has("wide"): get_window().size = Vector2i(1280, 760)
	elif a.has("ipad"): get_window().size = Vector2i(900, 1200)
	else: get_window().size = Vector2i(500, 1040)
	Save.s.gfx = "high" if not a.has("ultra") else "ultra"; Gfx.pick(Save.s.gfx)
	g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for s in a.slice(1):
		match s:
			"deep", "wide", "ipad", "ultra", "big": pass
			"play": await snap("play", 24)
			"merge":
				var c: PackedInt32Array = g.board.best_group(); g.picked = c; g._pick_changed(); await snap("picked", 10)
				g.merge_now(); await snap("merge1", 7); await snap("merge2", 3); await snap("merge3", 12)
			"tools": g.menus.open("shop", "tools"); await snap(s)
			"relic": g.menus.relic_card(13); await snap(s)
			"playrecipe": g.menus.close_top(); g.open_recipe(); await snap(s, 20); g.leave_recipe()
			"energy": g.menus.no_energy(); await snap(s)
			"new": g.menus.discovered(17); await snap(s)
			"lvl": g.menus.leveled(6); await snap(s)
			"back": Save.d.patron = true; g.menus.welcome_back(); await snap(s)
			"toast": g.hud.toast("Quick hand gathers neighbors when you hold. It's in the shop.", "i_auto"); await snap(s)
			"sets":
				for k in 2:
					for i in 36: g.board.cell[i] = i + 1 + k * 32
					g.table.show_board(g.board); g.table.chapter(1 + k * 3); await snap("set%d" % k, 24)
			"close": g.menus.close_top()
			_: g.menus.open(s); await snap(s)
		if not s in ["play", "merge", "deep", "wide", "ultra", "ipad"]:
			g.menus.close_top()
			for i in 6: await get_tree().process_frame
	get_tree().quit()
