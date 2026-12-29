extends Node
## Raw pictures for the store pages, as a phone draws them:
##   xvfb-run -s "-screen 0 2600x2600x24" godot --path . --rendering-method mobile --fixed-fps 30 res://tests/store_shots.tscn -- folder 1080x1640 [name ...]
## tools/play_store.py puts the words on.
var g: Node
var dir := ""
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func snap(n: String, wait := 20) -> void:
	await frames(wait); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n]); print("shot ", n)
func table(tiers: Array, rng_seed: int, best: int, fill := 0.8) -> void:
	var b := Board.new(); b.rng.seed = rng_seed; b.level = Save.level()
	for i in Board.CELLS: b.cell[i] = tiers[b.rng.randi() % tiers.size()] if b.rng.randf() < fill else Board.EMPTY
	b.ensure(); g.board.cell = b.cell; g.board.level = b.level; g.table.show_board(g.board); g.table.chapter(Catalog.chapter(best), true); g._rest(); g.hud.refresh()
func player(best: int) -> void:
	Save.d.merges = best * 17; Save.d.coins = best * 131; Save.d.gems = 60 + best * 7; Save.d.energy = 87; Save.d.tutorial = 99; Save.d.streak = 5; Save.d.season = 1 + best / 3
	Save.d.wild = 1; Save.d.bomb = 2; Save.d.up = 1; Save.d.auto = 5; Save.d.highest = best; Save.d.found = range(1, best + 1)
	Save.d.feats = Catalog.FEATS.filter(func(f: Array) -> bool: return Save.feat_value(f[3]) >= int(f[4])).map(func(f: Array) -> String: return f[0])
	Save.d.quests = {}; Save._quests(); Save.d.quests.daily[0].at = 14; Save.d.quests.daily[1].at = int(Save.d.quests.daily[1].need); Save.d.quests.weekly[0].at = 71; g.hud.refresh()
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); dir = a[0]; var s := a[1].split("x"); var only := a.slice(2)
	Save.d = Save.blank(); Save.d.energy_at = Save.now(); Save.d.tutorial = 99; Save.d.last_day = Save.today(); Save.d.streak = 5; get_window().size = Vector2i(int(s[0]), int(s[1])); Save.s.gfx = "high"; Gfx.pick("high")
	Store.testing = false; Store.ready_ = true
	for p in Catalog.PACKS: Store.prices[p.id] = p.usd
	g = load("res://scenes/main.tscn").instantiate(); add_child(g); await frames(20)
	for n: String in ["table", "merge", "found", "collection", "recipe", "alchemist", "quests", "wild", "observatory", "shop", "spin"]:
		if not only.is_empty() and not n in only: continue
		match n:
			"table": player(16); table([5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 4], 11, 16); await snap(n)
			"merge":
				player(16); table([5, 6, 8, 11, 12, 13, 14, 15], 4, 16)
				for c in [14, 15, 20, 21, 22]: g.board.cell[c] = 12
				g.table.show_board(g.board); await frames(12); g.picked = PackedInt32Array([14, 15, 22, 20, 21]); g._pick_changed(); await frames(8); g.merge_now(); await snap("merge_a", 7); await snap("merge_b", 3); await snap("merge_c", 3); await snap("merge_d", 4)
			"found": player(13); table([9, 10, 11, 12, 8, 7], 3, 13); g.menus.discovered(13); await snap(n, 30)
			"collection": player(44); g.menus.open("collection"); await snap(n, 24)
			"recipe": player(24); g.open_recipe(); await snap(n, 30); g.leave_recipe()
			"alchemist": player(26); table([19, 20, 21, 22, 23, 24, 25, 26, 18, 17], 8, 26); await snap(n)
			"quests": player(20); g.menus.open("quests"); await snap(n, 24)
			"wild": player(46); table([39, 40, 41, 42, 43, 44, 45, 46, 38, 37], 6, 46); await snap(n)
			"observatory": player(67); table([59, 60, 61, 62, 63, 64, 65, 66, 67, 58], 2, 67); await snap(n)
			"shop": player(20); g.menus.open("shop"); await snap(n, 24)
			"spin": player(20); g.menus.open("spin"); await snap(n, 24)
		while g.menus.is_open(): g.menus.close_top(); await frames(12)
		await frames(6)
	get_tree().quit()
