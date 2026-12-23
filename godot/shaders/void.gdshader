shader_type spatial;
render_mode unshaded;
uniform vec3 tint : source_color = vec3(0.25, 0.1, 0.6);
uniform sampler2D noise_tex : repeat_enable;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float r = length(op.xy);
	vec2 u = mat2(vec2(cos(r * 6.0 - TIME * 0.3), sin(r * 6.0 - TIME * 0.3)), vec2(-sin(r * 6.0 - TIME * 0.3), cos(r * 6.0 - TIME * 0.3))) * op.xy;
	float n = texture(noise_tex, u * 1.6).r;
	float s = step(0.93, texture(noise_tex, op.xy * 9.0).b);
	ALBEDO = tint * n * 0.9 + vec3(0.02, 0.01, 0.06) + s * 0.6;
}
