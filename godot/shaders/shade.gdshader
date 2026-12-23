shader_type canvas_item;
// Darkens the bench away from the board, so the numbers and buttons read well.
uniform vec4 clear = vec4(0.0, 0.1, 1.0, 0.75);
void fragment() {
	vec2 d = max(clear.xy - UV, UV - clear.zw);
	float o = max(max(d.x, 0.0), max(d.y, 0.0));
	float v = length((UV - (clear.xy + clear.zw) * 0.5) * vec2(0.8, 1.0));
	COLOR = vec4(0.025, 0.012, 0.06, clamp(o * 4.0, 0.0, 0.55) + smoothstep(0.3, 0.8, v) * 0.35);
}
