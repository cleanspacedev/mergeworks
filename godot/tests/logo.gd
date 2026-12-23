extends Node
## Renders the app's own icon from the game's models:  res://tests/logo.tscn, then python3 tools/store.py
## Three crystals becoming one gem, as they do in the game.
const S := 1024
func shot(big: String, back: bool, file: String, sz := S) -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(sz, sz); vp.transparent_bg = not back; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_8X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#1a1035")
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/tex/room.hdr"); sky.sky_material = pm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -32, 0); l.light_color = Color("#ffe9c4"); l.light_energy = 1.9; vp.add_child(l)
	var o := OmniLight3D.new(); o.position = Vector3(1.6, -0.5, 1.2); o.light_color = Color("#9a6bff"); o.light_energy = 5.0; o.omni_range = 5.0; vp.add_child(o)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 2.0; c.position = Vector3(0, 0, 6); vp.add_child(c)
	if back:
		var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2.1, 2.1); q.mesh = qm; q.position.z = -2.0
		var sm := ShaderMaterial.new(); var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode unshaded; void fragment(){ vec2 p=(UV-.5)*2.; float r=length(p-vec2(0.,-.06)); float a=atan(p.y+.06,p.x); float rays=.5+.5*sin(a*14.); vec3 c=mix(vec3(.16,.06,.5),vec3(.012,.005,.05),smoothstep(.1,1.2,r)); c+=vec3(1.,.42,.08)*exp(-r*r*3.2)*.5; c+=vec3(.9,.5,.25)*smoothstep(.45,.8,rays)*.05*smoothstep(1.25,.4,r); ALBEDO=c; }"
		sm.shader = sh; q.material_override = sm; vp.add_child(q)
	for d: Array in [[big, Vector3(0, 0.2, 0), 1.62, Vector3(8, -14, 0)], ["t04", Vector3(-0.6, -0.5, 1.5), 0.68, Vector3(8, 14, 16)], ["t04", Vector3(0, -0.64, 1.7), 0.72, Vector3(8, -10, 0)], ["t04", Vector3(0.6, -0.5, 1.5), 0.68, Vector3(8, -20, -16)]]:
		var m := MeshInstance3D.new(); m.mesh = Mats.mesh(d[0]); m.position = d[1]; m.scale = Vector3.ONE * d[2]; m.rotation_degrees = d[3]; vp.add_child(m)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(file); vp.queue_free()
func _ready() -> void:
	await shot("t05", true, "res://assets/ui/icon.png")
	await shot("t05", false, "res://tools/store/front.png")
	get_tree().quit()
