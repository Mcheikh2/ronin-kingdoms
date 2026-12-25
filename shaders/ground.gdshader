// The valley as embroidery on linen: satin-stitched meadows, cross-stitched trees, running stitches on
// the water, hatched rock, French knots on the heath, stitched contour lines, snow and floods.
// data_tex (also the sprite's texture) is the per-tile data image (nearest): R ground class, G standing trees, B height, A water bits.
// aux_tex: R fertility, G clay, B stone, A fish.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D data_tex : filter_nearest;
uniform sampler2D aux_tex : filter_nearest;
uniform vec2 map_size = vec2(128.0, 88.0);
uniform float tile_px = 24.0;
uniform float season_t = 0.0;      // 0 spring, 1 summer, 2 autumn, 3 winter (fractional blends)
uniform float snow = 0.0;          // 0..1 snow cover
uniform float flood = 0.0;         // 0..1 flood water on the flood plain
uniform float drought = 0.0;       // 0..1
uniform float time_s = 0.0;
uniform float flow_dir = 1.0;      // +1 river flows east, -1 west
uniform float show_fertility = 0.0;

const vec3 LINEN = vec3(0.910, 0.863, 0.753);
const vec3 LINEN_SHADE = vec3(0.847, 0.788, 0.655);
const vec3 LINEN_DEEP = vec3(0.659, 0.580, 0.424);
const vec3 SAGE = vec3(0.541, 0.604, 0.420);
const vec3 SAGE_LIGHT = vec3(0.682, 0.733, 0.553);
const vec3 SAGE_DARK = vec3(0.369, 0.431, 0.282);
const vec3 MOSS = vec3(0.310, 0.420, 0.227);
const vec3 MOSS_DEEP = vec3(0.212, 0.314, 0.165);
const vec3 WOAD = vec3(0.243, 0.361, 0.494);
const vec3 WOAD_LIGHT = vec3(0.435, 0.549, 0.659);
const vec3 WOAD_PALE = vec3(0.663, 0.737, 0.796);
const vec3 WOAD_DEEP = vec3(0.165, 0.247, 0.353);
const vec3 WELD = vec3(0.851, 0.698, 0.227);
const vec3 WELD_PALE = vec3(0.902, 0.796, 0.431);
const vec3 MADDER = vec3(0.659, 0.212, 0.165);
const vec3 WALNUT = vec3(0.357, 0.251, 0.188);
const vec3 WALNUT_LIGHT = vec3(0.541, 0.416, 0.306);
const vec3 SLATE = vec3(0.490, 0.478, 0.447);
const vec3 SLATE_LIGHT = vec3(0.635, 0.620, 0.580);
const vec3 HEATHER = vec3(0.557, 0.431, 0.478);
const vec3 SNOW = vec3(0.957, 0.945, 0.910);
const vec3 OCHRE = vec3(0.690, 0.439, 0.227);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec4 cell(ivec2 t) {
	t = clamp(t, ivec2(0), ivec2(map_size) - ivec2(1));
	return texelFetch(data_tex, t, 0);
}

int water_of(vec4 d) {
	return int(d.a * 255.0 + 0.5) & 3;
}

// Satin stitch: x = thread coverage (1 thread, 0 linen showing between), y = sheen along the stitch.
vec2 satin(vec2 wp, float angle, float spacing, float stitch_len) {
	vec2 dir = vec2(cos(angle), sin(angle));
	vec2 nrm = vec2(-dir.y, dir.x);
	float u = dot(wp, dir);
	float v = dot(wp, nrm) / spacing;
	float row = floor(v);
	float fv = fract(v);
	float across = smoothstep(0.0, 0.22, fv) * smoothstep(1.0, 0.78, fv);
	float fu = fract(u / stitch_len + hash12(vec2(row, 7.0)) * 0.9);
	float along = smoothstep(0.0, 0.07, fu) * smoothstep(1.0, 0.93, fu);
	float aa = clamp(spacing / max(fwidth(v * spacing) * 2.6, 1e-4) - 0.6, 0.0, 1.0);
	float cover = mix(0.82, across * along, aa);
	float sheen = mix(1.0, 0.86 + 0.16 * sin(fu * 3.14159), aa);
	return vec2(cover, sheen);
}

// Linen weave under everything.
vec3 linen(vec2 wp) {
	float wx = 0.5 + 0.5 * sin(wp.x * 2.1);
	float wy = 0.5 + 0.5 * sin(wp.y * 2.1);
	float over = step(0.5, fract(floor(wp.x * 0.33) * 0.5 + floor(wp.y * 0.33) * 0.5));
	float weave = mix(wx, wy, over);
	float aa = clamp(1.0 / max(fwidth(wp.x) * 1.5, 1e-4) - 0.5, 0.0, 1.0);
	return mix(LINEN_SHADE, LINEN, mix(0.6, weave, aa) * 0.8 + 0.1);
}

vec3 season_meadow(float fert) {
	vec3 spring = mix(SAGE_LIGHT, vec3(0.55, 0.66, 0.38), fert);
	vec3 summer = mix(vec3(0.66, 0.68, 0.44), vec3(0.47, 0.58, 0.30), fert);
	vec3 autumn = mix(vec3(0.74, 0.66, 0.40), vec3(0.62, 0.58, 0.32), fert);
	vec3 winter = mix(vec3(0.64, 0.63, 0.53), vec3(0.55, 0.57, 0.45), fert);
	float s = mod(season_t, 4.0);
	vec3 c;
	if (s < 1.0) c = mix(spring, summer, s);
	else if (s < 2.0) c = mix(summer, autumn, s - 1.0);
	else if (s < 3.0) c = mix(autumn, winter, s - 2.0);
	else c = mix(winter, spring, s - 3.0);
	return mix(c, vec3(0.72, 0.66, 0.44), drought * 0.6);
}

vec3 tree_color(float hv) {
	float s = mod(season_t, 4.0);
	vec3 summer = mix(MOSS, MOSS_DEEP, hv);
	vec3 spring = mix(vec3(0.42, 0.56, 0.30), MOSS, hv);
	vec3 autumn = hv < 0.3 ? MOSS_DEEP : (hv < 0.55 ? vec3(0.70, 0.38, 0.18) : (hv < 0.8 ? WELD : MADDER));
	vec3 winter = hv < 0.45 ? MOSS_DEEP : WALNUT_LIGHT;
	if (s < 1.0) return mix(spring, summer, s);
	if (s < 2.0) return mix(summer, autumn, smoothstep(1.3, 2.0, s));
	if (s < 3.0) return mix(autumn, winter, smoothstep(2.6, 3.0, s));
	return mix(winter, spring, smoothstep(3.7, 4.0, s));
}

// A smooth offset of up to about half a tile, so the edges between kinds of ground wander like the edge
// of an appliqued patch instead of following the tile grid.
vec2 warp(vec2 t, float amount) {
	float nx = vnoise(t * 0.85 + vec2(3.1, 7.7)) + 0.5 * vnoise(t * 2.2 + vec2(11.0, 2.0));
	float ny = vnoise(t * 0.85 + vec2(9.4, 1.3)) + 0.5 * vnoise(t * 2.2 + vec2(5.0, 13.0));
	return (vec2(nx, ny) / 1.5 - 0.5) * 2.0 * amount;
}

float is_water(ivec2 t) {
	return water_of(cell(t)) != 0 ? 1.0 : 0.0;
}

// Water as a smooth field (bilinear over tile centres with eased weights): rounded banks, same topology.
float water_field(vec2 t) {
	vec2 g = t - 0.5;
	ivec2 g0 = ivec2(floor(g));
	vec2 gf = smoothstep(0.0, 1.0, fract(g));
	float a = is_water(g0);
	float b = is_water(g0 + ivec2(1, 0));
	float c = is_water(g0 + ivec2(0, 1));
	float d = is_water(g0 + ivec2(1, 1));
	float f = mix(mix(a, b, gf.x), mix(c, d, gf.x), gf.y);
	// A river stepping diagonally from tile to tile stays one ribbon: water on two diagonal corners is
	// bridged along that diagonal instead of pinching off into beads.
	vec2 q = fract(g);
	f = max(f, a * d * (1.0 - abs(q.x - q.y)));
	f = max(f, b * c * (1.0 - abs(q.x + q.y - 1.0)));
	return f;
}

float aux_field(vec2 t, int ch) {
	vec2 g = t - 0.5;
	ivec2 g0 = ivec2(floor(g));
	vec2 gf = fract(g);
	ivec2 hi = ivec2(map_size) - ivec2(1);
	vec4 a = texelFetch(aux_tex, clamp(g0, ivec2(0), hi), 0);
	vec4 b = texelFetch(aux_tex, clamp(g0 + ivec2(1, 0), ivec2(0), hi), 0);
	vec4 c = texelFetch(aux_tex, clamp(g0 + ivec2(0, 1), ivec2(0), hi), 0);
	vec4 d = texelFetch(aux_tex, clamp(g0 + ivec2(1, 1), ivec2(0), hi), 0);
	vec4 v = mix(mix(a, b, gf.x), mix(c, d, gf.x), gf.y);
	return ch == 0 ? v.r : (ch == 1 ? v.g : (ch == 2 ? v.b : v.a));
}

void fragment() {
	vec2 tile = UV * map_size;
	vec2 wp = tile * tile_px;
	vec2 wt = tile + warp(tile, 0.42);
	ivec2 ti = ivec2(floor(wt));
	vec4 d = cell(ti);
	int cls = int(d.r * 255.0 + 0.5);
	bool flood_zone = (int(d.a * 255.0 + 0.5) & 4) != 0;
	vec3 base = linen(wp);
	vec3 col = base;
	float soft = vnoise(tile * 0.3);

	// Water: a smooth field with a little wander of its own.
	vec2 wt_w = tile + warp(tile * 1.3, 0.18);
	float wf = water_field(wt_w);
	int wat_here = water_of(cell(ivec2(floor(wt_w))));
	if (wf > 0.5) {
		vec2 s = satin(wp, 0.0, 2.4, 14.0);
		vec3 w = wat_here == 2 ? mix(WOAD, WOAD_DEEP, 0.25) : WOAD;
		w = mix(w, WOAD_DEEP, smoothstep(0.6, 1.0, wf) * 0.25);
		col = mix(base * 0.85, w * s.y, s.x);
		float drift = wat_here == 2 ? time_s * 1.2 : time_s * 6.0 * flow_dir;
		float lane = fract(wp.y / 7.0 + soft * 0.5);
		float dash = fract((wp.x - drift) / 18.0 + floor(wp.y / 7.0) * 0.37);
		float run = step(0.46, lane) * step(lane, 0.58) * step(dash, 0.42) * smoothstep(0.55, 0.75, wf);
		col = mix(col, WOAD_PALE, run * 0.75);
		float ice = smoothstep(0.45, 0.9, snow) * step(2.6, mod(season_t, 4.0));
		if (ice > 0.0) {
			vec2 hs = satin(wp, 0.785, 3.0, 9.0);
			col = mix(col, mix(WOAD_PALE, SNOW, 0.5) * hs.y, ice * (0.55 + 0.35 * hs.x));
		}
		// The couched bank: a dark woad cord just inside the water's edge.
		float fw = max(fwidth(wf), 1e-4);
		float cord = 1.0 - smoothstep(fw * 1.0, fw * 2.4, abs(wf - 0.53));
		col = mix(col, WOAD_DEEP, cord * 0.95);
		COLOR = vec4(col, 1.0);
	} else {
		float fert = aux_field(tile, 0);
		if (cls == 0 || cls == 1 || cls == 3) {
			vec3 m = season_meadow(fert);
			if (cls == 1) m = mix(m, SAGE_DARK, 0.4);
			m *= 0.93 + 0.14 * soft;
			vec2 s = satin(wp, 0.62 + (soft - 0.5) * 0.5, 2.3, 9.0);
			col = mix(base, m * s.y, s.x);
		} else if (cls == 2) {
			vec2 s1 = satin(wp, 0.9, 3.2, 7.0);
			vec2 s2 = satin(wp, -0.9, 3.2, 7.0);
			vec3 r = mix(SLATE, SLATE_LIGHT, soft * 0.6);
			col = mix(base, r * s1.y, s1.x * 0.85);
			col = mix(col, r * 0.8, s2.x * 0.35);
		} else if (cls == 4) {
			vec2 s = satin(wp, 0.0, 2.6, 11.0);
			col = mix(base, mix(SAGE_LIGHT, WOAD_PALE, 0.25) * s.y, s.x);
			vec2 g = fract(wp / vec2(7.0, 9.0) + vec2(soft, 0.0));
			float reed = step(abs(g.x - 0.5), 0.07) * step(0.25, g.y) * step(g.y, 0.85);
			col = mix(col, WALNUT_LIGHT, reed * 0.8);
			float k = 1.0 - smoothstep(0.08, 0.14, length(fract(wp / 9.0 + 0.3) - 0.5));
			col = mix(col, WOAD_LIGHT, k * 0.8);
		} else if (cls == 5) {
			vec2 s = satin(wp, -0.5, 2.4, 8.0);
			vec3 hc = mix(HEATHER, vec3(0.62, 0.55, 0.40), 0.35 + 0.3 * soft);
			col = mix(base, hc * s.y, s.x);
			vec2 cellp = floor(wp / 8.0);
			vec2 q = fract(wp / 8.0) - 0.5 - (vec2(hash12(cellp), hash12(cellp + 3.1)) - 0.5) * 0.5;
			float knot = 1.0 - smoothstep(0.1, 0.17, length(q));
			col = mix(col, mix(MADDER, HEATHER, 0.4), knot * step(0.45, hash12(cellp + 9.0)));
		}
		if (show_fertility > 0.5) {
			vec2 q = fract(wp / 6.0) - 0.5;
			float dotm = 1.0 - smoothstep(0.14, 0.24, length(q));
			vec3 fc = fert < 0.5 ? mix(MADDER, WELD, fert * 2.0) : mix(WELD, MOSS_DEEP, (fert - 0.5) * 2.0);
			col = mix(col, fc, dotm * 0.95);
			col = mix(col, fc, 0.18);
		}
		// Clay near the banks: ochre seed stitches; stone: slate flecks.
		float clay = aux_field(tile, 1);
		if (clay > 0.12) {
			vec2 q = fract(wp / 5.0) - 0.5;
			float seed = (1.0 - smoothstep(0.05, 0.12, abs(q.x - q.y * 0.3))) * step(abs(q.y), 0.3);
			col = mix(col, OCHRE, seed * step(hash12(floor(wp / 5.0)), clay) * 0.7);
		}
		float stone = aux_field(tile, 2);
		if (stone > 0.25 && cls != 2) {
			vec2 q = fract(wp / 7.0) - 0.5;
			float fleck = 1.0 - smoothstep(0.1, 0.18, length(q * vec2(1.0, 1.6)));
			col = mix(col, SLATE, fleck * step(hash12(floor(wp / 7.0) + 2.0), stone) * 0.8);
		}
		// A sandy margin along the banks.
		float bank = smoothstep(0.22, 0.5, wf);
		col = mix(col, mix(LINEN_SHADE, OCHRE, 0.18), bank * 0.75);
		// Snow: couched white stitches gathering from the hollows up.
		float snow_n = vnoise(tile * 0.35) * 0.6 + vnoise(wp * 0.08) * 0.4;
		float cover = smoothstep(snow_n - 0.08, snow_n + 0.08, snow * 1.15);
		if (cover > 0.0) {
			vec2 s = satin(wp, 0.0, 2.0, 6.0);
			col = mix(col, SNOW * mix(0.93, 1.0, s.y), cover * mix(0.75, 1.0, s.x));
		}
		// Trees: crowns on a jittered half-tile grid in map space; each crown asks the tile under its
		// centre how many trees stand there. The front-most crown covering the pixel wins.
		float cell_px = tile_px * 0.5;
		vec2 cg = wp / cell_px;
		vec2 c0 = floor(cg);
		float best_y = -1e9;
		vec3 tree_col = vec3(0.0);
		float tree_a = 0.0;
		float shade = 0.0;
		for (int oy = -1; oy <= 1; oy++) {
			for (int ox = -1; ox <= 1; ox++) {
				vec2 cc = c0 + vec2(float(ox), float(oy));
				float h1 = hash12(cc * 1.31 + 0.7);
				float h2 = hash12(cc * 2.17 + 4.1);
				vec2 centre = (cc + 0.5 + (vec2(h1, h2) - 0.5) * 0.7) * cell_px;
				ivec2 ct = ivec2(floor(centre / tile_px));
				float n = cell(ct).g * 255.0 / 20.0;
				if (water_of(cell(ct)) != 0) continue;
				float dens = clamp(n / 9.0, 0.0, 1.0);
				if (hash12(cc * 0.73 + 9.3) >= dens) continue;
				float r = cell_px * (0.55 + 0.2 * h1);
				vec2 p = wp - centre;
				float sh = 1.0 - smoothstep(r - 1.0, r + 0.8, length(p - vec2(2.0, 2.6)));
				shade = max(shade, sh);
				float crown = 1.0 - smoothstep(r - 1.0, r, length(p));
				if (crown > 0.01 && centre.y > best_y) {
					best_y = centre.y;
					float hv = hash12(cc * 1.7);
					vec3 tc = tree_color(hv);
					float x1 = abs(fract((p.x + p.y) / 3.0) - 0.5);
					float x2 = abs(fract((p.x - p.y) / 3.0) - 0.5);
					float xs = 1.0 - smoothstep(0.12, 0.26, min(x1, x2));
					vec3 cc3 = mix(tc * 0.72, tc * 1.1, xs);
					cc3 = mix(cc3, tc * 1.25, (1.0 - smoothstep(0.0, r * 0.7, length(p + vec2(r * 0.3, r * 0.35)))) * 0.35);
					float cap = cover * smoothstep(-r, -r * 0.1, -p.y);
					cc3 = mix(cc3, SNOW, cap * 0.85);
					float rim = smoothstep(r - 2.2, r - 0.6, length(p));
					tree_col = mix(cc3, tc * 0.55, rim * 0.7);
					tree_a = crown;
				}
			}
		}
		col = mix(col, LINEN_DEEP * 0.75, shade * 0.4 * (1.0 - tree_a));
		col = mix(col, tree_col, tree_a);
		// Flood water over the flood plain.
		if (flood_zone && flood > 0.0) {
			vec2 s = satin(wp, 0.0, 2.6, 16.0);
			float ripple = step(0.5, fract(wp.y / 6.0 + sin(wp.x * 0.15 + time_s) * 0.15));
			vec3 fw = mix(WOAD_LIGHT, WOAD, ripple * 0.4) * s.y;
			col = mix(col, fw, flood * 0.82 * mix(0.8, 1.0, s.x));
		}
		// Stitched contour lines every few metres of height (bilinear height, dashed).
		vec2 g = tile - 0.5;
		ivec2 g0 = ivec2(floor(g));
		vec2 gf = fract(g);
		float h00 = cell(g0).b;
		float h10 = cell(g0 + ivec2(1, 0)).b;
		float h01 = cell(g0 + ivec2(0, 1)).b;
		float h11 = cell(g0 + ivec2(1, 1)).b;
		float hgt = mix(mix(h00, h10, gf.x), mix(h01, h11, gf.x), gf.y);
		float bands = hgt * 18.0;
		float fw2 = max(fwidth(bands), 1e-4);
		float line = 1.0 - smoothstep(0.0, fw2 * 1.6, abs(fract(bands + 0.5) - 0.5));
		float dashc = step(0.35, fract((wp.x + wp.y) / 11.0));
		col = mix(col, WALNUT_LIGHT * 0.9, line * dashc * 0.4 * (1.0 - tree_a));
		COLOR = vec4(col, 1.0);
	}
}
