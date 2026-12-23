extends Node3D
## Pictures of every model on one page:  godot --path . res://tests/sheet.tscn -- out.png [first] [count] [columns]
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var names := PackedStringArray()
	for f in DirAccess.get_files_at("res://assets/relics"):
		if f.ends_with(".glb"): names.append(f.get_basename())
	names.sort()
	var first := int(a[1]) if a.size() > 1 else 0
	var count := int(a[2]) if a.size() > 2 else names.size()
	var cols := int(a[3]) if a.size() > 3 else 10
	names = names.slice(first, first + count)
	var rows := ceili(names.size() / float(cols))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("#1c1430")
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/tex/room.hdr"); sky.sky_material = pm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-48, -32, 0); l.light_color = Color("#ffe2b8"); l.light_energy = 1.5; add_child(l)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = rows; c.position = Vector3(cols / 2.0, -rows / 2.0, 6); add_child(c)
	get_window().size = Vector2i(cols, rows) * (1000 / cols)
	for i in names.size():
		var m := MeshInstance3D.new(); m.mesh = Mats.mesh(names[i]); m.position = Vector3(i % cols + 0.5, -(i / cols) - 0.5, 0); m.rotation_degrees = Vector3(8, -14, 0); add_child(m)
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
