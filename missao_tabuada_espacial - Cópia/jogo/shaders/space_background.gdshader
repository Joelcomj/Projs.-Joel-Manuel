shader_type canvas_item;
render_mode unshaded;

// Fundo panorâmico: imagem de nebulosa (com troca suave por nível),
// poeira cósmica procedural, galáxias distantes e 3 camadas de estrelas
// com paralaxe, cores por temperatura e cintilação.

uniform sampler2D pano_a : filter_linear, repeat_disable;
uniform sampler2D pano_b : filter_linear, repeat_disable;
uniform float pano_mix = 0.0;        // 0 = pano_a, 1 = pano_b
uniform float pano_strength = 0.0;   // 0 enquanto nenhuma imagem carregou
uniform vec2 pano_shift = vec2(0.0); // deslocamento da panorâmica (uv)
uniform vec2 screen_px = vec2(1280.0, 720.0);
uniform vec2 view_offset = vec2(0.0); // paralaxe da camada mais próxima (px)
uniform float time_s = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6));
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = m * p + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

vec3 star_temp(float h) {
	if (h < 0.12) {
		return vec3(1.0, 0.62, 0.45);
	}
	if (h < 0.30) {
		return vec3(1.0, 0.88, 0.70);
	}
	if (h < 0.75) {
		return vec3(0.95, 0.97, 1.0);
	}
	return vec3(0.70, 0.82, 1.0);
}

vec3 star_layer(vec2 px, float cell, float density, float rmin, float rmax, float bright, float sd) {
	vec2 g = px / cell;
	vec2 id = floor(g);
	vec2 f = fract(g);
	vec3 acc = vec3(0.0);
	float h = hash21(id + sd);
	if (h < density) {
		vec2 pos = vec2(hash21(id + sd + 3.7), hash21(id + sd + 9.1)) * 0.8 + 0.1;
		float dpx = length(f - pos) * cell;
		float hs = hash21(id + sd + 17.3);
		float r = mix(rmin, rmax, hs * hs * hs);
		float core = 1.0 - smoothstep(r * 0.5, r + 0.6, dpx);
		float halo = exp(-dpx * dpx / (r * r * 6.0)) * 0.35;
		float tw = 0.7 + 0.3 * sin(time_s * (1.5 + hs * 4.0) + h * 60.0);
		acc = star_temp(hash21(id + sd + 5.5)) * (core + halo) * bright * tw * (0.4 + 0.6 * hs);
	}
	return acc;
}

vec3 galaxy(vec2 p, vec2 c, float size, float ang, float incl, vec3 tint) {
	float ca = cos(ang);
	float sa = sin(ang);
	vec2 q = mat2(vec2(ca, sa), vec2(-sa, ca)) * (p - c);
	q.y /= incl;
	float r = length(q) / size;
	float a = atan(q.y, q.x);
	float arms = 0.5 + 0.5 * sin(a * 2.0 - log(r + 0.001) * 6.0);
	float disk = exp(-r * 3.2);
	float core = exp(-r * r * 60.0);
	return tint * (disk * (0.35 + 0.65 * arms) * 0.5 + core * 1.1) * (1.0 - smoothstep(0.4, 1.2, r));
}

void fragment() {
	vec2 px = UV * screen_px;
	float sa = screen_px.x / screen_px.y;

	// --- base: espaço profundo ---
	vec3 col = mix(vec3(0.006, 0.012, 0.03), vec3(0.02, 0.018, 0.05), UV.y);

	// --- panorâmica (cobre a tela, com folga para paralaxe) ---
	if (pano_strength > 0.0) {
		float ia = 16.0 / 9.0;
		vec2 cuv = UV - 0.5;
		if (sa > ia) {
			cuv.y *= ia / sa;
		} else {
			cuv.x *= sa / ia;
		}
		cuv = cuv * 0.84 + pano_shift + 0.5;
		vec3 pa = texture(pano_a, cuv).rgb;
		vec3 pb = texture(pano_b, cuv).rgb;
		vec3 pano = mix(pa, pb, pano_mix);
		pano = pow(pano, vec3(1.08)) * 0.88;
		col = mix(col, pano, pano_strength);
	}

	// --- poeira cósmica e faixas escuras ---
	vec2 q = (px + view_offset * 0.08) / screen_px.y * 1.6;
	float n1 = fbm2(q + vec2(time_s * 0.004, 0.0));
	float n2 = fbm2(q * 2.3 - vec2(0.0, time_s * 0.003) + n1 * 1.5);
	float neb = smoothstep(0.42, 0.85, n2);
	vec3 nc = mix(vec3(0.05, 0.30, 0.42), vec3(0.55, 0.28, 0.12), smoothstep(0.3, 0.7, n1));
	float lanes = smoothstep(0.55, 0.8, fbm2(q * 3.1 + vec2(7.0, 2.0)));
	col *= 1.0 - lanes * 0.35;
	col += nc * neb * mix(0.42, 0.16, pano_strength);

	// --- galáxias distantes ---
	vec2 gp = px + view_offset * 0.05;
	float gs = screen_px.y;
	float gal_k = mix(0.55, 0.3, pano_strength);
	col += galaxy(gp, vec2(screen_px.x * 0.18, gs * 0.22), gs * 0.07, 0.6, 0.38, vec3(0.75, 0.82, 1.0)) * gal_k;
	col += galaxy(gp, vec2(screen_px.x * 0.83, gs * 0.74), gs * 0.045, -0.9, 0.55, vec3(1.0, 0.85, 0.7)) * gal_k;

	// --- estrelas em 3 camadas de profundidade ---
	vec3 stars = star_layer(px + view_offset * 0.2, 6.0, 0.10, 0.5, 1.0, 0.55, 1.0);
	stars += star_layer(px + view_offset * 0.5, 14.0, 0.12, 0.7, 1.6, 0.8, 37.0);
	stars += star_layer(px + view_offset, 38.0, 0.10, 1.0, 2.6, 1.15, 91.0);
	col += stars * (1.0 - lanes * 0.5);

	// --- vinheta ---
	vec2 vc = (UV - 0.5) * vec2(sa, 1.0);
	col *= 1.0 - 0.38 * pow(clamp(length(vc) * 0.9, 0.0, 1.0), 2.2);

	COLOR = vec4(col, 1.0);
}
