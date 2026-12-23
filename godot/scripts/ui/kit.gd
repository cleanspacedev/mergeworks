class_name Kit
extends RefCounted
## The look of the menus: type, colors, buttons.

const TITLE := preload("res://assets/fonts/Philosopher-Bold.ttf")
const BODY := preload("res://assets/fonts/Nunito.ttf")
const INK := Color("fdf3df")
const SOFT := Color("bfb2dc")
const GOLD := Color("ffd27a")
const DARK := Color("3a1f05")
const GOOD := Color("8df0a8")
const BAD := Color("ff9a8f")

static var _heavy: Dictionary = {}


static func body(weight := 700) -> Font:
	if not _heavy.has(weight):
		var f := FontVariation.new()
		f.base_font = BODY
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_heavy[weight] = f
	return _heavy[weight]


static func size(n: int) -> int:
	return roundi(n * (1.22 if Save.s.big_text else 1.0))


static func pill(inside := Vector4(6, 2, 10, 2), r := 24, c := Color(0.075, 0.05, 0.15, 0.93)) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(r)
	b.border_color = Color("7b5cae")
	b.set_border_width_all(2)
	b.shadow_color = Color(0, 0, 0, 0.4)
	b.shadow_size = 4
	b.shadow_offset = Vector2(0, 2)
	b.content_margin_left = inside.x
	b.content_margin_top = inside.y
	b.content_margin_right = inside.z
	b.content_margin_bottom = inside.w
	return b


static func box(n: String, inside := Vector4(14, 10, 14, 12), _edge := 0) -> StyleBoxTexture:
	var edge: int = {"panel": 34, "card": 26, "card_on": 26, "slot": 28, "slot_on": 28}.get(n, 31)
	var b := StyleBoxTexture.new()
	b.texture = load("res://assets/ui/%s.png" % n)
	b.set_texture_margin_all(edge)
	b.expand_margin_left = 6
	b.expand_margin_right = 6
	b.expand_margin_top = 6
	b.expand_margin_bottom = 6
	b.content_margin_left = inside.x
	b.content_margin_top = inside.y
	b.content_margin_right = inside.z
	b.content_margin_bottom = inside.w
	return b


static func label(t: String, px := 16, c := INK, title := false, weight := 700) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", TITLE if title else body(weight))
	l.add_theme_font_size_override("font_size", size(px))
	l.add_theme_color_override("font_color", Color.WHITE if Save.s.contrast and c == SOFT else c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func para(t: String, px := 15, c := SOFT) -> Label:
	var l := label(t, px, c, false, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func icon(n: String, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load("res://assets/icons/%s.png" % n)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


static func relic_icon(t: int, px: float) -> TextureRect:
	return icon("t%02d" % t if t > 0 else "wild", px)


static func button(t: String, kind := "gold", f := Callable(), px := 18, pic := "") -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", body(900))
	b.add_theme_font_size_override("font_size", size(px))
	var ink := DARK if kind == "gold" else INK
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color("8b80a8"))
	b.add_theme_stylebox_override("normal", box(kind, Vector4(18, 8, 18, 13)))
	b.add_theme_stylebox_override("hover", box(kind, Vector4(18, 8, 18, 13)))
	b.add_theme_stylebox_override("pressed", box(kind + "_on" if kind in ["gold", "violet"] else kind, Vector4(18, 10, 18, 11)))
	b.add_theme_stylebox_override("disabled", box("dim", Vector4(18, 8, 18, 13)))
	if pic != "":
		b.icon = load("res://assets/icons/%s.png" % pic)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", size(px) + 12)
		b.add_theme_constant_override("h_separation", 6)
	b.custom_minimum_size.y = 50
	if f.is_valid():
		b.pressed.connect(func() -> void:
			Audio.pick(0)
			Apple.tap()
			f.call())
	return b


static func hbox(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func vbox(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func card(on := false, inside := Vector4(12, 10, 12, 10)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box("card_on" if on else "card", inside, 28))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func bar(v: float, h := 16.0, kind := "fill") -> Control:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.001
	p.value = v
	p.custom_minimum_size.y = h
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: Array in [["background", "bar"], ["fill", kind]]:
		var b := StyleBoxFlat.new()
		b.set_corner_radius_all(int(h / 2.0))
		b.bg_color = Color("0f0a1d") if k[1] == "bar" else (Color("ffb347") if kind == "fill" else Color("9a75ff"))
		b.border_color = Color("4a3a78") if k[1] == "bar" else Color("ffe3a0") if kind == "fill" else Color("cdb9ff")
		b.set_border_width_all(1)
		b.anti_aliasing = true
		p.add_theme_stylebox_override(k[0], b)
	return p


static func num(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 100000:
		return "%dK" % (n / 1000)
	var s := str(n)
	return s if n < 1000 else s.left(-3) + "," + s.right(3)


static func clock(secs: int) -> String:
	if secs >= 3600:
		return "%d:%02d:%02d" % [secs / 3600, secs / 60 % 60, secs % 60]
	return "%d:%02d" % [secs / 60, secs % 60]


## The prize as small pictures with numbers.
static func prize(what: Dictionary, px := 26, fs := 17) -> HBoxContainer:
	var h := hbox(4)
	for k: String in what:
		if k in ["gems", "coins", "energy"] and int(what[k]) > 0:
			h.add_child(icon({"gems": "i_gem", "coins": "i_coin", "energy": "i_energy"}[k], px))
			h.add_child(label(num(int(what[k])), fs, INK, false, 900))
			h.add_child(gap(4))
	return h
