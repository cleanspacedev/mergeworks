class_name Menus
extends Control
## All the windows.

var g: Node                            # main.gd
var _stack: Array[Sheet] = []
var _later: Array[Callable] = []


func _init(game: Node) -> void:
	g = game
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return not _stack.is_empty()


func close_top() -> void:
	if is_open() and _stack[-1].can_close:
		_stack[-1].close()


func _show(s: Sheet) -> Sheet:
	_stack.append(s)
	add_child(s)
	s.closed.connect(func() -> void:
		_stack.erase(s)
		if not is_open() and not _later.is_empty():
			(_later.pop_front() as Callable).call_deferred())
	return s


## Small windows wait for the one that's open.
func _queue(f: Callable) -> void:
	if is_open():
		_later.append(f)
	else:
		f.call()


func open(id: String, more := "") -> void:
	while is_open():
		var s := _stack[-1]
		s.close()
		_stack.erase(s)
	match id:
		"collection": collection()
		"quests": quests()
		"recipe": recipe_intro()
		"spin": spin()
		"shop": shop(more)
		"settings": settings()
		"level": level()


# ------------------------------------------------------------------ collection
func collection() -> void:
	var s := Sheet.new("Collection", true, "i_book")
	var found: Array = Save.d.found
	s.add(Kit.para("%d of %d relics found. Every new one raises your level." % [found.size(), Catalog.TIERS]))
	for ch in Catalog.CHAPTERS:
		var n := 0
		for t in range(ch.from, ch.to + 1):
			n += 1 if found.has(t) else 0
		var h := Kit.hbox(8)
		h.add_child(Kit.grow(Kit.label(ch.name, 20, Kit.GOLD, true)))
		h.add_child(Kit.label("%d/%d" % [n, ch.to - ch.from + 1], 15, Kit.SOFT))
		s.add(h)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for t in range(ch.from, ch.to + 1):
			var has := found.has(t)
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 92)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			for k: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(k, Kit.box("card", Vector4(0, 0, 0, 0), 28))
			var v := Kit.vbox(-2)
			v.set_anchors_preset(Control.PRESET_FULL_RECT)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			var i := Kit.relic_icon(t, 56)
			i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if not has:
				i.modulate = Color(0.0, 0.0, 0.03, 0.55)
			v.add_child(i)
			var l := Kit.label(Catalog.relic(t) if has else "Tier %d" % t, 11, Kit.INK if has else Kit.SOFT, false, 800)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			v.add_child(l)
			b.add_child(v)
			if has:
				b.pressed.connect(func() -> void: relic_card(t))
			grid.add_child(b)
		s.add(grid)
	_show(s)


class Turning extends SubViewportContainer:
	## A relic you can look at from all sides.
	var m := MeshInstance3D.new()
	var t := 0.0

	func _init(tier: int, px: float) -> void:
		custom_minimum_size = Vector2(px, px)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = preload("res://assets/tex/room.hdr")
		var sky := Sky.new()
		sky.sky_material = pm
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var l := DirectionalLight3D.new()
		l.rotation_degrees = Vector3(-42, -30, 0)
		l.light_color = Color("fff0d8")
		l.light_energy = 1.7
		vp.add_child(l)
		var c := Camera3D.new()
		c.fov = 24
		c.position = Vector3(0, 0.12, 2.55)
		c.rotation_degrees.x = -2.5
		vp.add_child(c)
		m.mesh = Mats.tier(tier)
		vp.add_child(m)

	func _process(d: float) -> void:
		t += d
		m.rotation = Vector3(0.12, sin(t * 0.8) * 0.75 if Save.s.reduced == false else 0.0, 0)


func relic_card(t: int) -> void:
	var s := Sheet.new(Catalog.relic(t))
	s.add(Turning.new(t, 230))
	var p := Kit.para(Catalog.about(t), 18, Kit.INK)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add(p)
	var q := Kit.para("Tier %d. %s" % [t, "Three of these make the next one: %s." % Catalog.relic(t + 1) if t < Catalog.TIERS and Save.d.found.has(t + 1) else ("Three of these make something new." if t < Catalog.TIERS else "There is nothing beyond it.")])
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add(q)
	_show(s)


func discovered(t: int) -> void:
	if t <= 4:                         # the first few come by themselves: a line is enough
		g.hud.toast("New: %s" % Catalog.relic(t), "t%02d" % t, Kit.GOLD)
		return
	_queue(func() -> void:
		var s := Sheet.new("")
		var a := Kit.label("New relic", 17, Kit.SOFT)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(a)
		var n := Kit.label(Catalog.relic(t), 34, Kit.GOLD, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(n)
		s.add(Turning.new(t, 210))
		var p := Kit.para(Catalog.about(t), 17, Kit.INK)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(p)
		s.add(Kit.button("Lovely", "gold", s.close))
		Audio.play("level", 1.12, -5.0)
		_show(s))


func leveled(l: int) -> void:
	_queue(func() -> void:
		var s := Sheet.new("")
		var c := CenterContainer.new()
		var i := Kit.icon("i_level", 150)
		var n := Kit.label(str(l), 44, Kit.INK, true)
		n.add_theme_constant_override("outline_size", 14)
		n.add_theme_color_override("font_outline_color", Color("2a1156"))
		c.add_child(i)
		c.add_child(n)
		s.add(c)
		var t := Kit.label("Level %d" % l, 34, Kit.GOLD, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(t)
		var news := PackedStringArray()
		for x in Catalog.SPECIALS:
			if int(x.level) == l:
				news.append(x.name)
		var p := Kit.para(("Now in the shop: %s." % ", ".join(news)) if not news.is_empty() else "Your table holds more relics now, and better ones appear.", 16, Kit.INK)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(p)
		s.add(Kit.button("Onward", "gold", s.close))
		Audio.play("level")
		Apple.tap("heavy")
		_show(s))


# ------------------------------------------------------------------ quests and feats
func quests() -> void:
	var s := Sheet.new("Quests", true, "i_quest")
	var draw := func(me: Callable) -> void:
		s.clear()
		for which: Array in [["daily", "Today", Kit.clock(Save.secs_to_midnight()) + " left"], ["weekly", "This week", "%d days left" % (7 - posmod(Save.today() + 3, 7))]]:
			var h := Kit.hbox(8)
			h.add_child(Kit.grow(Kit.label(which[1], 20, Kit.GOLD, true)))
			h.add_child(Kit.label(which[2], 14, Kit.SOFT))
			s.add(h)
			var list: Array = Save.d.quests.get(which[0], [])
			for i in list.size():
				var x: Dictionary = list[i]
				var done := int(x.at) >= int(x.need)
				var c := Kit.card(done and not x.paid)
				var row := Kit.hbox(10)
				var v := Kit.vbox(5)
				v.add_child(Kit.para(Save.quest_text(x), 16, Kit.INK))
				var r := Kit.hbox(8)
				var at := int(x.at)
				r.add_child(Kit.grow(Kit.bar(at / float(int(x.need)), 12, "fill" if not x.paid else "v")))
				r.add_child(Kit.label("%d/%d" % [at, int(x.need)], 13, Kit.SOFT))
				v.add_child(r)
				v.add_child(Kit.prize({"gems": x.gems, "coins": x.coins}, 22, 15))
				row.add_child(Kit.grow(v))
				if x.paid:
					row.add_child(Kit.label("Done", 16, Kit.GOOD, false, 900))
				elif done:
					var b := Kit.button("Collect", "gold", func() -> void:
						Save.collect(which[0], i)
						Audio.play("buy")
						me.call(me), 16)
					b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					row.add_child(b)
				c.add_child(row)
				s.add(c)
		s.add(Kit.label("Feats", 20, Kit.GOLD, true))
		for f in Catalog.FEATS:
			var done: bool = Save.d.feats.has(f[0])
			var c := Kit.card()
			var row := Kit.hbox(10)
			var i := Kit.icon("i_trophy", 40)
			i.modulate = Color.WHITE if done else Color(0.3, 0.27, 0.42)
			row.add_child(i)
			var v := Kit.vbox(0)
			v.add_child(Kit.label(f[1], 16, Kit.INK, false, 800))
			v.add_child(Kit.para(f[2], 14))
			row.add_child(Kit.grow(v))
			if done:
				row.add_child(Kit.label("Done", 15, Kit.GOOD, false, 900))
			else:
				var w := Kit.vbox(0)
				w.add_child(Kit.prize({"gems": f[5]}, 20, 15))
				w.add_child(Kit.label("%d/%d" % [mini(Save.feat_value(f[3]), f[4]), f[4]], 12, Kit.SOFT))
				row.add_child(w)
			c.add_child(row)
			s.add(c)
		if Apple.games():
			s.add(Kit.button("Game Center", "violet", Apple.show_games))
	draw.call(draw)
	_show(s)


# ------------------------------------------------------------------ level and workshop
func level() -> void:
	var s := Sheet.new("Level %d" % Save.level(), false, "i_level")
	var draw := func(me: Callable) -> void:
		s.clear()
		var l := Save.level()
		var n: int = Save.d.found.size()
		var a := Catalog.level_top(l - 1) if l > 1 else 0
		var z := Catalog.level_top(l) + 1
		if n < Catalog.TIERS:
			s.add(Kit.para("%d new relics to level %d" % [z - n, l + 1] if z - n != 1 else "One new relic to level %d" % (l + 1), 16, Kit.INK))
			s.add(Kit.bar((n - a) / float(maxi(1, z - a)), 16))
		else:
			s.add(Kit.para("You have found every relic there is.", 16, Kit.INK))
		var h := Kit.hbox(8)
		for x: Array in [["Merges", Kit.num(int(Save.d.merges))], ["Best tier", str(int(Save.d.highest))], ["Days in a row", str(int(Save.d.streak))]]:
			var c := Kit.card()
			var v := Kit.vbox(-2)
			for y: Label in [Kit.label(x[1], 22, Kit.GOLD, true), Kit.label(x[0], 12, Kit.SOFT)]:
				y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(y)
			c.add_child(v)
			h.add_child(Kit.grow(c))
		s.add(h)
		for x: Array in [["Season level %d" % int(Save.d.season), int(Save.d.season_xp), Catalog.season_need(Save.d.season), "Coins at every level, gems at every fifth"], ["Mastery %d" % int(Save.d.mastery), int(Save.d.mastery_xp), Catalog.mastery_need(Save.d.mastery), "+1% coins a level, +5 energy limit every third"]]:
			var c := Kit.card()
			var v := Kit.vbox(4)
			var r := Kit.hbox(8)
			r.add_child(Kit.grow(Kit.label(x[0], 16, Kit.INK, false, 800)))
			r.add_child(Kit.label("%d/%d" % [x[1], x[2]], 13, Kit.SOFT))
			v.add_child(r)
			v.add_child(Kit.bar(x[1] / float(x[2]), 12, "v"))
			v.add_child(Kit.para(x[3], 13))
			c.add_child(v)
			s.add(c)
		s.add(Kit.label("Workshop", 20, Kit.GOLD, true))
		for x: Array in [["coins", "town_coins", "Better tools", "+3% coins from every merge", "i_coin"], ["energy", "town_energy", "Bigger lamp", "+10 to your energy limit", "i_energy"]]:
			var have := int(Save.d[x[1]])
			var c := Kit.card()
			var r := Kit.hbox(10)
			r.add_child(Kit.icon(x[4], 42))
			var v := Kit.vbox(0)
			v.add_child(Kit.label("%s, level %d" % [x[2], have], 16, Kit.INK, false, 800))
			v.add_child(Kit.para(x[3], 14))
			r.add_child(Kit.grow(v))
			var cost := Catalog.town_cost(x[0], have + 1)
			var b := Kit.button(Kit.num(cost) if have < 20 else "Best", "gold", func() -> void:
				if Save.buy_town(x[0]):
					Audio.play("buy")
					me.call(me), 16, "i_coin")
			b.disabled = have >= 20 or int(Save.d.coins) < cost
			r.add_child(b)
			c.add_child(r)
			s.add(c)
	draw.call(draw)
	_show(s)


# ------------------------------------------------------------------ shop
func shop(where := "") -> void:
	var s := Sheet.new("Shop", true, "i_chest")
	var mark: Array[Control] = [null]
	var draw := func(me: Callable) -> void:
		var y := s.scroll.scroll_vertical
		s.clear()
		if Store.testing:
			s.add(Kit.para("Test build: purchases are free here and no money moves.", 14, Kit.GOOD))
		elif not Store.ready_:
			s.add(Kit.para("%s isn't answering right now, so buying is off." % Store.shop_name(), 14, Kit.BAD))
		for kind: Array in [["gems", "Gems"], ["energy", "Energy"]]:
			s.add(Kit.label(kind[1], 20, Kit.GOLD, true))
			var h := Kit.hbox(8)
			for p in Catalog.PACKS:
				if not p.has(kind[0]):
					continue
				var c := Kit.card()
				var v := Kit.vbox(4)
				var i := Kit.icon(p.icon, 66)
				i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				v.add_child(i)
				var l := Kit.label(p.name, 16, Kit.INK, false, 900)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(l)
				var b := Kit.button(Store.price(p.id) if Store.price(p.id) != "" else "...", "gold", func() -> void: Store.buy(p.id), 16)
				b.disabled = Store.busy != "" or Store.price(p.id) == ""
				v.add_child(b)
				c.add_child(v)
				h.add_child(Kit.grow(c))
			s.add(h)
		s.add(Kit.para("Energy you buy counts in full, even above your limit.", 13))
		mark[0] = s.add(Kit.label("Tools and upgrades", 20, Kit.GOLD, true))
		for x in Catalog.SPECIALS:
			var c := Kit.card()
			var r := Kit.hbox(10)
			r.add_child(Kit.icon(x.icon, 54))
			var v := Kit.vbox(0)
			var own := ""
			if x.id in ["wild", "bomb", "up", "power"] and int(Save.d[x.id]) > 0:
				own = "  (you have %d)" % int(Save.d[x.id])
			elif x.id == "auto" and int(Save.d.auto) > 0:
				own = "  (gathers %d)" % int(Save.d.auto)
			v.add_child(Kit.label(x.name + own, 16, Kit.INK, false, 800))
			v.add_child(Kit.para(x.text, 13))
			r.add_child(Kit.grow(v))
			var locked := Save.level() < int(x.level)
			var top: bool = x.id == "auto" and int(Save.d.auto) >= 10
			var b := Kit.button("Level %d" % x.level if locked else ("Best" if top else str(x.gems)), "violet", func() -> void:
				if Save.buy_special(x.id):
					Audio.play("buy")
					g.hud.toast("%s is yours" % x.name, x.icon, Kit.GOLD)
				else:
					g.hud.toast("You need %d gems" % x.gems, "i_gem")
				me.call(me), 16, "" if locked or top else "i_gem")
			b.disabled = locked or top
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(b)
			c.add_child(r)
			s.add(c)
		s.add(Kit.button("Restore purchases", "slot", Store.restore, 16))
		s.scroll.set_deferred("scroll_vertical", y)
	draw.call(draw)
	var again := func() -> void: draw.call(draw)
	Store.updated.connect(again)
	var more := func(_a: Dictionary, _b: String) -> void: draw.call(draw)
	Save.gained.connect(more)
	s.closed.connect(func() -> void:
		Store.updated.disconnect(again)
		Save.gained.disconnect(more))
	_show(s)
	if where == "tools":
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(s):
			s.scroll.scroll_vertical = int(mark[0].position.y)


func thanks(what: Dictionary) -> void:
	var h := Kit.num(int(what.get("gems", what.get("energy", 0))))
	g.hud.toast("%s %s added. Thank you!" % [h, "gems" if what.has("gems") else "energy"], "i_gem" if what.has("gems") else "i_energy", Kit.GOLD)
	g.hud.refresh()


func no_energy() -> void:
	_queue(func() -> void:
		var s := Sheet.new("Out of energy", false, "i_energy")
		s.add(Kit.para("One comes back every five minutes, also while the game is closed. The next in %s." % Kit.clock(Save.next_energy_in()), 16, Kit.INK))
		if Save.spin_free():
			s.add(Kit.button("Try your free spin", "gold", func() -> void: open("spin"), 18, "i_wheel"))
		if int(Save.d.recipe_day) != Save.today():
			s.add(Kit.button("Play today's recipe (no energy)", "gold", func() -> void: open("recipe"), 17, "i_calendar"))
		s.add(Kit.button("100 energy for 120 gems", "violet", func() -> void:
			if Save.buy_special("warp"):
				Audio.play("buy")
				s.close()
			else:
				open("shop"), 17, "i_gem"))
		var id: String = Catalog.PACKS[3].id
		if Store.price(id) != "":
			s.add(Kit.button("100 energy for %s" % Store.price(id), "violet", func() -> void:
				s.close()
				Store.buy(id), 17, "i_energy"))
		_show(s))


# ------------------------------------------------------------------ the daily spin
class Wheel extends Control:
	const COLORS := ["8038d6", "17b3a6", "e0563a", "2a63e0", "d13fb0", "e09a1f"]
	var turn := 0.0
	var glow := -1

	func _init() -> void:
		custom_minimum_size = Vector2(300, 316)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x / 2, 166)
		var R := 134.0
		draw_circle(c + Vector2(0, 6), R + 16, Color(0, 0, 0, 0.35), true, -1, true)
		draw_circle(c, R + 14, Color("a8641c"), true, -1, true)
		draw_circle(c, R + 11, Color("ffd27a"), true, -1, true)
		draw_circle(c, R + 4, Color("8a4c12"), true, -1, true)
		var n := Catalog.SPIN.size()
		for i in n:
			var a := turn + TAU * i / n - PI / 2 - PI / n
			var p := PackedVector2Array([c])
			for k in 17:
				p.append(c + Vector2.from_angle(a + TAU / n * k / 16.0) * R)
			var col := Color(COLORS[i] as String)
			draw_colored_polygon(p, col.lightened(0.35) if i == glow else col)
			draw_line(c, c + Vector2.from_angle(a) * R, Color("ffe3a0"), 2.5, true)
			var m := a + PI / n
			var x: Dictionary = Catalog.SPIN[i]
			var k: String = "gems" if x.has("gems") else ("coins" if x.has("coins") else "energy")
			var t: Texture2D = load("res://assets/icons/%s.png" % {"gems": "i_gem", "coins": "i_coin", "energy": "i_energy"}[k])
			draw_set_transform(c + Vector2.from_angle(m) * R * 0.64, m + PI / 2)
			draw_texture_rect(t, Rect2(-25, -34, 50, 50), false)
			var s := str(x[k])
			var w := Kit.body(900).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			draw_string_outline(Kit.body(900), Vector2(-w / 2, 36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 6, Color(0, 0, 0, 0.45))
			draw_string(Kit.body(900), Vector2(-w / 2, 36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE)
			draw_set_transform(Vector2.ZERO)
		for i in 24:
			draw_circle(c + Vector2.from_angle(TAU * i / 24.0) * (R + 8), 3.0, Color("fff6d8") if (i + int(Time.get_ticks_msec() / 350.0)) % 2 else Color("d98a2a"), true, -1, true)
		draw_circle(c, 27, Color("8a4c12"), true, -1, true)
		draw_circle(c, 24, Color("ffd27a"), true, -1, true)
		draw_circle(c, 15, Color("7a35d8"), true, -1, true)
		var y := c.y - R - 18
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 17, y), Vector2(c.x + 17, y), Vector2(c.x, y + 36)]), Color("fff3cf"))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 12, y + 3), Vector2(c.x + 12, y + 3), Vector2(c.x, y + 29)]), Color("e8364a"))


func spin() -> void:
	var s := Sheet.new("Daily spin", false, "i_wheel")
	var w := Wheel.new()
	s.add(w)
	var note := Kit.para("", 17, Kit.GOLD)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add(note)
	var b := Kit.button("", "gold")
	s.add(b)
	var odds := PackedStringArray()
	for x in Catalog.SPIN:
		var k: String = "gems" if x.has("gems") else ("coins" if x.has("coins") else "energy")
		odds.append("%d %s %d%%" % [x[k], k, x.odds])
	var o := Kit.para("Chances: " + ", ".join(odds), 13)
	o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add(o)
	var fresh := func() -> void:
		if not Save.spin_free() and not Catalog.paid_spins():
			b.text = "Next free spin in %s" % Kit.clock(Save.secs_to_midnight())
			b.icon = null
			b.disabled = true
			return
		b.text = "Spin for free" if Save.spin_free() else "Spin again for %d" % Catalog.SPIN_GEMS
		b.icon = null if Save.spin_free() else load("res://assets/icons/i_gem.png")
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 30)
		b.disabled = false
	fresh.call()
	b.pressed.connect(func() -> void:
		var i := Save.spin()
		if i < 0:
			g.hud.toast("You need %d gems for another spin" % Catalog.SPIN_GEMS, "i_gem")
			return
		b.disabled = true
		s.can_close = false
		w.glow = -1
		note.text = ""
		var n := Catalog.SPIN.size()
		var to := -TAU * i / n + randf_range(-0.36, 0.36) * TAU / n
		var from := fposmod(w.turn, TAU)
		w.turn = from
		var end := to + TAU * (6 if not Save.s.reduced else 1)
		while end < from + TAU:
			end += TAU
		var t := w.create_tween()
		var last := [0]
		t.tween_method(func(v: float) -> void:
			w.turn = v
			var step := int(v / (TAU / n))
			if step != last[0]:
				last[0] = step
				Audio.play("pick", 1.3, -9.0)
				Apple.tap(), from, end, 3.4 if not Save.s.reduced else 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
		t.tween_callback(func() -> void:
			w.glow = i
			s.can_close = true
			var x: Dictionary = Catalog.SPIN[i]
			note.text = "You won %s!" % ("%d gems" % x.gems if x.has("gems") else ("%d coins" % x.coins if x.has("coins") else "%d energy" % x.energy))
			Audio.play("level" if x.odds < 15 else "buy")
			Save.changed.emit()
			fresh.call()))
	_show(s)


# ------------------------------------------------------------------ the daily recipe
func recipe_intro() -> void:
	if g.recipe:
		var q := Sheet.new("Today's recipe", false, "i_calendar")
		q.add(Kit.para("Your place is kept until midnight.", 16, Kit.INK))
		q.add(Kit.button("Keep going", "gold", q.close))
		q.add(Kit.button("Start this recipe over", "violet", func() -> void:
			q.close()
			g.again_recipe()))
		q.add(Kit.button("Back to my workshop", "violet", func() -> void:
			q.close()
			g.leave_recipe()))
		_show(q)
		return
	var won := int(Save.d.recipe_day) == Save.today()
	var r := Recipe.today(Save.today())
	var s := Sheet.new("Today's recipe", false, "i_calendar")
	s.add(Turning.new(r.goal, 170))
	var p := Kit.para("Make: %s, within %d merges" % [Catalog.relic(r.goal), r.limit], 20, Kit.GOLD)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add(p)
	var d := Kit.para("A table of its own, the same for everyone today. It costs no energy, you see what comes next, and it can always be won.", 15)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add(d)
	if won:
		var t := Kit.para("Already won today. A new one comes in %s." % Kit.clock(Save.secs_to_midnight()), 16, Kit.GOOD)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(t)
	else:
		var c := CenterContainer.new()
		c.add_child(Kit.prize({"gems": 25, "coins": 100}, 32, 20))
		s.add(c)
	s.add(Kit.button("Play" if not won else "Play again for fun", "gold", func() -> void:
		s.close()
		g.open_recipe()))
	_show(s)


func recipe_end(won: bool, first: bool) -> void:
	var s := Sheet.new("Recipe complete" if won else "So close", false, "i_calendar")
	s.closed.connect(func() -> void:             # however it's closed, the finished recipe goes away
		if g.recipe:
			g.leave_recipe())
	if won:
		s.add(Turning.new(g.recipe.goal, 180))
		var p := Kit.para("%s, with %d merges to spare." % [Catalog.relic(g.recipe.goal), g.recipe.merges_left()] if g.recipe.merges_left() != 0 else "%s, with the very last merge." % Catalog.relic(g.recipe.goal), 18, Kit.INK)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add(p)
		if first:
			var c := CenterContainer.new()
			c.add_child(Kit.prize({"gems": 25, "coins": 100}, 34, 22))
			s.add(c)
		Audio.play("level")
	else:
		s.add(Kit.para("The merges ran out. Tip: gather five of a low tier before you merge, because five at once jump two tiers.", 16, Kit.INK))
		s.add(Kit.button("Try again", "gold", func() -> void:
			s.close()
			g.again_recipe()))
	s.add(Kit.button("Back to my workshop", "gold" if won else "violet", func() -> void:
		s.close()))
	_show(s)


func welcome_back() -> void:
	_queue(func() -> void:
		var s := Sheet.new("Welcome back", false, "i_heart")
		s.add(Kit.para("Your progress came along to the new workshop:", 16, Kit.INK))
		for x: Array in [["i_level", "Level %d, %d relics found" % [Save.level(), Save.d.found.size()]], ["i_trophy", "%s merges" % Kit.num(int(Save.d.merges))], ["i_gem", "%s gems and %s coins" % [Kit.num(int(Save.d.gems)), Kit.num(int(Save.d.coins))]]]:
			var h := Kit.hbox(10)
			h.add_child(Kit.icon(x[0], 36))
			h.add_child(Kit.label(x[1], 17))
			s.add(h)
		if Save.d.patron:
			s.add(Kit.para("There are no ads in this version at all. Because you once paid to remove them, your board has a gold rim.", 15, Kit.GOLD))
		s.add(Kit.para("New: drag across relics to merge, and carry any relic to a free square.", 15))
		s.add(Kit.button("Let's go", "gold", s.close))
		_show(s))


# ------------------------------------------------------------------ settings
func settings() -> void:
	var s := Sheet.new("Settings", true, "i_cog")
	var draw := func(me: Callable) -> void:
		var y := s.scroll.scroll_vertical
		s.clear()
		for x: Array in [["music", "Music"], ["sfx", "Sounds"]]:
			var h := Kit.hbox(10)
			var l := Kit.label(x[1], 17)
			l.custom_minimum_size.x = 90
			h.add_child(l)
			var sl := HSlider.new()
			sl.max_value = 1.0
			sl.step = 0.05
			sl.value = Save.s[x[0]]
			sl.custom_minimum_size.y = 40
			sl.value_changed.connect(func(v: float) -> void:
				Save.s[x[0]] = v
				Audio.apply()
				Save.keep_settings())
			sl.drag_ended.connect(func(_c: bool) -> void:
				if x[0] == "sfx":
					Audio.play("merge1"))
			h.add_child(Kit.grow(sl))
			s.add(h)
		s.add(Kit.label("Graphics", 20, Kit.GOLD, true))
		var gr := Kit.hbox(5)
		for k: String in ["auto"] + Gfx.LEVELS:
			var b := Kit.button(k.capitalize(), "gold" if Save.s.gfx == k else "slot", func() -> void:
				Gfx.pick(k)
				Save.keep_settings()
				me.call(me), 14)
			b.add_theme_stylebox_override("normal", Kit.box("gold" if Save.s.gfx == k else "slot", Vector4(4, 8, 4, 13)))
			b.add_theme_stylebox_override("hover", Kit.box("gold" if Save.s.gfx == k else "slot", Vector4(4, 8, 4, 13)))
			gr.add_child(Kit.grow(b))
		s.add(gr)
		s.add(Kit.para("Auto keeps the game at 40 frames a second or more.", 13))
		s.add(Kit.label("Comfort", 20, Kit.GOLD, true))
		for x: Array in [["haptics", "Vibration"], ["level_popups", "Level-up windows"], ["big_text", "Larger text"], ["marks", "Tier numbers on relics"], ["contrast", "High contrast"], ["reduced", "Less motion"], ["captions", "Captions for sounds"]] + ([["full", "Full screen"]] if OS.has_feature("pc") else []):
			var h := Kit.hbox(10)
			h.add_child(Kit.grow(Kit.label(x[1], 17)))
			var on: bool = Save.s[x[0]]
			var b := Kit.button("On" if on else "Off", "gold" if on else "slot", func() -> void:
				Save.s[x[0]] = not Save.s[x[0]]
				Save.keep_settings()
				if x[0] == "full":
					get_window().mode = Window.MODE_FULLSCREEN if Save.s.full else Window.MODE_WINDOWED
				for r: RelicView in g.table.relics.values():
					r.still = Save.s.reduced
				g.hud.refresh()
				g.hud._over.queue_redraw()
				me.call(me), 16)
			b.custom_minimum_size = Vector2(76, 50)
			h.add_child(b)
			s.add(h)
		s.add(Kit.label("Your game", 20, Kit.GOLD, true))
		s.add(Kit.para(_saved(), 15, Kit.INK))
		s.add(Kit.button("How to play", "violet", func() -> void: how(), 16))
		s.add(Kit.button("Restore purchases", "violet", Store.restore, 16))
		if Apple.games():
			s.add(Kit.button("Game Center", "violet", Apple.show_games, 16))
		s.add(Kit.button("Start over", "slot", func() -> void: start_over(), 16))
		s.add(Kit.button("Privacy", "slot", func() -> void: privacy(), 16))
		s.add(Kit.para("MergeWorks %s" % ProjectSettings.get_setting("application/config/version"), 13))
		s.scroll.set_deferred("scroll_vertical", y)
	draw.call(draw)
	_show(s)


func _saved() -> String:
	var t := "Your game is saved on this device after every move."
	match Cloud.state:
		"ready": t += " A copy is online too."
		"looking", "bringing": t += " Looking for your earlier progress."
		"waiting": t += " The online copy will follow when there's a connection." if Save.d.legacy == "done" else " There's no connection right now. If you played before, your earlier progress is safe and will be added once you're online."
		"unsure": t += " Your earlier progress couldn't be checked yet. It's safe, and the game keeps trying."
		"lost": t += ""
	if Save.d.legacy == "lost":
		t += " The sign-in from the earlier version no longer works, so that progress couldn't be brought over."
	return t


func how() -> void:
	var s := Sheet.new("How to play", false, "i_auto")
	for x: Array in [["t03", "Drag across three or more matching relics that touch, or tap them and press Merge."], ["t06", "Bigger is better: five at once jump two tiers, seven jump three."], ["i_up", "Carry any relic to a free square, for free. Use it to gather a big group."], ["i_energy", "A merge costs one energy. One comes back every five minutes."], ["i_book", "There are 68 relics. The game never leaves you without a merge."]]:
		var h := Kit.hbox(12)
		h.add_child(Kit.icon(x[0], 48))
		h.add_child(Kit.para(x[1], 16, Kit.INK))
		s.add(h)
	s.add(Kit.button("Got it", "gold", s.close))
	_show(s)


## The privacy policy, inside the game too: both stores ask for that. Keep it true to cloud.gd and store.gd,
## and the same as mediabattles.com/privacy/mergeworks, the address that both stores link to.
## The email address stands only there, so the two can't differ.
func privacy() -> void:
	var s := Sheet.new("Privacy", true)
	var android := OS.get_name() == "Android"
	var t := PackedStringArray(["MergeWorks is a Media Battles game, published by CleanSpace Corporation. It shows no ads, and has no tracking and no analytics. It never asks for your name, email, location, contacts or photos."])
	if android:
		t.append("Your game is saved on your phone and isn't sent to us. If backup is on in your phone's settings, Android keeps a copy in your own Google account, which we can't see.")
		t.append("Google Play handles purchases. The game only learns what was bought, so it can add it to your save. We never see your card.")
		t.append("To delete everything, remove the game. A backup is deleted in your Google account.")
	else:
		t.append("Your game is saved on your device. A copy is kept online under a random player number, so your progress isn't lost. It holds your progress and what you bought, and is stored with Google Firebase.")
		t.append("Apple handles purchases and Game Center. The game only learns what was bought. We never see your card.")
		if Cloud.uid != "":
			t.append("Your player number: %s. Send it along if you want your online copy deleted." % Cloud.uid)
	t.append("The full policy, and how to reach us: mediabattles.com/privacy/mergeworks")
	for x in t:
		s.add(Kit.para(x, 16, Kit.INK))
	s.add(Kit.button("Close", "gold", s.close))
	_show(s)


func start_over() -> void:
	var s := Sheet.new("Start over?")
	s.add(Kit.para("Your level, collection, coins and table go back to the beginning. Gems and everything you bought stay. This can't be undone.", 16, Kit.INK))
	s.add(Kit.button("Keep my game", "gold", s.close))
	s.add(Kit.button("Yes, start over", "slot", func() -> void:
		Save.reset()
		while is_open():
			var t := _stack[-1]
			t.close()
			_stack.erase(t)
		g.begin()
		g.hud.refresh()))
	_show(s)
