shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform vec3 tint : source_color = vec3(0.8, 0.92, 1.0);
uniform float body = 0.08;
uniform float rainbow = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	float nv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float f = pow(1.0 - nv, 2.4);
	vec3 c = tint;
	if (rainbow > 0.0) c = mix(c, 0.5 + 0.5 * cos(6.283 * (nv * 1.6 + vec3(0.0, 0.33, 0.67))), rainbow);
	ALBEDO = c * 0.35; ROUGHNESS = 0.05; SPECULAR = 0.9; METALLIC = 0.0;
	EMISSION = c * (f * 0.55 + glow * 0.3);
	ALPHA = clamp(body + f * 0.75, 0.0, 0.95);
}
