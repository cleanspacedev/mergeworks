extends Node
## The game: listens to fingers, applies the rules, tells the table and the screens what happened.

const HOLD := 0.42

var table := Table.new()
var hud := Hud.new()
var menus: Menus
var layer := CanvasLayer.new()
var board := Board.new()               # the player's own table
var recipe: Recipe = null              # today's recipe, while it's being played
var picked := PackedInt32Array()       # the last one is where the merge lands
var armed := ""                        # a tool waiting for its target
var _down := -1
var _down_at := Vector2.ZERO
var _down_t := 0.0
var _mode := ""                        # "", chain, carry, held
var _went := false                     # a carried relic has been right over another square
var _over_cell := -1
var _busy := 0.0
var _idle := 0.0
var _hint := PackedInt32Array()
var _hand: TextureRect
var _hand_t := 0.0
var _told := {}
var _wide := false
var _back_at := -1000
var left := false                      # Back was pressed in the workshop
var stay := false                      # tests go on after that


func _ready() -> void:
	randomize()
	add_child(table)
	add_child(layer)
	var v := ColorRect.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.material = ShaderMaterial.new()
	(v.material as ShaderMaterial).shader = preload("res://shaders/shade.gdshader")
	hud.shade = v.material
	layer.add_child(v)
	layer.add_child(hud)
	menus = Menus.new(self)
	layer.add_child(menus)
	hud.tool.connect(use_tool)
	hud.nav.connect(menus.open)
	hud.merge_pressed.connect(merge_now)
	hud.marks = _marks
	_hand = Kit.icon("i_auto", 74)
	_hand.visible = false
	_hand.size = Vector2(74, 74)
	hud.add_child(_hand)
	Save.found_new.connect(_found)
	Save.leveled.connect(_leveled)
	Save.feat_done.connect(func(id: String) -> void:
		for f in Catalog.FEATS:
			if f[0] == id:
				hud.toast("%s: +%d gems" % [f[1], f[5]], "i_trophy", Kit.GOLD))
	Save.quest_done.connect(func(_w: String) -> void: hud.toast("Quest finished. Collect it in Quests.", "i_quest", Kit.GOOD))
	Store.bought.connect(func(id: String, what: Dictionary) -> void:
		Audio.play("buy")
		if id == Catalog.REMOVE_ADS:
			table.rim(true)
			hud.toast("Your old purchase is back: a gold rim for the board", "i_trophy", Kit.GOLD)
		else:
			menus.thanks(what))
	Store.trouble.connect(func(t: String) -> void: hud.toast(t))
	Store.restored.connect(func(n: int) -> void: hud.toast("Purchases restored" if n > 0 else "There was nothing to restore"))
	Cloud.state_changed.connect(_cloud)
	_fit_window()
	get_viewport().size_changed.connect(_resize)
	_resize()
	begin()
	Cloud.start()
	Apple.start_games()


func begin() -> void:
	board.level = Save.level()
	if Save.d.board.size() == Board.CELLS and Save.d.board.any(func(x: int) -> bool: return x > 0):
		for i in Board.CELLS:
			board.cell[i] = clampi(int(Save.d.board[i]), Board.EMPTY, Catalog.TIERS)
		board.ensure()
	else:
		board.start()
	for t in board.cell:
		if t > 0 and not Save.d.found.has(t):
			Save.d.found.append(t)
			Save.d.highest = maxi(int(Save.d.highest), t)
	board.level = Save.level()
	_keep()
	Save.flush()
	table.show_board(board)
	table.rim(Save.d.patron)
	table.chapter(Catalog.chapter(maxi(1, int(Save.d.highest))), true)
	var fresh := Save.check_in()
	_rest()
	if int(Save.d.tutorial) == 0 and int(Save.d.merges) > 0:
		Save.d.tutorial = 99
	if fresh and int(Save.d.tutorial) >= 99:
		if int(Save.d.streak) > 1:
			hud.toast("Day %d in a row" % int(Save.d.streak), "i_heart", Kit.GOLD)


## On a computer the window opens phone-shaped, as tall as fits above the taskbar.
func _fit_window() -> void:
	var w := get_window()
	if not OS.has_feature("pc") or w.mode != Window.MODE_WINDOWED or w.size != Vector2i(520, 1040):
		return
	var r := DisplayServer.screen_get_usable_rect(w.current_screen)
	var h := mini(1040, r.size.y - 48)
	if h > 300 and h < 1040:
		w.size = Vector2i(h / 2, h)
	if r.size.y > 0:
		w.position = r.position + Vector2i((r.size.x - w.size.x) / 2, maxi(36, (r.size.y - w.size.y) / 2))


func _resize() -> void:
	var w := get_window()
	var s := Vector2(w.size)
	var wide := s.x > s.y * 1.05
	w.content_scale_size = Vector2i(1120, 660) if wide else Vector2i(540, 1000)
	_wide = wide
	await get_tree().process_frame
	hud.layout()
	_fit()


func _fit() -> void:
	table.fit(hud.board_rect, hud.size)


func b() -> Board:
	return recipe.board if recipe else board


func _keep() -> void:
	Save.d.board = Array(board.cell)
	Save.touch()


# ------------------------------------------------------------------ fingers
func _unhandled_input(e: InputEvent) -> void:
	if menus.is_open():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press(e.position)
		else:
			_release(e.position)
	elif e is InputEventMouseMotion and _down >= 0:
		_move(e.position)


func _press(at: Vector2) -> void:
	_idle = 0.0
	_clear_hint()
	var c := table.touch(at)
	_down = c
	_down_at = at
	_down_t = 0.0
	_mode = ""
	_over_cell = c
	if c < 0:
		_unpick()


func _move(at: Vector2) -> void:
	if _busy > 0.0 or _down < 0:
		return
	var c := table.touch(at)
	if _mode == "" and at.distance_to(_down_at) > 16.0:
		if b().cell[_down] == Board.EMPTY or armed != "":
			return
		if c >= 0 and c != _down:
			var start := PackedInt32Array([_down])
			if picked.size() > 0 and picked[picked.size() - 1] == _down:
				start = picked
			if Board.touching(c, _down) and _joins(start, c):
				_mode = "chain"
				picked = start
				_pick_changed()
			else:
				_mode = "carry"
				_went = false
				_unpick()
				var r: RelicView = table.relics.get(_down)
				if r:
					r.carried = true
				Audio.pick(0)
				Apple.tap()
	if _mode == "chain" and c >= 0:
		if picked.size() > 1 and c == picked[picked.size() - 2]:
			if table.centered(at, c):                # going right back undoes the last one; cutting a corner doesn't
				picked.remove_at(picked.size() - 1)
				_pick_changed()
		elif not picked.has(c) and _joins(picked, c):
			picked.append(c)
			_pick_changed()
			Audio.pick(picked.size())
			Apple.tap()
	elif _mode == "carry":
		var r: RelicView = table.relics.get(_down)
		if c >= 0 and c != _down and not _went:
			if Board.touching(c, _down) and _joins(PackedInt32Array([_down]), c):
				if r:                                    # it only cut a corner on the way to one that matches
					r.carried = false
					r.home = Table.spot(_down)
				_mode = "chain"
				picked = PackedInt32Array([_down, c])
				_pick_changed()
				return
			_went = table.centered(at, c)
		if r:
			var p := table.on_plane(at, 0.9)
			r.home = Vector3(p.x, 0, p.z + 0.1)
		if c != _over_cell:
			_over_cell = c
			_light()


func _release(at: Vector2) -> void:
	var d := _down
	var m := _mode
	_down = -1
	_mode = ""
	if d < 0 or _busy > 0.0:
		return
	if m == "chain":
		if b().result(picked, _pair()) > 0:
			merge_now()
		else:
			_pick_changed()
	elif m == "carry":
		var c := table.touch(at)
		var r: RelicView = table.relics.get(d)
		if r:
			r.carried = false
			r.home = Table.spot(d)
		if c >= 0 and b().move(d, c):
			table.slide(d, c)
			table.puff(c)
			Audio.pick(1)
			Apple.tap()
			if recipe:
				_keep_recipe()
			else:
				_keep()
			if int(Save.d.tutorial) == 2:
				_tutor(99)
			if not recipe and not board.can_gather():
				board.ensure()
				table.sync(board)
				_keep()
		_rest()
	elif m == "":
		_tap(d)


func _joins(group: PackedInt32Array, c: int) -> bool:
	var t := b().cell[c]
	if t == Board.EMPTY:
		return false
	var base := b().base_of(group)
	if t != Catalog.WILD and base != 0 and t != base:
		return false
	if t == Catalog.TIERS:
		return false
	for g in group:
		if Board.touching(g, c):
			return true
	return false


func _tap(c: int) -> void:
	if armed != "":
		_aim(c)
		return
	if b().cell[c] == Board.EMPTY:
		_unpick()
		return
	if picked.has(c):
		if c == picked[picked.size() - 1] and b().result(picked, _pair()) > 0:
			merge_now()                              # a second tap on the last one merges right there
			return
		picked.remove_at(picked.find(c))
		var keep := PackedInt32Array()               # what's left has to stay in one piece
		if picked.size() > 0:
			keep.append(picked[picked.size() - 1])
			var go := true
			while go:
				go = false
				for p in picked:
					if not keep.has(p):
						for k in keep:
							if Board.touching(p, k):
								keep.insert(0, p)
								go = true
								break
		picked = keep
	elif picked.size() > 0 and _joins(picked, c):
		picked.append(c)
	else:
		picked = PackedInt32Array([c])
	Audio.pick(picked.size())
	Apple.tap()
	_pick_changed()


## Hold a relic to gather what touches it (the Quick hand, bought with gems).
func _hold(c: int) -> void:
	_mode = "held"
	if recipe == null and int(Save.d.auto) <= 0:
		if not _told.has("auto"):
			_told.auto = true
			hud.toast("Quick hand gathers neighbors when you hold. It's in the shop.", "i_auto")
		return
	var g := b().group(c)
	var most := int(Save.d.auto) if recipe == null else 5
	if g.size() > most:
		g = g.slice(0, most)
	g.reverse()                                      # lands where the finger is
	picked = g
	if b().result(picked, _pair()) > 0:
		merge_now()
	else:
		_pick_changed()


func _unpick() -> void:
	picked = PackedInt32Array()
	_pick_changed()


func _pick_changed() -> void:
	for c: int in table.relics:
		(table.relics[c] as RelicView).picked = picked.has(c)
	_light()
	var t := b().result(picked, _pair())
	hud.offer_merge(picked.size(), t)
	if picked.is_empty():
		_rest_text()
	elif t == 0:
		var x := b().cell[picked[picked.size() - 1]]
		if x == Catalog.TIERS:
			hud.info(Catalog.relic(x), x, "The last relic. It can't go any higher.")
		elif x == Catalog.WILD:
			hud.info("Wildcard prism", 0, "Merges with anything")
		else:
			hud.info(Catalog.relic(x), x, "Tier %d. Pick %d more that touch." % [x, 3 - picked.size()] if picked.size() < 3 else "Tier %d" % x)


func _light() -> void:
	var m := {}
	if _mode == "carry":
		for i in b().empties():
			m[i] = 3
		if _over_cell >= 0 and b().cell[_over_cell] == Board.EMPTY:
			m[_over_cell] = 1
	elif armed == "wild":
		for i in b().empties():
			m[i] = 3
	elif armed != "":
		for i in Board.CELLS:
			if b().cell[i] > 0:
				m[i] = 2
	else:
		if picked.size() > 0:
			for i in b().group(picked[0], b().base_of(picked)):
				m[i] = 2
		for i in picked:
			m[i] = 1
	table.light_tiles(m)


func _rest() -> void:
	_mode = ""
	_unpick()


func _rest_text() -> void:
	if recipe:
		hud.info("No energy needed. Carry relics to free squares to line them up.")
	elif armed != "":
		pass
	elif int(Save.d.energy) <= 0:
		hud.info("Out of energy. The next one comes in a few minutes.")
	elif int(Save.d.tutorial) < 99:
		hud.info(["Drag across three that match", "Five at once jump two tiers", "Carry a relic to a free square"][clampi(int(Save.d.tutorial), 0, 2)])
	else:
		hud.info("Drag across three or more that match")


func _pair() -> bool:
	return recipe == null and int(Save.d.power) > 0


# ------------------------------------------------------------------ merging
func merge_now() -> void:
	if _busy > 0.0:
		return
	var cells := picked.duplicate()
	var t := b().result(cells, _pair())
	if t == 0:
		return
	var to := cells[cells.size() - 1]
	if recipe:
		_recipe_merge(cells, to)
		return
	if not Save.spend("energy", 1):
		_unpick()
		menus.no_energy()
		return
	if cells.size() == 2:
		Save.d.power = int(Save.d.power) - 1
	board.level = Save.level()
	board.merge(cells, to, true)
	_show_merge(cells, to, t)
	board.refill(to)
	var got := Save.merged(t, cells.size())
	board.level = Save.level()
	_keep()                                          # saved within half a second, never waiting for a network
	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		hud.floater(table.screen_of(to, 1.0), "+%d" % got.coins, "i_coin", 20)
		if cells.size() >= 5:
			hud.floater(table.screen_of(to, 1.9), ["Great!", "Splendid!", "Magnificent!", "Legendary!"][mini((cells.size() - 5) / 2, 3)], "", 34, Kit.GOLD)
		if int(got.season) > 0:
			hud.toast("Season level %d" % int(Save.d.season), "i_trophy", Kit.GOLD))
	table.sync(board, to, 0.36)
	table.chapter(Catalog.chapter(maxi(1, int(Save.d.highest))))
	Apple.report()
	if int(Save.d.tutorial) < 2:
		_tutor(int(Save.d.tutorial) + 1)
	if int(Save.d.energy) == 0:
		get_tree().create_timer(1.6).timeout.connect(func() -> void:
			if int(Save.d.energy) == 0 and not menus.is_open() and recipe == null:
				menus.no_energy())


func _show_merge(cells: PackedInt32Array, to: int, t: int) -> void:
	_busy = 0.42
	table.merge(cells, to, t)
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		Audio.merge(t, cells.size())
		Apple.tap("heavy" if cells.size() >= 5 else "medium"))
	picked = PackedInt32Array()
	_pick_changed()


func _found(t: int) -> void:
	if recipe:
		return
	get_tree().create_timer(0.95).timeout.connect(func() -> void: menus.discovered(t))


func _leveled(l: int) -> void:
	if Save.s.level_popups:
		get_tree().create_timer(1.0).timeout.connect(func() -> void: menus.leveled(l))


# ------------------------------------------------------------------ tools
func use_tool(id: String) -> void:
	if _busy > 0.0 or recipe:
		return
	Audio.pick(0)
	if armed == id:
		_disarm()
		return
	_disarm()
	if id in ["wild", "bomb", "up"]:
		if int(Save.d[id]) <= 0:
			menus.open("shop", "tools")
			return
	elif id == "power" and int(Save.d.power) > 0:
		hud.toast("Pick any two that match and touch", "i_power")
		return
	elif not (id == "shuffle" and int(Save.d.shuffle_day) != Save.today()) and int(Save.d.coins) < int(Catalog.COST[id]):
		hud.toast("You need %d coins. Merges and quests earn them." % int(Catalog.COST[id]), "i_coin")
		return
	match id:
		"summon":
			if board.empties().is_empty():
				hud.toast("There's no free square to summon to")
			elif Save.spend("coins", Catalog.COST.summon):
				board.summon(Catalog.SUMMON_COUNT)
				_after_tool("use")
				table.sync(board)
		"shuffle":
			if int(Save.d.shuffle_day) != Save.today():
				Save.d.shuffle_day = Save.today()
			elif not Save.spend("coins", Catalog.COST.shuffle):
				return
			var where := board.shuffle()
			_after_tool("use")
			_busy = 0.7
			table.reseat(where, board)
		"power":
			if Save.spend("coins", Catalog.COST.power):
				Save.d.power = int(Save.d.power) + 1
				_after_tool("use")
				hud.toast("Pick any two that match and touch", "i_power")
		_:
			armed = id
			hud.arm(id)
			hud.offer_merge(0, 0)
			hud.info({"dup": "Tap a relic to copy it", "clear": "Tap a relic to clear it away", "wild": "Tap a free square for the wildcard", "bomb": "Tap the middle of the blast", "up": "Tap a relic to lift it one tier"}[id])
			var first := picked[picked.size() - 1] if picked.size() == 1 else -1
			_light()
			if first >= 0 and id != "wild":          # already chosen: use it on that one
				_aim(first)


func _disarm() -> void:
	armed = ""
	hud.arm("")
	_rest()


func _aim(c: int) -> void:
	var id := armed
	var t := board.cell[c]
	match id:
		"wild":
			if t != Board.EMPTY:
				hud.toast("Pick a free square")
				return
			Save.d.wild = int(Save.d.wild) - 1
			board.cell[c] = Catalog.WILD
			_after_tool("use")
			table.sync(board)
			table.flash(c, Color("e8ddff"), 1.0)
		"dup":
			if t <= 0:
				return
			if board.empties().is_empty():
				hud.toast("There's no free square for the copy")
			elif Save.spend("coins", Catalog.COST.dup):
				board.duplicate_at(c)
				_after_tool("use")
				table.sync(board, c)
		"clear":
			if t == Board.EMPTY:
				return
			if Save.spend("coins", Catalog.COST.clear):
				table.blow(c, board.clear_area(c, 0), false)
				board.ensure()
				_after_tool("use")
				table.sync(board)
		"bomb":
			Save.d.bomb = int(Save.d.bomb) - 1
			table.blow(c, board.clear_area(c, 1))
			_after_tool("bomb")
			get_tree().create_timer(0.45).timeout.connect(func() -> void:
				board._populate()
				board.ensure()
				if recipe == null:
					table.sync(board, c)
				_keep())
			_busy = 0.6
			Apple.tap("heavy")
		"up":
			if t <= 0 or t >= Catalog.TIERS:
				hud.toast("That one can't go higher")
				return
			Save.d.up = int(Save.d.up) - 1
			board.cell[c] = t + 1
			_after_tool("use")
			table.sync(board)
			table.burst(c, Kit.GOLD, 40)
			Save.discover(t + 1)
			Save.progress("tier", t + 1)
			Save.check_feats()
			board.level = Save.level()
			board.ensure()
			table.sync(board)
			_keep()
	_disarm()


func _after_tool(sound: String) -> void:
	Audio.play(sound)
	Apple.tap("medium")
	_keep()
	_rest()


func hint() -> void:
	var g := b().best_group()
	if g.is_empty():
		return
	_hint = g
	for c in g:
		if table.relics.has(c):
			(table.relics[c] as RelicView).hinted = true


func _clear_hint() -> void:
	for c in _hint:
		if table.relics.has(c):
			(table.relics[c] as RelicView).hinted = false
	_hint = PackedInt32Array()


# ------------------------------------------------------------------ the daily recipe
func open_recipe() -> void:
	_disarm()
	var t := Save.today()
	var r: Dictionary = Save.d.recipe
	recipe = Recipe.unpack(r) if int(r.get("day", 0)) == t and not r.get("won", false) and int(r.used) < int(r.limit) else Recipe.today(t)
	hud.recipe = recipe
	hud.layout()
	_fit()
	hud.refresh()
	table.show_board(recipe.board)
	table.chapter(4)
	_rest()


func _keep_recipe() -> void:
	Save.d.recipe = recipe.pack()
	Save.touch()


func leave_recipe() -> void:
	recipe = null
	hud.recipe = null
	hud.layout()
	_fit()
	hud.refresh()
	table.show_board(board)
	table.chapter(Catalog.chapter(maxi(1, int(Save.d.highest))))
	_rest()


func again_recipe() -> void:
	Save.d.recipe = {}
	open_recipe()


func _recipe_merge(cells: PackedInt32Array, to: int) -> void:
	var t := recipe.merge(cells, to)
	_show_merge(cells, to, t)
	table.sync(recipe.board, to, 0.36)
	_keep_recipe()
	hud.refresh()
	if recipe.won:
		var first := Save.recipe_won(recipe.day)
		_busy = 1.2
		get_tree().create_timer(1.1).timeout.connect(func() -> void: menus.recipe_end(true, first))
	elif recipe.merges_left() <= 0 or not recipe.board.can_gather():
		_busy = 1.2
		get_tree().create_timer(1.1).timeout.connect(func() -> void: menus.recipe_end(false, false))


# ------------------------------------------------------------------ the first minutes
func _tutor(step: int) -> void:
	Save.d.tutorial = step
	Save.touch()
	_hand.visible = false
	if step == 99:
		hud.toast("That's all there is to it. Enjoy the workshop!", "i_heart", Kit.GOLD)


func _show_hand(delta: float) -> void:
	var s := int(Save.d.tutorial)
	var on := s < 3 and recipe == null and not menus.is_open() and _down < 0 and _busy <= 0.0 and _idle > 0.8
	var path := PackedVector2Array()
	if on and s < 2:
		var g := board.best_group()
		for i in mini(g.size(), 3):
			path.append(table.screen_of(g[i]))
	elif on and s == 2:
		for a in Board.CELLS:                        # show a carry between two squares that sit side by side
			for n in Board.near(a):
				if path.is_empty() and board.cell[a] > 0 and board.cell[n] == Board.EMPTY:
					path = [table.screen_of(a), table.screen_of(n, 0.0)]
	_hand.visible = path.size() > 1
	if _hand.visible:
		_hand_t = fmod(_hand_t + delta * 0.55, 1.3)
		var k := clampf(_hand_t, 0.0, 1.0) * (path.size() - 1)
		var i := mini(int(k), path.size() - 2)
		_hand.position = path[i].lerp(path[i + 1], smoothstep(0.0, 1.0, k - i)) - Vector2(33, 6)
		_hand.modulate.a = clampf(minf(_hand_t * 6.0, (1.3 - _hand_t) * 5.0), 0.0, 1.0)


func _process(delta: float) -> void:
	_busy = maxf(0.0, _busy - delta)
	_idle += delta
	if _down >= 0 and _mode == "" and armed == "" and b().cell[_down] != Board.EMPTY:
		_down_t += delta
		if _down_t > HOLD:
			_hold(_down)
	_show_hand(delta)
	if _idle > 14.0 and _hint.is_empty() and not menus.is_open() and int(Save.d.tutorial) >= 99 and picked.is_empty():
		hint()                                       # after a while the table shows a merge by itself


func _marks(c: Control) -> void:
	if not Save.s.marks:
		return
	for i: int in table.relics:
		var p := table.screen_of(i, 0.0) + Vector2(0, 16)
		var t: int = (table.relics[i] as RelicView).tier
		var s := str(t) if t > 0 else "*"
		var w := Kit.body(900).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		c.draw_circle(p - Vector2(0, 5), 11, Color(0.05, 0.03, 0.1, 0.85), true, -1, true)
		c.draw_string(Kit.body(900), p - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


# ------------------------------------------------------------------ old progress
func _cloud(state: String) -> void:
	match state:
		"bringing":
			hud.toast("Found your earlier progress. Bringing it over.", "i_heart", Kit.GOLD)
		"ready":
			if int(Save.d.get("welcomed", 0)) == 0 and Save.d.legacy == "done" and not Save.d.has("reset_at"):
				Save.d.welcomed = 1
				if recipe:
					leave_recipe()
				begin()
				menus.welcome_back()
	hud.refresh()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready():
		if Save.check_in() and recipe and recipe.day != Save.today():
			leave_recipe()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		var t := Time.get_ticks_msec()               # Android's back button: one step back, and out from the workshop
		var twice := t - _back_at < 350
		_back_at = t
		if twice:                                    # the same press, told again
			print("Back was told twice")
		elif menus.is_open():
			menus.close_top()
		elif armed != "":
			_disarm()
		elif recipe:
			menus.recipe_intro()
		else:
			Save.flush()
			left = true
			if not stay:
				get_tree().quit()
