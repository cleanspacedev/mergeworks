class_name Sheet
extends Control
## A window over the table: a title, a way to close it, and whatever goes inside.

signal closed

var body := Kit.vbox(10)
var panel := PanelContainer.new()
var scroll := ScrollContainer.new()
var _dim := ColorRect.new()
var _tall := false
var _title: Label
var can_close := true
var _closing := false


func _init(title: String, tall := false, pic := "") -> void:
	_tall = tall
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.03, 0.015, 0.07, 0.68)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and can_close:
			close())
	add_child(_dim)
	panel.add_theme_stylebox_override("panel", Kit.box("panel", Vector4(20, 14, 11, 18), 40))
	add_child(panel)
	var v := Kit.vbox(10)
	panel.add_child(v)
	if title != "":
		var h := Kit.hbox(8)
		if pic != "":
			h.add_child(Kit.icon(pic, 42))
		_title = Kit.label(title, 27, Kit.GOLD, true)
		h.add_child(Kit.grow(_title))
		_title.clip_text = true
		var x := Kit.button("", "slot", func() -> void:
			if can_close:
				close())
		x.custom_minimum_size = Vector2(46, 46)
		x.draw.connect(func() -> void:
			var c := x.size / 2 - Vector2(0, 2)
			for s: float in [-1.0, 1.0]:
				x.draw_line(c + Vector2(-7, -7 * s), c + Vector2(7, 7 * s), Kit.INK, 3.0, true))
		x.tooltip_text = "Close"
		h.add_child(x)
		v.add_child(h)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 12
	v.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	var m := MarginContainer.new()        # room for the scroll bar beside the contents
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_right", 11)
	m.add_child(body)
	scroll.add_child(m)


func _ready() -> void:
	resized.connect(place)
	body.minimum_size_changed.connect(place)
	place()
	modulate.a = 0.0
	panel.pivot_offset = panel.size / 2
	panel.scale = Vector2.ONE * 0.94
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.14)
	t.tween_property(panel, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func place() -> void:
	var w := minf(size.x - 28.0, 500.0)
	var most := size.y - (110.0 if size.y > size.x else 40.0)
	var head := 0.0 if _title == null else 56.0
	var h := minf(most, body.get_combined_minimum_size().y + head + 36.0) if not _tall else most
	panel.size = Vector2(w, h)
	panel.position = ((size - panel.size) / 2.0).round()
	panel.pivot_offset = panel.size / 2


func add(c: Control) -> Control:
	body.add_child(c)
	return c


func clear() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED     # no second press while it fades
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.1)
	t.tween_callback(queue_free)
	# The dark part keeps taking touches until it's gone. Otherwise the tap that closes a window also presses the button behind it.
