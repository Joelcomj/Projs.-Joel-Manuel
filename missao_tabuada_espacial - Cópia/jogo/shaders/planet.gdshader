shader_type canvas_item;
render_mode unshaded;

// Planeta procedural em pseudo-3D: esfera iluminada, superfície por tipo,
// rotação, atmosfera, nuvens, lava emissiva e anéis com sombra do planeta.
// ptype: 0 rochoso, 1 gasoso, 2 gelo, 3 vulcânico, 4 terrestre, 5 lua

uniform float extent = 1.35;       // meia largura do quad, em raios do planeta
uniform int ptype = 0;
uniform vec3 col_a = vec3(0.6, 0.5, 0.4);
uniform vec3 col_b = vec3(0.3, 0.25, 0.2);
uniform vec3 col_c = vec3(0.9, 0.8, 0.6);
uniform vec3 atmo_col = vec3(0.4, 0.7, 1.0);
uniform float atmo = 0.4;
uniform float seed = 0.0;
uniform float spin = 0.0;
uniform float cloud_spin = 0.0;
uniform float tilt = 0.2;
uniform vec3 light_dir = vec3(-0.55, -0.40, 0.72);
uniform bool has_ring = false;
uniform float ring_angle = -0.3;
uniform float ring_flat = 0.3;
uniform float ring_in = 1.4;
uniform float ring_out = 2.25;
uniform vec3 ring_col = vec3(0.85, 0.75, 0.6);
uniform float fade = 1.0;
uniform int octaves = 5;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float hash11(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		if (i >= octaves) {
			break;
		}
		v += a * noise3(p);
		p = p * 2.02 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

float ridged(vec3 p) {
	return 1.0 - abs(noise3(p) * 2.0 - 1.0);
}

mat3 rot_y(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

mat3 rot_z(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

mat2 rot2(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

vec4 over(vec4 top, vec4 bottom) {
	float a = top.a + bottom.a * (1.0 - top.a);
	vec3 c = (top.rgb * top.a + bottom.rgb * bottom.a * (1.0 - top.a)) / max(a, 0.0001);
	return vec4(c, a);
}

void fragment() {
	vec2 uv = (UV * 2.0 - 1.0) * extent;
	float d = length(uv);
	float aa = max(fwidth(d) * 1.2, 0.002);
	vec3 L = normalize(light_dir);
	vec2 Ls = normalize(L.xy);
	vec4 outc = vec4(0.0);

	// --- brilho atmosférico externo ---
	if (atmo > 0.0 && d > 1.0 - aa) {
		float aw = 0.05 + 0.16 * atmo;
		float g = 1.0 - smoothstep(1.0, 1.0 + aw, d);
		g = g * g;
		float side = clamp(dot(uv / max(d, 0.0001), Ls) * 0.55 + 0.5, 0.08, 1.0);
		outc = vec4(atmo_col, g * side * atmo * 0.9);
	}

	// --- anéis ---
	vec4 ring_c = vec4(0.0);
	bool ring_front = false;
	if (has_ring) {
		vec2 ruv = rot2(ring_angle) * uv;
		float rr = length(vec2(ruv.x, ruv.y / ring_flat));
		float raa = fwidth(rr) * 1.5 + 0.001;
		float inside = smoothstep(ring_in - raa, ring_in + raa, rr) * (1.0 - smoothstep(ring_out - raa, ring_out + raa, rr));
		float k = clamp((rr - ring_in) / (ring_out - ring_in), 0.0, 1.0);
		float bands = 0.6 + 0.4 * sin(k * 46.0 + seed * 3.0) * sin(k * 13.0 + seed);
		float gap = smoothstep(0.30, 0.34, k) * (1.0 - smoothstep(0.38, 0.42, k));
		float dens = clamp(bands, 0.0, 1.0) * (1.0 - gap * 0.9) * (0.55 + 0.45 * smoothstep(0.0, 0.25, k)) * (1.0 - 0.6 * smoothstep(0.75, 1.0, k));
		vec3 rc = ring_col * (0.75 + 0.35 * hash11(floor(k * 60.0) + seed));
		ring_front = ruv.y > 0.0;
		if (!ring_front) {
			// sombra projetada do planeta sobre a parte de trás do anel
			float along = dot(uv, -Ls);
			float perp = abs(dot(uv, vec2(-Ls.y, Ls.x)));
			rc *= 1.0 - 0.82 * (1.0 - smoothstep(0.85, 1.0, perp)) * step(0.0, along);
		}
		ring_c = vec4(rc, inside * dens * 0.85);
		if (!ring_front) {
			outc = over(ring_c, outc);
		}
	}

	// --- corpo do planeta ---
	if (d < 1.0) {
		float z = sqrt(max(1.0 - d * d, 0.0));
		vec3 n = vec3(uv, z);
		vec3 p = rot_y(spin) * (rot_z(tilt) * n);
		vec3 sp = p + vec3(seed);
		vec3 base = col_a;
		vec3 emit_c = vec3(0.0);
		float spec_mask = 0.0;

		if (ptype == 1) {
			// gigante gasoso: faixas turbulentas + tempestade
			float warp = fbm(sp * vec3(1.6, 0.5, 1.6) * 1.6);
			float b1 = sin(p.y * 9.0 + warp * 4.5 + seed) * 0.5 + 0.5;
			float b2 = sin(p.y * 24.0 + warp * 7.0) * 0.5 + 0.5;
			base = mix(col_a, col_b, b1);
			base = mix(base, col_c, b2 * 0.35);
			vec3 storm_dir = normalize(vec3(0.55, 0.28, 0.78));
			float sd = distance(p, storm_dir);
			float storm = 1.0 - smoothstep(0.0, 0.2, sd);
			float swirl = sin(sd * 60.0 - warp * 8.0) * 0.5 + 0.5;
			base = mix(base, mix(col_c, col_b * 1.3, swirl * 0.5), storm * 0.85);
			base *= 0.72 + 0.28 * z;
		} else if (ptype == 2) {
			// planeta de gelo: placas e rachaduras azuis
			float h = fbm(sp * 3.0);
			base = mix(col_b, col_a, smoothstep(0.3, 0.7, h));
			float crack = smoothstep(0.90, 0.985, ridged(sp * 5.5));
			base = mix(base, col_c, crack * 0.75);
			base = mix(base, vec3(0.95, 0.98, 1.0), smoothstep(0.62, 0.88, abs(p.y)));
			spec_mask = 0.35;
		} else if (ptype == 3) {
			// vulcânico: basalto escuro com rios de lava emissivos
			float h = fbm(sp * 2.8);
			base = mix(col_b, col_a, smoothstep(0.3, 0.7, h));
			float lava = smoothstep(0.86, 0.975, ridged(sp * 4.6)) + smoothstep(0.66, 0.74, h) * 0.7;
			lava = clamp(lava, 0.0, 1.0);
			float flick = 0.75 + 0.45 * noise3(sp * 14.0 + vec3(TIME * 0.6));
			base = mix(base, col_c * 0.5, lava);
			emit_c = col_c * lava * flick * 1.1;
		} else if (ptype == 4) {
			// terrestre: oceanos, continentes, montanhas e calotas
			float h = fbm(sp * 2.2);
			float land = smoothstep(0.50, 0.525, h);
			vec3 ocean = mix(col_a * 0.55, col_a * 1.15, smoothstep(0.32, 0.5, h));
			vec3 ground = mix(col_b, col_c, smoothstep(0.56, 0.72, h));
			base = mix(ocean, ground, land);
			base = mix(base, vec3(0.94, 0.96, 0.98), smoothstep(0.78, 0.86, abs(p.y) + (h - 0.5) * 0.25));
			spec_mask = 1.0 - land;
		} else {
			// rochoso / lua: relevo e crateras
			float h = fbm(sp * 2.5);
			base = mix(col_b, col_a, smoothstep(0.3, 0.7, h));
			float cscale = ptype == 5 ? 8.0 : 6.0;
			float c = noise3(sp * cscale + vec3(4.1));
			float rim = smoothstep(0.62, 0.66, c) - smoothstep(0.68, 0.74, c);
			base *= 1.0 - 0.28 * smoothstep(0.68, 0.76, c);
			base += col_c * rim * 0.16;
			base *= 0.85 + 0.3 * noise3(sp * 18.0);
		}

		float ndl = dot(n, L);
		float dif = smoothstep(-0.10, 0.30, ndl) * (0.30 + 0.70 * clamp(ndl, 0.0, 1.0));
		vec3 col = base * (0.025 + dif * 1.2);

		if (spec_mask > 0.0) {
			vec3 hv = normalize(L + vec3(0.0, 0.0, 1.0));
			col += vec3(0.9, 0.95, 1.0) * pow(max(dot(n, hv), 0.0), 36.0) * spec_mask * 0.55;
		}
		if (ptype == 4) {
			vec3 pc = rot_y(cloud_spin) * (rot_z(tilt) * n);
			float cl = smoothstep(0.50, 0.72, fbm(pc * 3.2 + vec3(seed + 11.0)));
			col = mix(col, vec3(1.0) * (0.03 + dif * 1.15), cl * 0.85);
		}
		col += emit_c;
		float fres = pow(1.0 - z, 2.2);
		col += atmo_col * fres * atmo * (0.08 + dif * 1.0);

		float body = 1.0 - smoothstep(1.0 - aa, 1.0, d);
		outc = over(vec4(col, body), outc);
	}

	if (has_ring && ring_front) {
		outc = over(ring_c, outc);
	}

	COLOR = vec4(outc.rgb, outc.a * fade);
}
