shader_type spatial;
render_mode unshaded;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.3);
uniform vec3 edge : source_color = vec3(1.0, 0.4, 0.1);
uniform float power = 1.0;
uniform float pulse = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = mix(edge, tint, smoothstep(0.0, 0.62, nv));
	c = mix(c, mix(tint, vec3(1.0), 0.55), smoothstep(0.55, 1.0, nv) * 0.6);
	ALBEDO = c * c * power * 0.95 * (1.0 + glow * 0.8 + pulse * 0.12 * sin(TIME * 5.0));
}
