class_name RelicView
extends MeshInstance3D
## One relic floating over its square.

const LEAN := -54.0                    # leans back so its face looks at the player
const HOVER := 0.45

var tier := 1
var home := Vector3.ZERO
var picked := false
var hinted := false
var carried := false
var still := false                     # reduced motion
var _ph := randf() * TAU
var _glow := 0.0
var _lift := 0.0
var _v := Vector3.ZERO
var pop := 1.0                         # size, animated by the table
var free_ := false                     # an animation is moving it


func setup(t: int, at: Vector3) -> void:
	tier = t
	mesh = Mats.tier(t) if t > 0 else Mats.mesh("wild")
	home = at
	position = at + Vector3(0, HOVER, 0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _process(delta: float) -> void:
	_ph += delta
	var k := 1.0 - exp(-delta * 14.0)
	_glow = lerpf(_glow, 0.9 if picked else ((0.35 + 0.35 * sin(_ph * 5.0)) if hinted else 0.0), k)
	_lift = lerpf(_lift, 0.75 if carried else (0.3 if picked else 0.0), k)
	set_instance_shader_parameter("glow", _glow)
	var sway := 0.0 if still else 1.0
	rotation_degrees = Vector3(LEAN + sin(_ph * 1.3) * 2.5 * sway, sin(_ph * 0.9) * 11.0 * sway + (sin(_ph * 3.4) * 14.0 * sway if picked else 0.0), sin(_ph * 5.0) * 4.0 * sway if hinted else 0.0)
	scale = Vector3.ONE * 1.03 * pop * (1.0 + 0.09 * _lift)
	if not free_:
		var to := home + Vector3(0, HOVER + _lift + sin(_ph * 1.7) * 0.022 * sway, 0)
		position = position.lerp(to, 1.0 - exp(-delta * (22.0 if carried else 15.0)))
