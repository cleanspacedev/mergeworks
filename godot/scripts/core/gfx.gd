extends Node
## Low, Medium, High and Ultra, on phones and computers alike. Auto starts from the device and steps
## down by itself when the picture drops under 40 frames a second, and back up when there's room.

signal changed

const LEVELS := ["low", "medium", "high", "ultra"]
const FLOOR := 40.0

var level := 2
var forward := false                   # the desktop renderer: only there do contact shadows and reflections exist
var env: Environment
var sun: DirectionalLight3D
var _auto := true
var _best := 3
var _t := 0.0
var _n := 0
var _good := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	forward = RenderingServer.get_current_rendering_method() == "forward_plus"
	pick(Save.s.gfx)


func pick(what: String) -> void:
	Save.s.gfx = what
	_auto = not what in LEVELS
	_best = 3
	level = LEVELS.find(what) if not _auto else (1 if OS.has_feature("mobile") else 2)
	apply()


func apply() -> void:
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.62, 0.8, 1.0, 1.0][level]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][level]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][level])
	if env:
		env.glow_enabled = level > 0
		env.ssao_enabled = forward and level >= 2
		env.ssr_enabled = forward and level >= 3
		env.ssil_enabled = forward and level >= 3
	changed.emit()


func _process(delta: float) -> void:
	if not _auto or delta > 0.5:
		return
	_t += delta
	_n += 1
	if _t < 3.0:
		return
	var fps := _n / _t
	_t = 0.0
	_n = 0
	if fps < FLOOR and level > 0:
		_best = level - 1                  # don't come back to a level that was too much
		level -= 1
		_good = 0
		apply()
	elif fps > 56.0 and level < mini(_best, 2):
		_good += 1
		if _good > 6:
			_good = 0
			level += 1
			apply()
	else:
		_good = 0
