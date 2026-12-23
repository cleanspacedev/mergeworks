extends Node
## Every surface in the game, by the names the models use (tools/relics.py).

const REL := preload("res://shaders/relic.gdshader")
const GEM := preload("res://shaders/gem.gdshader")
const GLO := preload("res://shaders/glow.gdshader")
const GLA := preload("res://shaders/glass.gdshader")

# kind, color, then what that kind needs
const DATA := {
	# metals: color, worn color, roughness, grain
	"gold": ["m", "ffc24d", "b8731f", 0.2, 0.05], "brass": ["m", "e0a952", "8f5a22", 0.27, 0.12], "bronze": ["m", "b5713a", "5a3115", 0.32, 0.14],
	"copper": ["m", "e58a5c", "7d3a22", 0.25, 0.1], "silver": ["m", "dfe6f2", "8c97ab", 0.17, 0.06], "steel": ["m", "a9b6c9", "5d6880", 0.24, 0.1], "iron": ["m", "5b6172", "2c3040", 0.42, 0.35],
	# paint: color, roughness
	"enamel_red": ["p", "d92b3a", 0.28], "enamel_orange": ["p", "f5822a", 0.28], "enamel_yellow": ["p", "ffc630", 0.3], "enamel_green": ["p", "2fb457", 0.28], "enamel_teal": ["p", "17b3a6", 0.28],
	"enamel_blue": ["p", "2a63e0", 0.26], "enamel_purple": ["p", "8038d6", 0.26], "enamel_pink": ["p", "f56bb0", 0.3], "white": ["p", "f4f1ea", 0.36], "black": ["p", "14121b", 0.2], "onyx": ["p", "1b1a26", 0.16],
	"dragon": ["p", "2fa05a", 0.38], "dragon2": ["p", "f0b445", 0.42], "fire": ["p", "f0501e", 0.4], "fire2": ["p", "ff8a2a", 0.42], "crab": ["p", "e8472c", 0.3], "crab2": ["p", "ffb27d", 0.42], "berry": ["p", "d8213f", 0.18], "holo": ["p", "8f7bff", 0.12],
	# rougher things: color, second color, roughness, grain, scale, bump
	"stone": ["s", "9c97a8", "5e5a70", 0.82, 0.5, 2.2, 0.35], "stone2": ["s", "6d6880", "3e3a52", 0.85, 0.5, 2.4, 0.35], "moss": ["s", "6d9a3c", "38591f", 0.95, 0.5, 5.0, 0.5], "coal": ["s", "35303c", "17141c", 0.7, 0.5, 3.0, 0.4],
	"frame": ["w", "3d2131", "1c0d18", 0.38, 0.3, 0.42, 0.05], "slate": ["s", "2f2756", "221a42", 0.42, 0.3, 0.35, 0.05, 0.18], "slab": ["s", "1a1430", "0e0a1c", 0.7, 0.4, 0.4, 0.2, 0.0], "rim": ["m", "d9a24e", "7d4f1c", 0.27, 0.16],
	"wood": ["w", "9a5f33", "5a3018", 0.55, 0.6, 2.4, 0.12], "darkwood": ["w", "5e3420", "2d170e", 0.45, 0.6, 2.4, 0.12], "leather": ["s", "7c4526", "41220f", 0.6, 0.45, 5.0, 0.22], "leather2": ["s", "5b2a6e", "2d1238", 0.5, 0.4, 5.0, 0.22],
	"parch": ["s", "f0dfb8", "bd9a63", 0.85, 0.35, 2.0, 0.08], "cork": ["s", "c79a63", "7c5430", 0.9, 0.5, 6.0, 0.35], "velvet": ["s", "7d1836", "360818", 0.95, 0.3, 6.0, 0.2, 0.6], "bone": ["s", "f3e6c8", "a88c5e", 0.5, 0.35, 3.0, 0.05],
	"leaf": ["s", "58b947", "2a7a31", 0.5, 0.35, 2.6, 0.08, 0.25], "leaf2": ["s", "3d8f3b", "1f5a2a", 0.55, 0.35, 2.6, 0.08], "straw": ["s", "e8c264", "9c7328", 0.8, 0.5, 5.0, 0.2], "ink": ["s", "3a2a4a", "1c1226", 0.8, 0.2, 3.0, 0.0],
	"pinkskin": ["s", "f3b7bd", "d98a98", 0.55, 0.2, 3.0, 0.0], "petal": ["s", "ff8fc4", "e0408f", 0.5, 0.35, 1.8, 0.04, 0.4], "petal2": ["s", "f562a6", "b82d78", 0.5, 0.35, 1.8, 0.04, 0.4], "brown": ["s", "8a5a34", "4f2f19", 0.7, 0.5, 5.0, 0.2], "darkbrown": ["s", "4d3120", "27170f", 0.7, 0.5, 5.0, 0.2],
	"fur": ["s", "7d8aa3", "4a546d", 0.9, 0.5, 6.0, 0.45, 0.3], "fur2": ["s", "e9edf4", "aab4c6", 0.9, 0.4, 6.0, 0.4, 0.2], "fur3": ["s", "55607a", "303850", 0.9, 0.5, 6.0, 0.45, 0.3], "snow": ["s", "f7fbff", "cfe0f5", 0.6, 0.3, 3.0, 0.12, 0.2],
	"cloud": ["s", "ffffff", "d9dcf5", 0.95, 0.2, 2.0, 0.0, 0.5], "foam": ["s", "ffffff", "cfeefa", 0.6, 0.2, 3.0, 0.0, 0.5], "wax": ["s", "fbeccb", "e2b98a", 0.45, 0.3, 1.6, 0.0, 0.4], "sand": ["s", "f2c879", "c08a3c", 0.95, 0.5, 9.0, 0.3], "moon": ["s", "f6e7b4", "cba964", 0.6, 0.45, 2.2, 0.18, 0.35], "moon2": ["s", "d9bd7c", "a98647", 0.7, 0.4, 2.2, 0.1],
	"planet": ["w", "f0a868", "a2482f", 0.6, 0.75, 0.9, 0.0, 0.3], "solar": ["m", "2b4fae", "14235c", 0.18, 0.4], "ringice": ["m", "bfd9f5", "7d93c4", 0.35, 0.4],
	# stones and liquids: color, deep color, special look
	"gem_violet": ["g", "a86bff", "2c0a72"], "gem_blue": ["g", "4aa3ff", "06247d"], "gem_cyan": ["g", "5ff0ff", "05556f"], "gem_red": ["g", "ff4a5e", "5e0418"], "gem_green": ["g", "4df08a", "04512c"], "gem_gold": ["g", "ffcf4a", "8a4200"], "gem_orange": ["g", "ff9a3c", "7a2500"],
	"gem_pink": ["g", "ff7ad1", "6e0a55"], "gem_white": ["g", "e9f2ff", "5a6cb0"], "gem_water": ["g", "4fc4ff", "0a3f96"], "gem_orb": ["g", "b46bff", "1a0850", 2.0], "gem_eye": ["g", "5b7bff", "0b0f4a", 3.0], "prism": ["g", "ffffff", "404060", 1.0],
	"liq_violet": ["g", "b25cff", "3a0a80"], "liq_green": ["g", "5dff8f", "067a3c"], "liq_gold": ["g", "ffd75e", "a35a00"],
	# lights: color, edge color, strength
	"glow_gold": ["l", "ffd35c", "ff8a1e", 1.35], "glow_amber": ["l", "ffbe4d", "ff6a14", 1.3], "glow_yellow": ["l", "ffe45c", "ffa31a", 1.4], "glow_white": ["l", "ffffff", "ffe9b8", 1.5], "glow_orange": ["l", "ff9a2e", "ef3a0c", 1.25], "glow_red": ["l", "ff5a4d", "c4101f", 1.4],
	"glow_cyan": ["l", "74f2ff", "1c9bea", 1.35], "glow_blue": ["l", "5aa2ff", "2540e0", 1.3], "glow_violet": ["l", "bb7dff", "6420e6", 1.3], "glow_pink": ["l", "ff8ed8", "e22fa0", 1.3], "glow_green": ["l", "7dffa0", "17b358", 1.3],
	"nebula1": ["l", "ff7fd0", "7a2ce0", 0.95], "nebula2": ["l", "7db4ff", "3428c8", 0.95], "nebula3": ["l", "ffc97a", "e0489a", 0.95],
	# see-through
	"glass": ["t", "d9f0ff", 0.07, 0.0], "bubble": ["t", "c8d8ff", 0.05, 0.6],
	"beam": ["b", "6fe0ff"], "void": ["v", "5a2ee0"],
}

var _made := {}
var _mesh := {}
var noise: Texture2D = preload("res://assets/tex/noise.png")


func mat(n: String) -> Material:
	if _made.has(n):
		return _made[n]
	var d: Array = DATA.get(n, ["p", "ff00ff", 0.5])
	var m := ShaderMaterial.new()
	var c := Color(d[1] as String)
	match d[0]:
		"m":
			m.shader = REL
			_put(m, {"tint": c, "tint2": Color(d[2] as String), "metal": 1.0, "rough": d[3], "grain": d[4], "scale": 2.3})
		"p":
			m.shader = REL
			_put(m, {"tint": c, "tint2": c.darkened(0.45), "rough": d[2], "grain": 0.16, "scale": 1.6, "coat": 0.5, "sheen": 0.22})
		"s", "w":
			m.shader = REL
			_put(m, {"tint": c, "tint2": Color(d[2] as String), "rough": d[3], "grain": d[4], "scale": d[5], "bump": d[6], "sheen": d[7] if d.size() > 7 else 0.08})
			if d[0] == "w":
				m.set_shader_parameter("stretch", Vector3(1.0, 0.16, 1.0) if n != "planet" else Vector3(0.12, 1.6, 0.12))
		"g":
			m.shader = GEM
			_put(m, {"tint": c, "deep": Color(d[2] as String), "bands": d[3] if d.size() > 3 else 0.0})
		"l":
			m.shader = GLO
			_put(m, {"tint": c, "edge": Color(d[2] as String), "power": d[3], "pulse": 1.0})
		"t":
			m.shader = GLA
			_put(m, {"tint": c, "body": d[2], "rainbow": d[3]})
		"b":
			m.shader = preload("res://shaders/beam.gdshader")
			_put(m, {"tint": c})
		"v":
			m.shader = preload("res://shaders/void.gdshader")
			_put(m, {"tint": c})
	if d[0] in ["m", "p", "s", "w", "g", "v"]:
		m.set_shader_parameter("noise_tex", noise)
	_made[n] = m
	return m


func _put(m: ShaderMaterial, d: Dictionary) -> void:
	for k: String in d:
		m.set_shader_parameter(k, d[k])


## A model with its surfaces filled in. Names are the file names in assets/relics.
func mesh(n: String) -> Mesh:
	if not _mesh.has(n):
		var s: Node = (load("res://assets/relics/%s.glb" % n) as PackedScene).instantiate()
		var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
		var me := mi.mesh
		for i in me.get_surface_count():
			me.surface_set_material(i, mat(me.surface_get_material(i).resource_name))
		_mesh[n] = me
		s.free()
	return _mesh[n]


func tier(t: int) -> Mesh:
	return mesh("t%02d" % t)
