class_name Hud
extends Control
## What's on screen around the table. It asks play.gd to do things and shows how they went.

signal tool(id: String)
signal nav(id: String)
signal merge_pressed

const TOOLS := [["summon", "i_summon", "Summon"], ["dup", "i_dup", "Copy"], ["clear", "i_clear", "Clear"], ["shuffle", "i_shuffle", "Shuffle"], ["power", "i_power", "Pair"], ["wild", "wild", "Wild"], ["bomb", "i_bomb", "Bomb"], ["up", "i_up", "Lift"]]
const NAV := [["collection", "i_book", "Collection"], ["quests", "i_quest", "Quests"], ["recipe", "i_calendar", "Recipe"], ["spin", "i_wheel", "Spin"], ["shop", "i_chest", "Shop"], ["settings", "i_cog", "Settings"]]

var board_rect := Rect2()
var wide := false
var recipe: Recipe = null
var armed := ""
var marks: Callable                    # draws tier numbers over the relics when that setting is on
var _top := Kit.hbox(6)
var _pill := {}
var _level: Button
var _lvl_text: Label
var _strip := PanelContainer.new()
var _strip_text: Label
var _strip_bar: ProgressBar
var _strip_num: Label
var _tools := GridContainer.new()
var _tool := {}
var _nav := GridContainer.new()
var _navb := {}
var _merge: Button
var _info := PanelContainer.new()
var _info_row := Kit.hbox(10)
var _rcp := PanelContainer.new()
var _rcp_left: Label
var _rcp_next := Kit.hbox(2)
var _rcp_goal: TextureRect
var _rcp_text: Label
var _toasts := Kit.vbox(6)
var _cap: Label
var _over := Control.new()
var _back := Panel.new()
var shade: ShaderMaterial
var _shown := {"energy": -1.0, "coins": -1.0, "gems": -1.0}
var _info_key := ""
var _info_at := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(func() -> void:
		if marks.is_valid():
			marks.call(_over))
	add_child(_over)
	_back.add_theme_stylebox_override("panel", Kit.pill(Vector4.ZERO, 22, Color(0.06, 0.04, 0.12, 0.82)))
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_build()
	Save.changed.connect(refresh)
	Audio.caption.connect(_caption)
	resized.connect(layout)
	layout()
	refresh()


func _build() -> void:
	add_child(_top)
	_level = Button.new()
	_level.flat = true
	_level.focus_mode = Control.FOCUS_NONE
	_level.icon = load("res://assets/icons/i_level.png")
	_level.expand_icon = true
	_level.custom_minimum_size = Vector2(58, 58)
	_level.pressed.connect(func() -> void:
		Audio.pick(0)
		nav.emit("level"))
	for k: String in ["normal", "hover", "pressed"]:
		_level.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_lvl_text = Kit.label("1", 19, Kit.INK, true)
	_lvl_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lvl_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lvl_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lvl_text.add_theme_constant_override("outline_size", 8)
	_lvl_text.add_theme_color_override("font_outline_color", Color("2a1156"))
	_level.add_child(_lvl_text)
	_level.tooltip_text = "Your level and workshop"
	_top.add_child(_level)
	for k: Array in [["energy", "i_energy"], ["coins", "i_coin"], ["gems", "i_gem"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.y = 46
		for s: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, Kit.pill(Vector4(0, 0, 0, 0)))
		b.pressed.connect(func() -> void:
			Audio.pick(0)
			nav.emit("shop" if k[0] != "coins" else "level"))
		var h := Kit.hbox(4)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		h.add_child(Kit.icon(k[1], 34))
		var v := Kit.vbox(-6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := Kit.label("0", 18, Kit.INK, false, 900)
		v.add_child(l)
		var sub: Label = null
		if k[0] == "energy":
			sub = Kit.label("", 11, Kit.SOFT)
			v.add_child(sub)
		h.add_child(v)
		b.add_child(h)
		_top.add_child(b)
		_pill[k[0]] = [b, l, sub]

	_strip.add_theme_stylebox_override("panel", Kit.pill(Vector4(14, 1, 14, 2), 14, Color(0.06, 0.04, 0.12, 0.72)))
	var sh := Kit.hbox(8)
	_strip_text = Kit.label("", 15, Kit.GOLD, true)
	_strip_bar = Kit.bar(0.0, 12)
	_strip_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.grow(_strip_bar)
	_strip_num = Kit.label("", 13, Kit.SOFT)
	sh.add_child(_strip_text)
	sh.add_child(_strip_bar)
	sh.add_child(_strip_num)
	_strip.add_child(sh)
	_strip.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			nav.emit("collection"))
	add_child(_strip)

	_rcp.add_theme_stylebox_override("panel", Kit.box("card_on", Vector4(12, 6, 8, 8), 28))
	var rh := Kit.hbox(8)
	_rcp_goal = Kit.icon("t07", 56)
	rh.add_child(_rcp_goal)
	var rv := Kit.vbox(-2)
	_rcp_text = Kit.label("", 17, Kit.GOLD, true)
	_rcp_left = Kit.label("", 14)
	rv.add_child(_rcp_text)
	rv.add_child(_rcp_left)
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rh.add_child(Kit.grow(rv))
	var nx := Kit.vbox(-4)
	nx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nx.add_child(Kit.label("Next", 12, Kit.SOFT))
	nx.add_child(_rcp_next)
	rh.add_child(nx)
	_rcp.add_child(rh)
	_rcp.visible = false
	add_child(_rcp)

	_info.add_theme_stylebox_override("panel", Kit.pill(Vector4(18, 2, 20, 3), 22, Color(0.06, 0.04, 0.12, 0.78)))
	_info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_info.add_child(_info_row)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	_merge = Kit.button("", "gold", func() -> void: merge_pressed.emit(), 21)
	_merge.visible = false
	add_child(_merge)

	for g: GridContainer in [_tools, _nav]:
		g.add_theme_constant_override("h_separation", 5)
		g.add_theme_constant_override("v_separation", 6)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(g)
	for t: Array in TOOLS:
		var b := _slot(t[1], t[2], 38)
		b.pressed.connect(func() -> void: tool.emit(t[0]))
		_tools.add_child(b)
		_tool[t[0]] = b
	for t: Array in NAV:
		var b := _slot(t[1], t[2], 36)
		for k: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void:
			Audio.pick(0)
			nav.emit(t[0]))
		_nav.add_child(b)
		_navb[t[0]] = b

	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_toasts)
	_cap = Kit.label("", 15)
	_cap.add_theme_stylebox_override("normal", Kit.pill(Vector4(14, 4, 14, 4)))
	_cap.visible = false
	add_child(_cap)


func _slot(pic: String, text: String, px: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = text
	for k: Array in [["normal", "slot"], ["hover", "slot"], ["pressed", "slot_on"], ["disabled", "slot"]]:
		b.add_theme_stylebox_override(k[0], Kit.box(k[1], Vector4(0, 0, 0, 0), 32))
	var v := Kit.vbox(-3)
	v.name = "V"
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var i := Kit.icon(pic, px)
	i.name = "I"
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(i)
	var l := Kit.label(text, 12, Kit.INK, false, 800)
	l.name = "L"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	b.add_child(v)
	var d := Kit.label("", 12, Color.WHITE, false, 900)          # a red dot with a number
	d.name = "D"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("e8364a")
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	d.add_theme_stylebox_override("normal", sb)
	d.visible = false
	b.add_child(d)
	b.resized.connect(func() -> void: d.position = Vector2(b.size.x / 2 + 6, 0))
	return b


static func inset() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4(0, 6, 0, 8)
	var s := DisplayServer.get_display_safe_area()
	var w := Vector2(DisplayServer.window_get_size())
	return Vector4(s.position.x / w.x, s.position.y / w.y, 1.0 - s.end.x / w.x, 1.0 - s.end.y / w.y)


func layout() -> void:
	wide = size.x > size.y * 1.05
	var i := inset()
	if OS.has_feature("mobile"):
		i = Vector4(i.x * size.x, i.y * size.y, i.z * size.x, i.w * size.y)
	var in_recipe := recipe != null
	if wide:
		var w := clampf(size.x * 0.36, 400.0, 470.0)
		var x := maxf(i.x, 0.0) + 22.0
		_top.position = Vector2(x, 16 + i.y)
		_top.size = Vector2(w, 60)
		_strip.position = Vector2(x + 4, 84 + i.y)
		_strip.size = Vector2(w - 8, 24)
		_rcp.position = Vector2(x, 82 + i.y)
		_rcp.size = Vector2(w, 74)
		_cells(4, 3, w)
		var y := size.y - i.w - 16
		_nav.size = Vector2(w, 150)
		_nav.position = Vector2(x, y - 150)
		_tools.size = Vector2(w, 158)
		_tools.position = Vector2(x, y - 150 - 176)
		_info_at = Vector2(x + w / 2, _tools.position.y - 56)
		_merge.size = Vector2(w - 40, 64)
		_merge.position = Vector2(x + 20, _tools.position.y - 88)
		var bx := x + w + 16.0
		board_rect = Rect2(bx, 14 + i.y, size.x - bx - maxf(i.z, 0.0) - 18.0, size.y - 28 - i.y - i.w)
	else:
		var w := minf(size.x - 16.0, 640.0)
		var x := (size.x - w) / 2.0
		_top.position = Vector2(x, 6 + i.y)
		_top.size = Vector2(w, 60)
		_strip.position = Vector2(x + 8, 70 + i.y)
		_strip.size = Vector2(w - 16, 24)
		_rcp.position = Vector2(x, 70 + i.y)
		_rcp.size = Vector2(w, 74)
		_cells(8, 6, w)
		var y := size.y - i.w - 4
		_nav.size = Vector2(w, 66)
		_nav.position = Vector2(x, y - 66)
		_tools.size = Vector2(w, 80)
		_tools.position = Vector2(x, y - 66 - 86)
		_info_at = Vector2(size.x / 2, _tools.position.y - 40)
		_merge.size = Vector2(minf(w - 60, 420), 62)
		_merge.position = Vector2((size.x - _merge.size.x) / 2, _tools.position.y - 71)
		var t := (150.0 if in_recipe else 100.0) + i.y
		board_rect = Rect2(4, t, size.x - 8, _tools.position.y - 74 - t)
	_toasts.position = Vector2(board_rect.position.x + 20, board_rect.position.y + 10)
	_toasts.size = Vector2(board_rect.size.x - 40, 10)
	_cap.position = Vector2(board_rect.position.x + 14, board_rect.end.y - 40)
	_place_info()
	_back.position = _nav.position - Vector2(0, 2)
	_back.size = Vector2(_nav.size.x, _nav.size.y + 4)
	if shade:
		shade.set_shader_parameter("clear", Vector4(board_rect.position.x / size.x, board_rect.position.y / size.y, board_rect.end.x / size.x, board_rect.end.y / size.y))
	_strip.visible = not in_recipe
	_rcp.visible = in_recipe
	_tools.visible = not in_recipe


func _cells(a: int, b: int, w: float) -> void:
	_tools.columns = a
	_nav.columns = b
	for c in _tools.get_children():
		(c as Control).custom_minimum_size = Vector2(floorf((w - 5 * (a - 1)) / a), 76)
	for c in _nav.get_children():
		(c as Control).custom_minimum_size = Vector2(floorf((w - 5 * (b - 1)) / b), 64)
	_tools.size = Vector2.ZERO
	_nav.size = Vector2.ZERO


func _process(delta: float) -> void:
	for k: String in _shown:                # numbers roll to their new value
		var to := float(Save.d[k])
		if _shown[k] < 0.0:
			_shown[k] = to
		if absf(to - _shown[k]) > 0.01:
			_shown[k] = move_toward(_shown[k], to, maxf(absf(to - _shown[k]) * delta * 7.0, delta * 30.0))
		var t := Kit.num(roundi(_shown[k]))
		(_pill[k][1] as Label).text = t if k != "energy" else "%s/%d" % [t, int(Save.d.max_energy)]
	var full := int(Save.d.energy) >= int(Save.d.max_energy)
	(_pill.energy[2] as Label).text = "Full" if full else "+1 in " + Kit.clock(Save.next_energy_in())
	if Save.s.marks:
		_over.queue_redraw()


func refresh() -> void:
	if _lvl_text == null:
		return
	_lvl_text.text = str(Save.level())
	var c := Catalog.chapter(maxi(1, int(Save.d.highest)))
	var ch := Catalog.CHAPTERS[c]
	var n := 0
	for t: int in Save.d.found:
		if t >= int(ch.from) and t <= int(ch.to):
			n += 1
	_strip_text.text = ch.name
	_strip_num.text = "%d of %d found" % [n, int(ch.to) - int(ch.from) + 1]
	_strip_bar.value = n / float(int(ch.to) - int(ch.from) + 1)
	for t: Array in TOOLS:
		var b: Button = _tool[t[0]]
		var l: Label = b.get_node("V/L")
		var ok := true
		if t[0] in ["wild", "bomb", "up"]:
			var have := int(Save.d[t[0]])
			l.text = t[2] if have == 0 else "x%d" % have
			ok = have > 0
		elif t[0] == "power" and int(Save.d.power) > 0:
			l.text = "x%d left" % int(Save.d.power)
		elif t[0] == "shuffle" and int(Save.d.shuffle_day) != Save.today():
			l.text = "Free"
			l.add_theme_color_override("font_color", Kit.GOOD)
		else:
			l.text = str(Catalog.COST[t[0]])
			ok = int(Save.d.coins) >= int(Catalog.COST[t[0]])
			l.add_theme_color_override("font_color", Kit.GOLD)
		(b.get_node("V") as Control).modulate = Color.WHITE if ok else Color(0.62, 0.58, 0.72, 0.8)
	_dot("quests", Save.waiting())
	_dot("spin", 1 if Save.spin_free() else 0)
	_dot("recipe", 1 if int(Save.d.recipe_day) != Save.today() else 0)
	if recipe:
		_rcp_goal.texture = load("res://assets/icons/t%02d.png" % recipe.goal)
		_rcp_text.text = "Make: %s" % Catalog.relic(recipe.goal)
		_rcp_left.text = "%d merges left" % recipe.merges_left() if recipe.merges_left() != 1 else "Last merge"
		_rcp_left.add_theme_color_override("font_color", Kit.BAD if recipe.merges_left() <= 3 else Kit.INK)
		for x in _rcp_next.get_children():
			x.queue_free()
		for t in recipe.upcoming(5):
			_rcp_next.add_child(Kit.relic_icon(t, 28))


func _dot(id: String, n: int) -> void:
	var d: Label = _navb[id].get_node("D")
	d.visible = n > 0
	d.text = str(n)


func arm(id: String) -> void:
	armed = id
	for k: String in _tool:
		for s: String in ["normal", "hover"]:
			(_tool[k] as Button).add_theme_stylebox_override(s, Kit.box("slot_on" if k == id else "slot", Vector4(0, 0, 0, 0), 32))


## The line under the board: what to do next, or what's picked.
func info(text: String, tier := -1, sub := "") -> void:
	var key := "%s|%d|%s" % [text, tier, sub]
	if key == _info_key:
		return
	_info_key = key
	for c in _info_row.get_children():
		_info_row.remove_child(c)
		c.queue_free()
	if tier >= 0:
		_info_row.add_child(Kit.relic_icon(tier, 52))
	var v := Kit.vbox(-3)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_place_info.call_deferred()
	v.add_child(Kit.label(text, 19 if tier >= 0 else 16, Kit.GOLD if tier >= 0 else Kit.INK, tier >= 0))
	if sub != "":
		v.add_child(Kit.label(sub, 14, Kit.SOFT))
	_info_row.add_child(v)


func _place_info() -> void:
	_info.size = Vector2.ZERO
	_info.position = (_info_at - _info.get_combined_minimum_size() / 2).round()


func offer_merge(n: int, tier: int) -> void:
	_merge.visible = tier > 0
	_info.visible = tier <= 0
	if tier > 0:
		var known: bool = Save.d.found.has(tier) or recipe != null
		_merge.text = "Merge %d: %s" % [n, Catalog.relic(tier) if known else "something new"]
		_merge.icon = load("res://assets/icons/t%02d.png" % tier) if known else null
		_merge.expand_icon = true
		_merge.add_theme_constant_override("icon_max_width", 44)


func toast(text: String, pic := "", c := Kit.INK) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.pill(Vector4(14, 5, 20, 5)))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := Kit.hbox(8)
	if pic != "":
		h.add_child(Kit.icon(pic, 32))
	var l := Kit.label(text, 16, c, false, 800)
	var room := size.x - 110.0
	if l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.size(16)).x > room:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # long ones take a second line
		l.custom_minimum_size.x = room
	h.add_child(l)
	p.add_child(h)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 3:
		var o := _toasts.get_child(0)
		_toasts.remove_child(o)
		o.queue_free()
	p.modulate.a = 0.0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.15)
	t.tween_interval(1.7 + text.length() * 0.025)
	t.tween_property(p, "modulate:a", 0.0, 0.35)
	t.tween_callback(p.queue_free)


## Coins and names that rise from a square.
func floater(at: Vector2, text: String, pic := "", px := 20, c := Kit.INK) -> void:
	var h := Kit.hbox(3)
	if pic != "":
		h.add_child(Kit.icon(pic, px + 8))
	var l := Kit.label(text, px, c, px > 24, 900)
	l.add_theme_constant_override("outline_size", 9)
	l.add_theme_color_override("font_outline_color", Color("1a0f33"))
	h.add_child(l)
	add_child(h)
	h.reset_size()
	h.position = at - h.size / 2
	h.position.x = clampf(h.position.x, 8, size.x - h.size.x - 8)
	var t := h.create_tween()
	t.tween_property(h, "position:y", h.position.y - 62, 0.95).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(h, "modulate:a", 0.0, 0.35).set_delay(0.65)
	t.tween_callback(h.queue_free)


func _caption(t: String) -> void:
	if not Save.s.captions:
		return
	_cap.text = "[ %s ]" % t
	_cap.visible = true
	_cap.reset_size()
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void: _cap.visible = false)
