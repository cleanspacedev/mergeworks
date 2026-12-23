extends Node
## Renders the flat icons the menus use from the models:  res://tests/icons.tscn  [names]
func _ready() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(200, 200); vp.transparent_bg = true; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_8X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0)
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/tex/room.hdr"); sky.sky_material = pm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.ambient_light_energy = 1.1
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42, -30, 0); l.light_color = Color("#fff0d8"); l.light_energy = 1.7; vp.add_child(l)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 0.98; c.position = Vector3(0, 0, 5); vp.add_child(c)
	var m := MeshInstance3D.new(); m.rotation_degrees = Vector3(8, -14, 0); vp.add_child(m)
	var want := OS.get_cmdline_user_args(); DirAccess.make_dir_recursive_absolute("res://assets/icons")
	for f in DirAccess.get_files_at("res://assets/relics"):
		var n := f.get_basename()
		if not f.ends_with(".glb") or n in ["board", "tile"] or (want.size() > 0 and not n in want): continue
		m.mesh = Mats.mesh(n)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://assets/icons/%s.png" % n)
	get_tree().quit()
