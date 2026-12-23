shader_type spatial;
// Metals, paint, stone, wood. COLOR.r carries the baked contact shading from tools/mesh.py.
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint2 : source_color = vec3(1.0);
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float grain = 0.1;       // how much the second tint shows
uniform float scale = 3.0;
uniform vec3 stretch = vec3(1.0);
uniform float bump = 0.0;
uniform float sheen = 0.0;
uniform float coat = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float glow = 0.0;
instance uniform vec4 hue : source_color = vec4(1.0);
varying vec3 op;
varying vec3 on;

void vertex() { op = VERTEX; on = NORMAL; }

vec3 tri(vec3 p, vec3 w) {
	return texture(noise_tex, p.yz).rgb * w.x + texture(noise_tex, p.zx).rgb * w.y + texture(noise_tex, p.xy).rgb * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(on)), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 n = tri(op * scale * stretch, w);
	float ao = COLOR.r;
	float wear = smoothstep(0.35, 0.75, n.r);
	ALBEDO = mix(tint, tint2, clamp(wear * grain * 2.0 + (1.0 - ao) * mix(grain, 0.3, metal), 0.0, 1.0)) * mix(mix(0.35, 0.7, metal), 1.0, ao) * hue.rgb;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (n.g - 0.5) * 0.28 * (grain + 0.35) * (1.0 - 0.75 * metal), 0.04, 1.0);
	AO = ao; AO_LIGHT_AFFECT = 0.35;
	CLEARCOAT = coat; CLEARCOAT_ROUGHNESS = 0.08;
	if (bump > 0.0) {
		vec3 b = tri(op * scale * stretch * 1.7 + 0.31, w) - 0.5;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(b, 0.0)).xyz * bump);
	}
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = tint * hue.rgb * (sheen * f + glow * (0.25 + f * 1.4));
}
