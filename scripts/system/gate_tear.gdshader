shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// A tear in the air: an oval whose edge churns with animated noise, a dark core, a blue rim and a
// soft halo outside. Drawn on a quad a little larger than the gate. `t` is real time, set from
// script, so slow motion does not freeze the churn. Also used (rim_color white, large swirl) for
// the swirl that fills the view when you step in.

uniform vec4 rim_color : source_color = vec4(0.247, 0.722, 1.0, 1.0);   // #3FB8FF; #FF3A30 for red gates
uniform vec4 mid_color : source_color = vec4(0.05, 0.17, 0.4, 1.0);
uniform vec4 core_color : source_color = vec4(0.004, 0.012, 0.04, 1.0);
uniform float t = 0.0;
uniform float churn : hint_range(0.0, 0.5) = 0.12;
uniform float twist : hint_range(0.0, 8.0) = 2.5;
uniform float alpha = 1.0;
uniform float halo : hint_range(0.0, 1.0) = 0.55;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / vec2(0.8);            // the oval fills 80 % of the quad, the halo the rest
	float ang = atan(p.y, p.x);
	float r = length(p);
	// the swirling noise, turning faster toward the middle
	float spin = t * 0.45 + twist * (1.0 - r);
	vec2 q = vec2(cos(ang + spin), sin(ang + spin)) * r * 2.2;
	float n = fbm(q + vec2(t * 0.35, -t * 0.25));
	float edge_n = fbm(vec2(ang * 1.3 + t * 0.6, r * 1.5 - t * 0.4));
	float edge = 1.0 - churn * (edge_n * 2.0 - 0.6);  // wobbling boundary
	float d = r / edge;
	float body = 1.0 - smoothstep(0.92, 1.0, d);
	float rim = smoothstep(0.55, 0.93, d) * body;
	float core = 1.0 - smoothstep(0.1, 0.62, d);
	vec3 col = mix(mid_color.rgb, rim_color.rgb * 1.6, clamp(rim * (0.55 + n * 0.9), 0.0, 1.0));
	col = mix(col, core_color.rgb, core);
	float streak = smoothstep(0.55, 0.85, n) * (1.0 - core) * body * 0.35;
	col += rim_color.rgb * streak;
	float glow = (1.0 - smoothstep(0.9, 1.45, d)) * (1.0 - body) * halo;
	ALBEDO = col + rim_color.rgb * glow * 1.4;
	ALPHA = clamp(body + glow, 0.0, 1.0) * alpha;
}
