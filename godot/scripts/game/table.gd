class_name Table
extends Node3D
## Everything on the workbench that you can see: the board, the relics, light, sparks. It only shows;
## the rules are in board.gd and the player's turns in play.gd.

const N := Board.N
const TILT := 67.0                     # how steeply the camera looks down
const FOV := 24.0

var cam := Camera3D.new()
var _round := 0                        # goes up when another table is shown
var relics := {}                       # cell -> RelicView
var tiles: Array[MeshInstance3D] = []
var env := Environment.new()
var sun := DirectionalLight3D.new()
var _frame: MeshInstance3D
var _acc: Array[OmniLight3D] = []
var _candles: Array[OmniLight3D] = []
var _flash := OmniLight3D.new()
var _tint := [Color.WHITE, Color.WHITE]
var _want := [Color.WHITE, Color.WHITE]
var _shake := 0.0
var _cam_at := Transform3D()
var _sprites: Array[MeshInstance3D] = []
var _bursts: Array[CPUParticles3D] = []
var _b := 0
var _props := Node3D.new()
var _dust: CPUParticles3D
var _tile_glow := PackedFloat32Array()
var _tile_want := PackedFloat32Array()
var _time := 0.0
var _rect := Rect2()


func _ready() -> void:
	_light()
	_bench()
	_effects()
	Gfx.env = env
	Gfx.sun = sun
	Gfx.changed.connect(_quality)
	Gfx.apply()
	chapter(0, true)


static func spot(i: int) -> Vector3:
	return Vector3(i % N - (N - 1) / 2.0, 0.0, i / N - (N - 1) / 2.0)


# ------------------------------------------------------------------ the scene
func _light() -> void:
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = preload("res://assets/tex/room.hdr")
	var sky := Sky.new()
	sky.sky_material = pm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a0714")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.6
	env.ssr_max_steps = 48
	env.fog_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-54, -38, 0)
	sun.light_color = Color("ffe3bd")
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.light_angular_distance = 1.2
	add_child(sun)
	for p: Vector3 in [Vector3(-5.2, 2.6, -4.6), Vector3(5.2, 2.6, 4.8)]:
		var l := OmniLight3D.new()
		l.position = p
		l.omni_range = 9.5
		l.light_energy = 3.2
		l.omni_attenuation = 1.1
		add_child(l)
		_acc.append(l)
	_flash.omni_range = 4.5
	_flash.light_energy = 0.0
	add_child(_flash)
	cam.fov = FOV
	cam.far = 90.0
	add_child(cam)
	cam.make_current()


func _bench() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = preload("res://assets/tex/bench.png")
	m.normal_enabled = true
	m.normal_texture = preload("res://assets/tex/bench_n.png")
	m.normal_scale = 0.8
	m.roughness_texture = preload("res://assets/tex/bench_r.png")
	m.roughness = 1.0
	m.metallic_specular = 0.35
	m.albedo_color = Color(0.44, 0.38, 0.5)
	m.uv1_scale = Vector3(3, 3, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var q := PlaneMesh.new()
	q.size = Vector2(44, 44)
	q.material = m
	var b := MeshInstance3D.new()
	b.mesh = q
	b.position = Vector3(1.3, -0.47, 1.1)
	add_child(b)
	_frame = MeshInstance3D.new()
	_frame.mesh = Mats.mesh("board")
	add_child(_frame)
	_tile_glow.resize(Board.CELLS)
	_tile_want.resize(Board.CELLS)
	for i in Board.CELLS:
		var t := MeshInstance3D.new()
		t.mesh = Mats.mesh("tile")
		t.position = spot(i) + Vector3(0, 0.02, 0)
		t.rotation_degrees.y = [0, 90, 180, 270][(i * 7 + i / N) % 4]
		t.set_instance_shader_parameter("hue", Color(1.3, 1.24, 1.4) if (i + i / N) % 2 else Color(0.8, 0.78, 0.9))
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
		tiles.append(t)
	add_child(_props)
	# what lies around the board: name, place, size, turn, lean
	for p: Array in [
		["t54", Vector3(-3.1, 0.55, -5.35), 1.9, 20.0, -12.0], ["t57", Vector3(2.9, 0.02, -5.5), 2.5, -18.0, -84.0], ["t24", Vector3(0.1, 0.62, -5.75), 2.1, 8.0, -10.0],
		["t04", Vector3(4.75, 0.2, -3.5), 1.5, -30.0, -14.0], ["t31", Vector3(-3.3, -0.28, 5.35), 1.7, 25.0, -86.0], ["t54", Vector3(3.5, 0.45, 5.3), 1.7, -40.0, -12.0], ["t33", Vector3(0.2, -0.3, 5.6), 1.5, 40.0, -88.0],
		["t49", Vector3(-5.6, -0.2, 0.4), 2.2, 74.0, -86.0], ["t58", Vector3(5.75, 0.55, 0.2), 1.9, -20.0, -10.0], ["t50", Vector3(-5.9, 0.6, -4.6), 2.2, 20.0, -10.0], ["t25", Vector3(6.0, 0.35, 3.4), 1.7, 10.0, -14.0], ["t19", Vector3(-5.5, 0.05, 4.3), 1.3, 0.0, -20.0],
		["t32", Vector3(7.6, 0.8, -4.2), 2.8, -30.0, -8.0], ["t37", Vector3(-7.8, 0.55, -1.8), 1.9, 10.0, -10.0], ["t57", Vector3(8.4, 0.02, 0.6), 2.6, 60.0, -84.0], ["t60", Vector3(-8.2, 0.1, 2.0), 1.4, 10.0, -60.0], ["t44", Vector3(-9.6, 0.8, -4.8), 2.6, 24.0, -6.0], ["t48", Vector3(10.0, 0.6, -5.2), 3.0, -14.0, -8.0],
	]:
		var o := MeshInstance3D.new()
		o.mesh = Mats.mesh(p[0])
		o.position = p[1]
		o.scale = Vector3.ONE * float(p[2])
		o.rotation_degrees = Vector3(p[4], p[3], 0)
		_props.add_child(o)
		if p[0] == "t54":
			var l := OmniLight3D.new()
			l.position = o.position + Vector3(0, 1.1, 0.4)
			l.light_color = Color("ff9a45")
			l.light_energy = 2.4
			l.omni_range = 5.5
			add_child(l)
			_candles.append(l)
	for i in 14:                          # loose crystals and coins
		var o := MeshInstance3D.new()
		var a := i * 2.399
		o.mesh = Mats.mesh(["t04", "t26", "i_gem", "t26"][i % 4])
		o.position = Vector3(cos(a) * (4.7 + (i % 3) * 0.5), -0.36, sin(a) * (4.9 + (i % 4) * 0.35))
		o.scale = Vector3.ONE * (0.42 if i % 2 else 0.5)
		o.rotation_degrees = Vector3(-88 if i % 2 else -30, i * 50, i * 31)
		_props.add_child(o)


func _spr(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.no_depth_test = false
	return m


func _effects() -> void:
	for i in 9:
		var p := CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34)
		q.material = _spr(preload("res://assets/tex/star.png") if i % 3 else preload("res://assets/tex/dot.png"))
		p.mesh = q
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.94
		p.lifetime = 0.95
		p.direction = Vector3.UP
		p.spread = 82.0
		p.gravity = Vector3(0, -5.5, 0)
		p.damping_min = 1.0
		p.damping_max = 2.6
		p.angular_velocity_min = -200.0
		p.angular_velocity_max = 200.0
		var c := Curve.new()
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(0.12, 1))
		c.add_point(Vector2(1, 0))
		p.scale_amount_curve = c
		p.scale_amount_min = 0.35
		p.scale_amount_max = 1.15
		add_child(p)
		_bursts.append(p)
	for i in 6:
		var s := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = preload("res://assets/tex/ring.png") if i % 2 else preload("res://assets/tex/star.png")
		if i % 2 == 0:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
		q.material = m
		s.mesh = q
		if i % 2:
			s.rotation_degrees.x = -90
		s.visible = false
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		_sprites.append(s)
	_dust = CPUParticles3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(0.07, 0.07)
	dq.material = _spr(preload("res://assets/tex/dot.png"))
	_dust.mesh = dq
	_dust.amount = 46
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(6, 1.6, 7)
	_dust.position = Vector3(0, 2.2, 0)
	_dust.gravity = Vector3(0.02, 0.03, 0.01)
	_dust.initial_velocity_min = 0.03
	_dust.initial_velocity_max = 0.14
	_dust.spread = 180.0
	_dust.color = Color(1, 0.82, 0.55, 0.55)
	add_child(_dust)


func _quality() -> void:
	for l in _candles:
		l.visible = Gfx.level > 0
	_dust.visible = Gfx.level > 0
	for l in _acc:
		l.shadow_enabled = false


## Each chapter of the collection lights the workshop its own way.
func chapter(i: int, now := false) -> void:
	_want = [Color(Catalog.CHAPTERS[i].a as String), Color(Catalog.CHAPTERS[i].b as String)]
	if now:
		_tint = _want.duplicate()


func rim(gold: bool) -> void:
	var n := _frame.mesh.get_surface_count()
	for k in n:
		if _frame.mesh.surface_get_material(k) == Mats.mat("rim"):
			_frame.set_surface_override_material(k, Mats.mat("gold") if gold else null)


# ------------------------------------------------------------------ camera
## Places the camera so the board fills this part of the screen.
func fit(r: Rect2, screen: Vector2) -> void:
	if r.size.x < 40.0 or r.size.y < 40.0:
		return
	_rect = r
	if OS.has_environment("MW_DEBUG"):
		print("fit ", r, " in ", screen)
	var a := deg_to_rad(TILT)
	var fwd := Vector3(0, -sin(a), -cos(a))
	var up := Vector3(0, cos(a), -sin(a))
	var half := tan(deg_to_rad(FOV) * 0.5)
	var pts: Array[Vector3] = []
	for x: float in [-3.5, 3.5]:
		for z: float in [-3.5, 3.5]:
			pts.append(Vector3(x, 0.0, z))
	pts.append(Vector3(0, 0.95, -2.7))
	var dist := 20.0
	var off := Vector2.ZERO                # shift in the camera plane, world units at distance 1
	for it in 24:
		var lo := Vector2(1e9, 1e9)
		var hi := -lo
		for p in pts:
			var v := p + fwd * dist * 1.0
			var depth := v.dot(fwd)
			var s := Vector2(p.x / depth, -p.dot(up) / depth) / half * (screen.y * 0.5)
			lo = lo.min(s)
			hi = hi.max(s)
		var k := maxf((hi.x - lo.x) / r.size.x, (hi.y - lo.y) / r.size.y)
		dist *= lerpf(1.0, k, 0.9)
		off = (r.get_center() - screen * 0.5) - (lo + hi) * 0.5
	# a lens shift keeps the board square to the player wherever it sits on the screen
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.near = 1.0
	cam.size = 2.0 * half * cam.near
	cam.frustum_offset = Vector2(-off.x, off.y) / (screen.y * 0.5) * half * cam.near
	_cam_at = Transform3D(Basis(Vector3.RIGHT, up, -fwd), -fwd * dist)
	cam.transform = _cam_at


## Which square is under this point of the screen, or -1.
func pick(at: Vector2, h := 0.0) -> int:
	var p := on_plane(at, h)
	var x := roundi(p.x + (N - 1) / 2.0)
	var y := roundi(p.z + (N - 1) / 2.0)
	return Board.at(x, y)


func on_plane(at: Vector2, h := 0.0) -> Vector3:
	# project_ray_* ignores a shifted frustum, so the finger would land a row off; the full projection is right
	var v := at / cam.get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
	var q := cam.get_camera_projection().inverse() * Vector4(v.x, -v.y, 0.0, 1.0)
	var o := cam.global_position
	var d := cam.global_basis * (Vector3(q.x, q.y, q.z) / q.w)
	return o + d * ((h - o.y) / d.y)


## A finger lands on the relic it sees, which stands a little above its square.
func touch(at: Vector2) -> int:
	var best := -1
	var top := 0.62
	var a := pick(at, 0.0)
	var b := pick(at, 0.42)
	for c in [b, a]:
		if c >= 0:
			var s := cam.unproject_position(spot(c) + Vector3(0, 0.3 if relics.has(c) else 0.0, 0))
			var one := cam.unproject_position(Vector3(0.5, 0, 0)).distance_to(cam.unproject_position(Vector3(-0.5, 0, 0)))
			var q := s.distance_to(at) / one
			if q < top:
				top = q
				best = c
	return best if best >= 0 else a


func centered(at: Vector2, c: int) -> bool:
	return screen_of(c, 0.3 if relics.has(c) else 0.0).distance_to(at) < 0.3 * screen_of(0, 0.0).distance_to(screen_of(1, 0.0))


func screen_of(i: int, h := 0.45) -> Vector2:
	return cam.unproject_position(spot(i) + Vector3(0, h, 0))


# ------------------------------------------------------------------ showing the board
func show_board(b: Board) -> void:
	_round += 1
	for c: int in relics:
		(relics[c] as Node).queue_free()
	relics.clear()
	for i in Board.CELLS:
		if b.cell[i] != Board.EMPTY:
			_new(i, b.cell[i])


func _new(i: int, t: int) -> RelicView:
	var r := RelicView.new()
	r.setup(t, spot(i))
	r.still = Save.s.reduced
	add_child(r)
	relics[i] = r
	return r


## Makes the table match the rules again. New relics fly in from `origin`.
func sync(b: Board, origin := -1, wait := 0.0) -> void:
	var n := 0
	for i in Board.CELLS:
		var t := b.cell[i]
		var r: RelicView = relics.get(i)
		if r and (t == Board.EMPTY or r.tier != t):
			relics.erase(i)
			var up := t != Board.EMPTY
			var tw := create_tween()
			tw.tween_property(r, "pop", 0.0, 0.16)
			tw.tween_callback(r.queue_free)
			r = null
			if up:
				flash(i, Mats_color(t), 0.7)
		if t != Board.EMPTY and r == null:
			_fly_in(_new(i, t), i, origin, wait + 0.045 * n)
			n += 1


static func Mats_color(t: int) -> Color:
	if t <= 0:
		return Color("e8ddff")
	return Color.from_hsv(fmod(0.12 + t * 0.137, 1.0), 0.45, 1.0)


func _fly_in(r: RelicView, i: int, origin: int, wait: float) -> void:
	r.pop = 0.0
	r.free_ = true
	var to := spot(i) + Vector3(0, RelicView.HOVER, 0)
	var from := (spot(origin) + Vector3(0, 0.7, 0)) if origin >= 0 else to + Vector3(0, 1.6, 0)
	r.position = from
	var tw := r.create_tween()
	tw.tween_interval(wait)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(r):
			r.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.9, 0)
			r.pop = minf(k * 1.5, 1.0), 0.0, 1.0, 0.34).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		if is_instance_valid(r):
			r.free_ = false
			puff(i))
	tw.tween_property(r, "pop", 1.14, 0.07)
	tw.tween_property(r, "pop", 1.0, 0.12)


## The merge: everything whirls into one spot, a flash, and the new relic is there.
func merge(cells: PackedInt32Array, to: int, tier: int) -> void:
	var c := Mats_color(tier)
	var goal := spot(to) + Vector3(0, 0.62, 0)
	var quick: bool = Save.s.reduced
	for i in cells:
		var r: RelicView = relics.get(i)
		if r == null:
			continue
		relics.erase(i)
		r.free_ = true
		r.picked = true
		var from := r.position
		var side := (goal - from).cross(Vector3.UP) * 0.55
		var tw := r.create_tween()
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(r):
				r.position = from.lerp(goal, k) + (Vector3(0, sin(k * PI) * 0.7, 0) + side * sin(k * PI) if not quick else Vector3.ZERO)
				r.pop = lerpf(1.0, 0.25, k * k), 0.0, 1.0, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(r.queue_free)
	var n := _new(to, tier)
	n.pop = 0.0
	var tw := n.create_tween()
	tw.tween_interval(0.22)
	tw.tween_callback(func() -> void:
		flash(to, c, 1.0 + 0.16 * (cells.size() - 3))
		burst(to, c, 16 + 7 * cells.size())
		if cells.size() >= 5:
			_shake = minf(0.05 + 0.02 * cells.size(), 0.2) if not quick else 0.0)
	tw.tween_property(n, "pop", 1.42, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(n, "pop", 1.0, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func slide(from: int, to: int) -> void:
	var r: RelicView = relics.get(from)
	if r:
		relics.erase(from)
		relics[to] = r
		r.home = spot(to)


func reseat(where: Dictionary, b: Board) -> void:
	var old := relics.duplicate()
	relics.clear()
	for a: int in where:
		var r: RelicView = old.get(a)
		if r == null:
			continue
		var to: int = where[a]
		relics[to] = r
		r.home = spot(to)
		r.free_ = true
		var from := r.position
		var goal := r.home + Vector3(0, RelicView.HOVER, 0)
		var tw := r.create_tween()
		tw.tween_interval(randf() * 0.14)
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(r):
				var mid := Vector3(from.x, 0, from.z).lerp(Vector3(goal.x, 0, goal.z), k).rotated(Vector3.UP, sin(k * PI) * 1.5)
				r.position = Vector3(mid.x, lerpf(from.y, goal.y, k) + sin(k * PI) * 1.5, mid.z), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_instance_valid(r):
				r.free_ = false)
	var t2 := create_tween()
	t2.tween_interval(0.75)
	var now := _round
	t2.tween_callback(func() -> void:
		if now == _round:                    # not when another table was opened meanwhile
			sync(b))


func blow(i: int, gone: PackedInt32Array, big := true) -> void:
	for c in gone:
		var r: RelicView = relics.get(c)
		if r:
			relics.erase(c)
			r.free_ = true
			var from := r.position
			var out := (from - spot(i)).normalized() * 1.6 if big and c != i else Vector3.ZERO
			var tw := r.create_tween()
			tw.tween_method(func(k: float) -> void:
				if is_instance_valid(r):
					r.position = from + out * k + Vector3(0, k * 1.2, 0)
					r.pop = 1.0 - k * k, 0.0, 1.0, 0.32)
			tw.tween_callback(r.queue_free)
	flash(i, Color("ff8a3c") if big else Color("dfe6ff"), 2.0 if big else 0.8)
	burst(i, Color("ffab4d") if big else Color("dfe6ff"), 60 if big else 18)
	if big and not Save.s.reduced:
		_shake = 0.22


# ------------------------------------------------------------------ light and sparks
func flash(i: int, c: Color, size := 1.0) -> void:
	_flash.position = spot(i) + Vector3(0, 1.0, 0.3)
	_flash.light_color = c
	_flash.light_energy = 5.0 * size
	var done := 0
	for s in _sprites:
		if not s.visible and done < 2 and (done == 0) == (_sprites.find(s) % 2 == 0):
			done += 1
			s.visible = true
			s.position = spot(i) + Vector3(0, 0.75 if done == 1 else 0.14, 0.1 if done == 1 else 0.0)
			var m: StandardMaterial3D = (s.mesh as QuadMesh).material
			var ring := done == 2
			var tw := create_tween()
			tw.tween_method(func(k: float) -> void:
				s.scale = Vector3.ONE * size * (lerpf(0.5, 2.9, 1.0 - pow(1.0 - k, 3.0)) if ring else lerpf(1.2, 3.4, sin(minf(k * 1.4, 1.0) * PI * 0.5)))
				m.albedo_color = Color(c.r, c.g, c.b, (1.0 - k) * (0.85 if ring else 1.0)), 0.0, 1.0, 0.5 if ring else 0.36)
			tw.tween_callback(func() -> void: s.visible = false)


func burst(i: int, c: Color, n := 30) -> void:
	for k in 2:
		var p := _bursts[_b]
		_b = (_b + 1) % _bursts.size()
		p.position = spot(i) + Vector3(0, 0.6, 0)
		p.amount = maxi(6, int(n * (0.6 if Gfx.level == 0 else 1.0) / 2.0))
		p.initial_velocity_min = 1.6
		p.initial_velocity_max = 4.6 + n * 0.02
		p.color = c.lerp(Color("ffe2a0"), 0.5 * k)
		p.restart()


func puff(i: int) -> void:
	tile_glow(i, 0.5)


func tile_glow(i: int, v: float) -> void:
	_tile_glow[i] = maxf(_tile_glow[i], v)


## Squares that stay lit: 1 picked, 2 could join, 3 free spot to drop on.
func light_tiles(m: Dictionary) -> void:
	for i in Board.CELLS:
		_tile_want[i] = {1: 1.7, 2: 0.55, 3: 0.4}.get(m.get(i, 0), 0.0)


func _process(delta: float) -> void:
	_time += delta
	var k := 1.0 - exp(-delta * 1.6)
	for j in 2:
		_tint[j] = (_tint[j] as Color).lerp(_want[j], k)
		_acc[j].light_color = _tint[j]
	for j in _candles.size():
		_candles[j].light_energy = 2.3 + 0.5 * sin(_time * 9.0 + j * 2.0) * sin(_time * 5.3 + j) + 0.25 * sin(_time * 23.0 + j)
	_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 13.0)
	for i in Board.CELLS:
		var w := _tile_want[i] * (0.85 + 0.15 * sin(_time * 5.0))
		var g := lerpf(_tile_glow[i], w, 1.0 - exp(-delta * 9.0))
		if absf(g - _tile_glow[i]) > 0.001 or g > 0.01:
			_tile_glow[i] = g
			tiles[i].set_instance_shader_parameter("glow", g * 2.6)
	if _shake > 0.001:
		_shake *= exp(-delta * 9.0)
		cam.transform = _cam_at.translated_local(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake)
	elif _shake > 0.0:
		_shake = 0.0
		cam.transform = _cam_at
