shader_type spatial;
// Cut stones and thick liquids: opaque, with light bounced around inside by looking the refracted ray up in a made-up room.
uniform vec3 tint : source_color = vec3(0.4, 0.2, 1.0);
uniform vec3 deep : source_color = vec3(0.08, 0.02, 0.2);
uniform float fire = 1.0;
uniform float bands = 0.0;       // 1 rainbow, 2 storm, 3 eye, 4 waterline
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float glow = 0.0;
varying vec3 op;

void vertex() { op = VERTEX; }

float room(vec3 d) {
	float s = smoothstep(0.72, 0.98, dot(d, normalize(vec3(-0.5, 0.75, 0.45))));
	s += 0.8 * smoothstep(0.8, 0.98, dot(d, normalize(vec3(0.7, 0.3, 0.65))));
	s += 0.55 * smoothstep(0.7, 1.0, dot(d, normalize(vec3(0.15, -0.9, 0.35))));
	s += 0.35 * smoothstep(0.55, 1.0, dot(d, normalize(vec3(-0.7, -0.35, -0.6))));
	return s;
}

void fragment() {
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 N = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float nv = clamp(dot(N, V), 0.0, 1.0);
	vec3 r = refract(-V, N, 0.62);
	vec3 r2 = reflect(r, normalize(vec3(sin(N.y * 9.0), cos(N.x * 7.0), sin(N.z * 8.0 + 1.0))));
	float in1 = room(-r), in2 = room(r2);
	vec3 col = mix(deep, tint, 0.28 + 0.5 * nv);
	vec3 body = col * (0.3 + 1.1 * in1) + tint * in2 * 1.2 + vec3(1.0) * pow(in2, 3.0) * 0.5 * fire;
	if (bands > 0.5 && bands < 1.5) {
		vec3 q = 0.5 + 0.5 * cos(6.283 * (dot(r2, vec3(0.5, 0.8, 0.3)) + nv * 0.9 + TIME * 0.06 + vec3(0.0, 0.33, 0.67)));
		body = q * (0.45 + in1 + in2 * 0.7);
	} else if (bands > 1.5 && bands < 2.5) {
		vec2 u = (op + r * 0.25).xy * 1.3 + vec2(TIME * 0.02, -TIME * 0.013);
		float c = texture(noise_tex, u).r * texture(noise_tex, u * 2.3 + 0.4).g * 2.6;
		body = mix(deep, tint, smoothstep(0.25, 0.9, c)) * 1.1 + vec3(1.0, 0.75, 0.95) * smoothstep(0.75, 1.3, c) * 0.9 + in1 * tint * 0.35;
	} else if (bands > 2.5 && bands < 3.5) {
		vec2 u = (op + r * 0.18).xy - vec2(0.0, 0.1 * 0.86);
		float d = length(u);
		float iris = smoothstep(0.17, 0.15, d);
		float a = atan(u.y, u.x);
		vec3 ic = mix(vec3(1.0, 0.75, 0.15), vec3(0.95, 0.25, 0.05), smoothstep(0.03, 0.15, d)) * (0.75 + 0.35 * sin(a * 24.0));
		body = mix(body * 0.8, ic * 1.2, iris) * mix(1.0, 0.04, smoothstep(1.02, 0.95, length(u * vec2(2.6, 1.0)) / 0.125));
	}
	ALBEDO = col * 0.25;
	METALLIC = 0.0; SPECULAR = 0.85; ROUGHNESS = 0.06;
	float f = pow(1.0 - nv, 4.0);
	EMISSION = body * (0.72 + glow * 0.9) * mix(0.65, 1.0, COLOR.r) + mix(tint, vec3(1.0), 0.6) * f * 0.4;
}
