shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
// The anime System panel: black scratched glass, neon side rails with notches, a glow around the UI,
// and the blink. `progress` runs 0..1 over BLINK_IN (0.6 s) when opening and back over BLINK_OUT (0.3 s) when closing:
//   rails snap in      progress 0.00 - 0.50   (0.0 - 0.3 s)
//   panel scans open   progress 0.20 - 0.90   (0.12 - 0.54 s), from a 2 % line, with a flicker
//   text glitches in   progress 0.62 - 1.00

uniform sampler2D content : source_color, filter_linear, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 pixels = vec2(744.0, 600.0);
uniform float margin = 32.0;
uniform vec3 accent : source_color = vec3(0.184, 0.714, 1.0); // the rails and their glow; System Blue unless a window sets another
uniform float dim : hint_range(0.0, 1.0) = 1.0; // the wrist HUD fades when you are not looking at it
uniform sampler2D glass_noise : filter_linear, repeat_enable; // baked ridged noise, shared by all windows
const float RAIL_W = 10.0;
const float RAIL_GAP = 12.0;
const float RAIL_OVER = 26.0;

vec3 lin(vec3 s) { return pow(s, vec3(2.2)); }

float flicker(float t) {
	if (t < 0.2) return mix(0.0, 0.9, t / 0.2);
	if (t < 0.3) return mix(0.9, 0.2, (t - 0.2) / 0.1);
	if (t < 0.45) return mix(0.2, 1.0, (t - 0.3) / 0.15);
	if (t < 0.55) return mix(1.0, 0.5, (t - 0.45) / 0.1);
	return mix(0.5, 1.0, (t - 0.55) / 0.45);
}

// Notch on the inner side of a rail: u runs 0 (outer) to 1 (inner), v along the rail.
float notch(float v) {
	if (v < 0.40) return 1.0;
	if (v < 0.44) return mix(1.0, 0.15, (v - 0.40) / 0.04);
	if (v < 0.56) return 0.15;
	if (v < 0.60) return mix(0.15, 1.0, (v - 0.56) / 0.04);
	return 1.0;
}

// Source-over of a straight-alpha colour onto a straight-alpha destination.
vec4 over(vec4 dst, vec3 src, float sa) {
	float a = sa + dst.a * (1.0 - sa);
	vec3 rgb = (src * sa + dst.rgb * dst.a * (1.0 - sa)) / max(a, 0.0001);
	return vec4(rgb, a);
}

void fragment() {
	vec2 P = UV * pixels;
	vec2 lo = vec2(margin);
	vec2 hi = pixels - vec2(margin);
	vec2 mid = pixels * 0.5;
	vec4 col = vec4(0.0);

	// ---- panel scan ----
	float pp = clamp((progress - 0.2) / 0.7, 0.0, 1.0);
	float q = floor(pp * 6.0) / 6.0;
	if (pp >= 1.0) q = 1.0;
	float open_h = mix(0.02, 1.0, q);
	vec2 half_size = vec2((hi.x - lo.x) * 0.5, (hi.y - lo.y) * 0.5 * open_h);
	float panel_a = pp > 0.0 ? flicker(pp) : 0.0;
	vec2 rel = P - mid;
	vec2 inner = half_size - abs(rel); // > 0 inside, distance to nearest edge
	float d_edge = min(inner.x, inner.y);

	if (panel_a > 0.0 && d_edge > -1.0) {
		vec2 pu = (P - lo) / (hi - lo);
		float g = 1.0 - smoothstep(0.0, 1.0, length((pu - vec2(0.3, 0.2)) / vec2(1.2, 0.9)));
		vec3 glass = mix(lin(vec3(0.008, 0.024, 0.047)), lin(vec3(0.078, 0.235, 0.373)), g * 0.5);
		// fine diagonal scratches at 115 degrees
		float along = P.x * cos(2.007) + P.y * sin(2.007);
		float stripe = step(fract(along / 9.0), 0.22);
		glass = mix(glass, lin(vec3(0.184, 0.714, 1.0)), stripe * 0.05);
		// cracked glass veins
		float vein = 1.0 - smoothstep(0.0, 0.025, texture(glass_noise, P / 400.0).r);
		float vein2 = 1.0 - smoothstep(0.0, 0.025, texture(glass_noise, P / 170.0 + vec2(0.37, 0.61)).r);
		glass = mix(glass, lin(vec3(0.5, 0.85, 1.0)), vein * 0.16 + vein2 * 0.06);
		// two long crack lines
		float c1 = 1.0 - smoothstep(0.0, 1.2, abs(dot(P - mid, vec2(-0.5299, 0.8480))) - 0.0);
		float c2 = 1.0 - smoothstep(0.0, 1.0, abs(dot(P - mid - vec2(60.0, 40.0), vec2(0.8480, 0.5299))));
		glass = mix(glass, lin(vec3(0.5, 0.85, 1.0)), (c1 * 0.10 + c2 * 0.06));
		// inset glow
		glass = mix(glass, lin(vec3(0.184, 0.714, 1.0)), exp(-max(d_edge, 0.0) / 22.0) * 0.14);
		float a = 0.95 * smoothstep(-0.5, 0.5, d_edge);
		col = vec4(glass, a * panel_a);
		// 1 px light border, #D2F0FF at 55 %
		float line = 1.0 - smoothstep(0.0, 1.0, abs(d_edge) - 0.5);
		col = over(col, lin(vec3(0.824, 0.941, 1.0)), line * 0.55 * panel_a);

		// ---- content with glow and glitch-in ----
		float tt = clamp((progress - 0.62) / 0.38, 0.0, 1.0);
		float dx = tt < 0.4 ? mix(-14.0, 6.0, tt / 0.4) : (tt < 0.7 ? mix(6.0, -2.0, (tt - 0.4) / 0.3) : mix(-2.0, 0.0, (tt - 0.7) / 0.3));
		float sk = tt < 0.4 ? mix(-0.21, 0.07, tt / 0.4) : mix(0.07, 0.0, (tt - 0.4) / 0.6);
		float ta = progress >= 0.62 ? (tt < 0.4 ? tt / 0.4 : 1.0) : 0.0;
		if (progress >= 1.0) { dx = 0.0; sk = 0.0; ta = 1.0; }
		vec2 sp = P - vec2(dx + (P.y - mid.y) * sk, 0.0);
		vec2 uv = sp / pixels;
		vec4 c = texture(content, uv);
		float glow = 0.0;
		if (ta > 0.0) {
			vec2 o = 3.0 / pixels;
			glow += texture(content, uv + vec2(o.x, o.y)).a;
			glow += texture(content, uv + vec2(-o.x, o.y)).a;
			glow += texture(content, uv + vec2(o.x, -o.y)).a;
			glow += texture(content, uv + vec2(-o.x, -o.y)).a;
			glow = clamp(glow * 0.25, 0.0, 1.0) * (1.0 - c.a * 0.7);
		}
		float clip = smoothstep(-0.5, 0.5, d_edge) * panel_a * ta;
		col = over(col, lin(vec3(0.498, 0.847, 1.0)), glow * 0.75 * clip);
		col = over(col, c.rgb, c.a * clip);
	}

	// ---- rails ----
	float rp = clamp(progress / 0.5, 0.0, 1.0);
	float rs = rp < 0.6 ? mix(0.0, 1.08, rp / 0.6) : mix(1.08, 1.0, (rp - 0.6) / 0.4);
	float rail_half = ((hi.y - lo.y) * 0.5 + RAIL_OVER) * rs;
	if (rs > 0.001) {
		for (int s = 0; s < 2; s++) {
			float x0 = s == 0 ? lo.x - RAIL_GAP - RAIL_W : hi.x + RAIL_GAP;
			vec2 rc = vec2(x0 + RAIL_W * 0.5, mid.y);
			vec2 dd = abs(P - rc) - vec2(RAIL_W * 0.5, rail_half);
			float dist = length(max(dd, 0.0));
			float u = (P.x - x0) / RAIL_W;
			if (s == 1) u = 1.0 - u;
			float v = (P.y - (mid.y - rail_half)) / (2.0 * rail_half);
			float inside = step(0.0, u) * step(u, 1.0) * step(0.0, v) * step(v, 1.0);
			inside *= step(0.06 * u, v) * step(v, 1.0 - 0.06 * u);
			float notched = smoothstep(-0.05, 0.05, (notch(v) - u) * 0.5);
			float body = inside * notched;
			float edge = abs(v - 0.5) * 2.0;
			// the pale edge is the accent lightened by the same step that takes System Blue to its pale edge
			vec3 pale = clamp(accent + (lin(vec3(0.75, 0.94, 1.0)) - lin(vec3(0.184, 0.714, 1.0))), 0.0, 1.0);
			vec3 rc_col = mix(accent, pale, smoothstep(0.2, 1.0, edge));
			// glow around the whole rail
			float to_edge = min(min(P.x, pixels.x - P.x), min(P.y, pixels.y - P.y));
			float gl = (exp(-dist / 6.0) * 0.55 + exp(-dist / 14.0) * 0.22) * smoothstep(0.0, 12.0, to_edge);
			col = over(col, accent, clamp(gl, 0.0, 1.0) * (1.0 - body) * step(0.001, rs));
			col = over(col, rc_col, body);
		}
	}

	ALBEDO = col.rgb;
	ALPHA = col.a * dim;
}
