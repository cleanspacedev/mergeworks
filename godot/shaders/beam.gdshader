shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 tint : source_color = vec3(0.4, 0.9, 1.0);
varying float h;
void vertex() { h = VERTEX.y; }
void fragment() {
	float nv = abs(dot(NORMAL, VIEW));
	ALBEDO = tint * nv * (0.35 + 0.1 * sin(h * 40.0 - TIME * 4.0));
}
