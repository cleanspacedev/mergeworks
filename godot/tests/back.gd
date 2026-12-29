extends Node
## Android's Back button, by touch and with the notices the phone sends:  godot --headless --path . res://tests/back.tscn
var g: Node
var bad := 0
func ok(c: bool, what: String) -> void:
	print("  ok      " if c else "  FAILED  ", what); bad += 0 if c else 1
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func tap(c: Control) -> void:
	var at := get_viewport().get_screen_transform() * (c.global_position + c.size / 2)
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new(); e.position = at; e.pressed = down; Input.parse_input_event(e)
	Input.flush_buffered_events(); await wait(0.4)
func back(times := 1) -> void:
	for i in times: get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.5)
func shown() -> Array: return g.menus._stack.map(func(s: Sheet) -> String: return s._title.text if s._title else "small window")
func _ready() -> void:
	Save.d = Save.blank(); Save.d.energy_at = Save.now(); Save.d.tutorial = 99; Save.d.last_day = Save.today()
	g = load("res://scenes/main.tscn").instantiate(); add_child(g); g.stay = true; await wait(0.6)
	var shop: Control = g.hud._nav.get_child(4)
	await tap(shop); ok(shown() == ["Shop"], "a tap opens the shop"); await back(); ok(shown().is_empty() and not g.left, "Back closes it and stays in the game")
	await tap(shop); await back(2); ok(shown().is_empty() and not g.left, "the same press told twice only closes the shop")
	g.menus.discovered(5); await wait(0.4); ok(shown().size() == 1, "a new relic shows"); await tap(shop); ok(shown().is_empty(), "a tap beside it closes it, and doesn't press the shop button behind it")
	await tap(shop); ok(shown() == ["Shop"], "the next tap does"); await back(); ok(shown().is_empty() and not g.left, "and Back closes the shop, not the game")
	g.menus.discovered(6); g.menus.leveled(4); await wait(0.4); await back(); ok(shown().size() == 1 and not g.left, "Back shows the window that was waiting"); await back(); ok(shown().is_empty() and not g.left, "and closes that too")
	g.open_recipe(); await wait(0.3); await back(); ok(shown().size() == 1 and not g.left, "Back in a recipe asks first"); await back(); ok(g.recipe != null and shown().is_empty(), "and again goes on with it"); g.leave_recipe()
	g.use_tool("clear"); Save.d.coins = 500; g.use_tool("clear"); ok(g.armed == "clear", "a tool is in hand"); await back(); ok(g.armed == "" and not g.left, "Back puts it down")
	await back(); ok(g.left, "Back from the workshop leaves the game")
	print("%d failed" % bad); get_tree().quit(1 if bad else 0)
