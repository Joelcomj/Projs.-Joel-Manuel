extends Node2D
## AMBIENTE ESPACIAL 3D (procedural, sem ficheiros externos)
## Camadas: gradiente -> nebulosas/galáxias/estrelas (aditivo) -> planetas (shader 3D)
##          -> rochas -> estrelas rápidas/poeira/cometa (aditivo).
## Os planetas têm posição 3D real (x, y, z) e aproximam-se da nave.

const FOC := 620.0
const Z_FAR := 3600.0
const Z_KILL := 40.0
const STEPS := 14

const PLANET_SHADER := """
shader_type canvas_item;
uniform sampler2D albedo : filter_linear, repeat_enable;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform float has_clouds = 0.0;
uniform float rot = 0.0;
uniform float cloud_rot = 0.0;
uniform vec3 light = vec3(-0.6, -0.5, 0.62);
uniform vec4 atmo_col : source_color = vec4(0.4, 0.6, 1.0, 1.0);
uniform float atmo_str = 0.0;
uniform float emit = 0.0;
uniform vec4 emit_col : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float quad = 1.3;
uniform float ring = 0.0;
uniform vec3 ring_n = vec3(0.2, 0.9, 0.35);
uniform vec4 ring_col : source_color = vec4(0.85, 0.75, 0.6, 1.0);
uniform vec2 ring_r = vec2(1.35, 2.2);
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * quad;
	float d = length(p);
	vec3 L = normalize(light);
	vec4 col = vec4(0.0);
	float zs = -1.0;
	if (d < 1.0) {
		zs = sqrt(max(1.0 - d * d, 0.0));
		vec3 n = vec3(p.x, p.y, zs);
		float lon = atan(n.x, n.z) / TAU + 0.5 + rot;
		float lat = asin(clamp(n.y, -1.0, 1.0)) / PI + 0.5;
		vec4 tex = texture(albedo, vec2(lon, lat));
		vec3 base = tex.rgb;
		if (has_clouds > 0.5) {
			float c = texture(clouds, vec2(lon + cloud_rot, lat)).r;
			base = mix(base, vec3(1.0), c * 0.8);
		}
		float ndl = dot(n, L);
		float diff = smoothstep(-0.10, 0.60, ndl);
		vec3 lit = base * (0.05 + 0.95 * diff);
		lit += emit_col.rgb * tex.a * emit * (1.0 - diff * 0.6);
		float fres = pow(1.0 - zs, 2.5);
		lit += atmo_col.rgb * fres * atmo_str * (0.2 + 0.8 * smoothstep(-0.3, 0.6, ndl));
		col = vec4(lit, smoothstep(1.0, 0.985, d));
	} else if (atmo_str > 0.0) {
		float g = exp(-(d - 1.0) * 12.0) * atmo_str * 0.55;
		float side = 0.25 + 0.75 * smoothstep(-0.4, 0.8, dot(normalize(p), normalize(L.xy)));
		col = vec4(atmo_col.rgb, g * side);
	}
	if (ring > 0.5) {
		vec3 N = normalize(ring_n);
		float t = -(N.x * p.x + N.y * p.y) / N.z;
		vec3 H = vec3(p.x, p.y, t);
		float rr = length(H);
		if (rr > ring_r.x && rr < ring_r.y) {
			float u = (rr - ring_r.x) / (ring_r.y - ring_r.x);
			float band = 0.6 + 0.4 * sin(u * 46.0 + sin(u * 9.0) * 2.0);
			float dens = band * smoothstep(0.0, 0.05, u) * smoothstep(1.0, 0.92, u);
			dens *= 1.0 - 0.85 * (1.0 - smoothstep(0.0, 0.03, abs(u - 0.58)));
			float h = dot(H, L);
			float sh = 1.0;
			if (h < 0.0) {
				float dist = length(H - L * h);
				sh = smoothstep(0.9, 1.05, dist) * 0.85 + 0.15;
			}
			vec3 rc = ring_col.rgb * (0.25 + 0.75 * abs(dot(N, L))) * sh;
			bool front = (d >= 1.0) || (t > zs);
			if (front) {
				float a = dens * 0.92;
				float oa = a + col.a * (1.0 - a);
				if (oa > 0.0001) {
					col.rgb = (rc * a + col.rgb * col.a * (1.0 - a)) / oa;
				}
				col.a = oa;
			}
		}
	}
	COLOR = vec4(col.rgb, col.a * fade);
}
"""

var S := Vector2(1280, 720)
var K := 1.0
var quality := 2          # 0 baixo, 1 médio, 2 alto
var low_res := false      # texturas menores (telemóvel)
var cam := Vector2.ZERO
var travel := 1.0         # velocidade de viagem (afeta planetas e estrelas)
var t := 0.0
var step := 0
var light := Vector3(-0.60, -0.50, 0.62).normalized()

var tex := {}
var glow: GradientTexture2D
var vignette: GradientTexture2D
var white: ImageTexture
var shader: Shader

var far_stars: Array = []        # Vector4(u, v, tamanho, fase)
var far_cols := PackedColorArray()
var near_stars: Array = []       # Vector3(x, y, z)
var dust: Array = []
var planets: Array = []
var rocks: Array = []
var comet := {}
var comet_t := 12.0
var spawn_t := 1.0
var last_kind := ""

var add_a: Node2D
var planet_layer: Node2D
var rock_layer: Node2D
var add_b: Node2D

var galaxies := [
	{"p": Vector2(0.78, 0.22), "r": 150.0, "par": 0.012, "rot": 0.4, "tex": "gal0", "tilt": 0.5},
	{"p": Vector2(0.18, 0.72), "r": 110.0, "par": 0.020, "rot": -0.9, "tex": "gal1", "tilt": 0.35},
	{"p": Vector2(0.52, 0.12), "r": 70.0, "par": 0.008, "rot": 1.3, "tex": "gal0", "tilt": 0.7},
]


func _ready() -> void:
	show_behind_parent = true
	add_a = _layer(true)
	add_a.draw.connect(_draw_add_a)
	planet_layer = _layer(false)
	rock_layer = _layer(false)
	rock_layer.draw.connect(_draw_rocks)
	add_b = _layer(true)
	add_b.draw.connect(_draw_add_b)


func _layer(additive: bool) -> Node2D:
	var n := Node2D.new()
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = m
	add_child(n)
	return n


# ---------------------------------------------------------------
# GERAÇÃO PROCEDURAL (um passo por chamada, para mostrar progresso)
# ---------------------------------------------------------------
func is_ready() -> bool:
	return step >= STEPS


func progress() -> float:
	return float(step) / float(STEPS)


func gen_step() -> void:
	match step:
		0:
			shader = Shader.new()
			shader.code = PLANET_SHADER
			var wi := Image.create(2, 2, false, Image.FORMAT_RGBA8)
			wi.fill(Color(1, 1, 1, 1))
			white = ImageTexture.create_from_image(wi)
			glow = _radial([0.0, 0.35, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
			vignette = _radial([0.0, 0.55, 1.0], [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0.01, 0.04, 0.78)])
			vignette.width = 256
			vignette.height = 144
			vignette.fill_to = Vector2(1.0, 0.5)
		1: tex["neb0"] = _nebula(101, Color(0.45, 0.18, 0.85), Color(0.9, 0.25, 0.6))
		2: tex["neb1"] = _nebula(202, Color(0.10, 0.45, 0.85), Color(0.15, 0.85, 0.8))
		3: tex["neb2"] = _nebula(303, Color(0.85, 0.35, 0.2), Color(0.55, 0.2, 0.7))
		4: tex["gal0"] = _galaxy(1.0, Color(0.55, 0.65, 1.0), Color(1.0, 0.85, 0.6))
		5: tex["gal1"] = _galaxy(-1.3, Color(0.8, 0.55, 1.0), Color(1.0, 0.8, 0.7))
		6: tex["rocky_grey"] = _planet_tex("rocky", Color(0.22, 0.21, 0.22), Color(0.62, 0.6, 0.58), 31)
		7: tex["rocky_red"] = _planet_tex("rocky", Color(0.35, 0.14, 0.08), Color(0.82, 0.45, 0.25), 32)
		8: tex["gas_orange"] = _planet_tex("gas", Color(0.85, 0.55, 0.3), Color(0.98, 0.9, 0.7), 33)
		9: tex["gas_blue"] = _planet_tex("gas", Color(0.2, 0.4, 0.75), Color(0.75, 0.9, 0.98), 34)
		10: tex["ice"] = _planet_tex("ice", Color.WHITE, Color.WHITE, 35)
		11: tex["volcanic"] = _planet_tex("volcanic", Color.WHITE, Color.WHITE, 36)
		12:
			tex["earth"] = _planet_tex("earth", Color.WHITE, Color.WHITE, 37)
			tex["clouds"] = _planet_tex("clouds", Color.WHITE, Color.WHITE, 38)
		13:
			_init_stars()
			for i in 4:
				_spawn_planet(true)
	step += 1


func _radial(offs: Array, cols: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	return gt


func _noise(seed_: int, freq: float, oct: int = 4, kind: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = kind
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = oct
	return n


func _sn(n: FastNoiseLite, lon: float, lat: float, sc: float) -> float:
	var cl := cos(lat)
	return n.get_noise_3d(cl * cos(lon) * sc, sin(lat) * sc, cl * sin(lon) * sc)


func _nebula(seed_: int, c1: Color, c2: Color) -> ImageTexture:
	var w := 144 if low_res else 224
	var h := int(w * 9.0 / 16.0)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n1 := _noise(seed_, 3.2 / float(w), 5)
	var n2 := _noise(seed_ + 7, 2.0 / float(w), 3)
	for y in h:
		var v := float(y) / float(h)
		var fy := smoothstep(0.0, 0.2, v) * smoothstep(1.0, 0.8, v)
		for x in w:
			var u := float(x) / float(w)
			var fx := smoothstep(0.0, 0.2, u) * smoothstep(1.0, 0.8, u)
			var d := n1.get_noise_2d(x, y) * 0.5 + 0.5
			var m := n2.get_noise_2d(x, y) * 0.5 + 0.5
			var dens := smoothstep(0.40, 0.85, d)
			var col := c1.lerp(c2, m)
			col = col.lerp(Color(1, 1, 1), smoothstep(0.72, 1.0, d) * 0.45)
			col.a = dens * 0.62 * fx * fy
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _galaxy(spin: float, c_arm: Color, c_core: Color) -> ImageTexture:
	var w := 96 if low_res else 128
	var img := Image.create(w, w, false, Image.FORMAT_RGBA8)
	for y in w:
		for x in w:
			var p := Vector2(float(x) / w * 2.0 - 1.0, float(y) / w * 2.0 - 1.0)
			var r := p.length()
			var th := atan2(p.y, p.x)
			var arms := pow(0.5 + 0.5 * cos(2.0 * th - r * 9.0 * spin), 3.0)
			var dens := exp(-r * 3.0) * (0.2 + 0.9 * arms) * smoothstep(1.0, 0.75, r)
			var core := exp(-r * r * 45.0)
			var col := c_arm.lerp(c_core, clampf(core * 1.4, 0.0, 1.0))
			col.a = clampf(dens * 0.9 + core, 0.0, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _planet_tex(kind: String, ca: Color, cb: Color, seed_: int) -> ImageTexture:
	var w := 160 if low_res else 256
	var h := w / 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n1 := _noise(seed_, 1.0, 5)
	var n2 := _noise(seed_ + 5, 1.0, 3)
	var cell := _noise(seed_ + 9, 1.0, 1, FastNoiseLite.TYPE_CELLULAR)
	for y in h:
		var lat := ((float(y) + 0.5) / float(h) - 0.5) * PI
		for x in w:
			var lon := (float(x) + 0.5) / float(w) * TAU
			var c := Color(0, 0, 0, 1)
			match kind:
				"rocky":
					var hh := _sn(n1, lon, lat, 2.2) * 0.5 + 0.5
					var dd := _sn(n2, lon, lat, 6.0) * 0.5 + 0.5
					var cr := _sn(cell, lon, lat, 4.0)
					c = ca.lerp(cb, hh)
					c = c * (0.8 + 0.4 * dd)
					c = c * (0.65 + 0.35 * clampf((cr + 1.0) * 1.1, 0.0, 1.0))
					c.a = 1.0
				"gas":
					var warp := _sn(n1, lon, lat, 2.0)
					var b1 := sin(lat * 13.0 + warp * 3.0) * 0.5 + 0.5
					var b2 := sin(lat * 31.0 + warp * 5.0) * 0.5 + 0.5
					c = ca.lerp(cb, b1).lerp(ca.darkened(0.35), b2 * 0.35)
					c = c * (0.9 + 0.2 * _sn(n2, lon, lat, 8.0))
					c.a = 1.0
				"ice":
					var hh := _sn(n1, lon, lat, 2.5) * 0.5 + 0.5
					c = Color(0.74, 0.88, 0.98).lerp(Color(0.97, 0.99, 1.0), hh)
					var rr := 1.0 - absf(_sn(n2, lon, lat, 4.0))
					if rr > 0.92:
						c = c.lerp(Color(0.3, 0.55, 0.85), clampf((rr - 0.92) * 12.0, 0.0, 1.0))
					c.a = 1.0
				"volcanic":
					var hh := _sn(n1, lon, lat, 2.5) * 0.5 + 0.5
					c = Color(0.10, 0.08, 0.08).lerp(Color(0.30, 0.20, 0.15), hh)
					var rr := 1.0 - absf(_sn(n2, lon, lat, 3.5))
					c.a = smoothstep(0.89, 0.965, rr)
				"earth":
					var land := _sn(n1, lon, lat, 2.0) * 0.5 + 0.5 + 0.12 * _sn(n2, lon, lat, 6.0)
					if land < 0.47:
						c = Color(0.02, 0.10, 0.36).lerp(Color(0.10, 0.36, 0.68), smoothstep(0.28, 0.47, land))
					elif land < 0.50:
						c = Color(0.76, 0.70, 0.45)
					elif land < 0.66:
						c = Color(0.14, 0.42, 0.14).lerp(Color(0.36, 0.5, 0.2), smoothstep(0.5, 0.66, land))
					else:
						c = Color(0.4, 0.32, 0.24).lerp(Color(0.96, 0.96, 0.96), smoothstep(0.66, 0.85, land))
					var ice := smoothstep(1.15, 1.35, absf(lat) + 0.15 * _sn(n2, lon, lat, 3.0))
					c = c.lerp(Color(0.95, 0.97, 1.0), ice)
					c.a = 1.0
				"clouds":
					var cv := _sn(n1, lon, lat, 3.0) * 0.5 + 0.5 + 0.2 * _sn(n2, lon, lat, 5.0)
					var v := smoothstep(0.52, 0.80, cv)
					c = Color(v, v, v, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------
# ESTRELAS / POEIRA
# ---------------------------------------------------------------
func apply_quality(q: int) -> void:
	quality = q
	if step >= STEPS:
		_init_stars()


func _init_stars() -> void:
	far_stars.clear()
	far_cols = PackedColorArray()
	var palette := [Color(1, 1, 1), Color(0.75, 0.85, 1.0), Color(1.0, 0.92, 0.75), Color(1.0, 0.72, 0.5), Color(0.62, 0.72, 1.0)]
	var n: int = [150, 280, 460][quality]
	for i in n:
		far_stars.append(Vector4(randf(), randf(), pow(randf(), 3.0) * 2.4 + 0.6, randf() * TAU))
		far_cols.append(palette[randi() % palette.size()])
	near_stars.clear()
	for i in [70, 120, 180][quality]:
		near_stars.append(Vector3(randf_range(-1000, 1000), randf_range(-700, 700), randf_range(0.2, 6.0)))
	dust.clear()
	for i in [14, 28, 44][quality]:
		dust.append(Vector3(randf_range(-900, 900), randf_range(-600, 600), randf_range(0.3, 4.0)))


func _update_stars(dt: float) -> void:
	var sp := 0.12 + 0.7 * travel
	for i in near_stars.size():
		var s: Vector3 = near_stars[i]
		s.z -= sp * dt
		if s.z < 0.2:
			s = Vector3(randf_range(-1000, 1000), randf_range(-700, 700), 6.0)
		near_stars[i] = s
	for i in dust.size():
		var d: Vector3 = dust[i]
		d.z -= sp * 1.6 * dt
		if d.z < 0.25:
			d = Vector3(randf_range(-900, 900), randf_range(-600, 600), 4.0)
		dust[i] = d


# ---------------------------------------------------------------
# PLANETAS
# ---------------------------------------------------------------
func _pick_kind() -> String:
	var kinds := ["rocky", "gas", "ice", "volcanic", "earth", "ringed"]
	var weights := [2.0, 2.0, 2.0, 1.5, 1.6, 1.6]
	for tries in 6:
		var total := 0.0
		for w in weights:
			total += w
		var r := randf() * total
		for i in kinds.size():
			r -= weights[i]
			if r <= 0.0:
				if kinds[i] != last_kind:
					last_kind = kinds[i]
					return kinds[i]
				break
	return kinds[randi() % kinds.size()]


func _spawn_planet(initial: bool = false) -> void:
	var kind := _pick_kind()
	var roll := randf()
	var R := 0.0
	var z := Z_FAR + randf_range(0.0, 200.0)
	if roll < 0.24:
		R = randf_range(220.0, 380.0)         # gigante distante
	elif roll < 0.68:
		R = randf_range(70.0, 160.0)          # médio
		z = randf_range(2500.0, 3300.0)
	else:
		R = randf_range(26.0, 62.0)           # pequeno e próximo: passa rente à nave
		z = randf_range(1500.0, 2400.0)
	match kind:
		"gas", "ringed":
			R *= 1.25
		"rocky", "volcanic":
			R *= 0.8
	if initial:
		z = randf_range(500.0, Z_FAR * 0.9)
	var ang := randf() * TAU
	var dist := R * randf_range(1.4, 3.2) + 70.0
	var p := {
		"kind": kind, "R": R, "x": cos(ang) * dist, "y": sin(ang) * dist * 0.7, "z": z,
		"spd": randf_range(0.85, 1.2), "vx": randf_range(-12.0, 12.0), "vy": randf_range(-8.0, 8.0),
		"rot": randf(), "rs": randf_range(0.01, 0.05) * (1.0 if randf() < 0.8 else -1.0),
		"crot": 0.0, "age": 0.0, "parent": null, "quad": 1.3, "col": Color.WHITE, "moon": false,
	}
	_setup_planet_node(p)
	planets.append(p)
	if R > 120.0 and randf() < 0.55 and kind != "ringed":
		for m in randi_range(1, 2):
			_spawn_moon(p, m)


func _spawn_moon(par: Dictionary, idx: int) -> void:
	var m := {
		"kind": "moon", "R": float(par["R"]) * randf_range(0.14, 0.26), "x": 0.0, "y": 0.0, "z": 0.0,
		"spd": 1.0, "vx": 0.0, "vy": 0.0, "rot": randf(), "rs": 0.03, "crot": 0.0, "age": 0.0,
		"parent": par, "quad": 1.3, "col": Color(0.7, 0.7, 0.72), "moon": true,
		"orb": float(par["R"]) * (2.2 + 0.9 * idx + randf() * 0.5), "oa": randf() * TAU, "os": randf_range(0.25, 0.7),
	}
	_setup_planet_node(m)
	planets.append(m)


func _setup_planet_node(p: Dictionary) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var kind: String = p["kind"]
	var tname := "rocky_grey"
	var atmo := 0.0
	var acol := Color(0.4, 0.6, 1.0)
	var col := Color(0.7, 0.7, 0.7)
	match kind:
		"rocky":
			var red := randf() < 0.6
			tname = "rocky_red" if red else "rocky_grey"
			atmo = 0.3 if red else 0.0
			acol = Color(1.0, 0.6, 0.4)
			col = Color(0.8, 0.45, 0.3) if red else Color(0.6, 0.6, 0.6)
		"gas":
			var orange := randf() < 0.5
			tname = "gas_orange" if orange else "gas_blue"
			atmo = 0.45
			acol = Color(1.0, 0.75, 0.5) if orange else Color(0.5, 0.75, 1.0)
			col = Color(0.95, 0.7, 0.4) if orange else Color(0.4, 0.6, 0.9)
		"ringed":
			var orange2 := randf() < 0.6
			tname = "gas_orange" if orange2 else "gas_blue"
			atmo = 0.3
			acol = Color(1.0, 0.8, 0.55) if orange2 else Color(0.55, 0.8, 1.0)
			col = Color(0.95, 0.75, 0.5)
			mat.set_shader_parameter("ring", 1.0)
			var a := randf() * TAU
			var nz := randf_range(0.26, 0.42)
			var s := sqrt(1.0 - nz * nz)
			mat.set_shader_parameter("ring_n", Vector3(sin(a) * s * 0.6, cos(a) * s * 0.6 + 0.4 * s, nz))
			mat.set_shader_parameter("ring_col", Color(0.9, 0.82, 0.68).lerp(Color(0.7, 0.8, 0.95), randf() * 0.5))
			mat.set_shader_parameter("ring_r", Vector2(1.4, randf_range(2.0, 2.3)))
			p["quad"] = 2.6
		"ice":
			tname = "ice"
			atmo = 0.6
			acol = Color(0.6, 0.9, 1.0)
			col = Color(0.8, 0.92, 1.0)
		"volcanic":
			tname = "volcanic"
			atmo = 0.55
			acol = Color(1.0, 0.4, 0.15)
			col = Color(1.0, 0.45, 0.15)
			mat.set_shader_parameter("emit", 1.3)
		"earth":
			tname = "earth"
			atmo = 1.0
			acol = Color(0.35, 0.6, 1.0)
			col = Color(0.2, 0.5, 0.9)
			mat.set_shader_parameter("has_clouds", 1.0)
			mat.set_shader_parameter("clouds", tex["clouds"])
	mat.set_shader_parameter("albedo", tex[tname])
	mat.set_shader_parameter("atmo_col", acol)
	mat.set_shader_parameter("atmo_str", atmo if quality > 0 else atmo * 0.5)
	mat.set_shader_parameter("light", light)
	mat.set_shader_parameter("quad", float(p["quad"]))
	mat.set_shader_parameter("fade", 0.0)
	p["col"] = col
	p["mat"] = mat
	var sp := Sprite2D.new()
	sp.texture = white
	sp.material = mat
	sp.visible = false
	planet_layer.add_child(sp)
	p["node"] = sp


func _free_planet(p: Dictionary) -> void:
	var n: Sprite2D = p["node"]
	n.queue_free()
	planets.erase(p)


func _update_planets(dt: float) -> void:
	var v := travel * 260.0
	var max_n: int = [4, 6, 8][quality]
	spawn_t -= dt
	var parents := 0
	for p in planets:
		if not p["moon"]:
			parents += 1
	if spawn_t <= 0.0 and parents < max_n:
		_spawn_planet()
		spawn_t = randf_range(1.6, 4.6) / maxf(0.5, travel)
	var dead: Array = []
	for p in planets:
		p["age"] = float(p["age"]) + dt
		p["rot"] = float(p["rot"]) + float(p["rs"]) * dt
		p["crot"] = float(p["crot"]) + 0.012 * dt
		if p["moon"]:
			var par: Dictionary = p["parent"]
			if not planets.has(par):
				dead.append(p)
				continue
			p["oa"] = float(p["oa"]) + float(p["os"]) * dt
			var oa: float = p["oa"]
			var orb: float = p["orb"]
			p["x"] = float(par["x"]) + cos(oa) * orb
			p["y"] = float(par["y"]) + sin(oa) * orb * 0.22
			p["z"] = float(par["z"]) + sin(oa) * orb * 0.95
		else:
			p["z"] = float(p["z"]) - v * float(p["spd"]) * dt
			p["x"] = float(p["x"]) + float(p["vx"]) * dt
			p["y"] = float(p["y"]) + float(p["vy"]) * dt
		var z: float = p["z"]
		if z < Z_KILL and not p["moon"]:
			dead.append(p)
			continue
		var sc := FOC * K / maxf(z, 1.0)
		var r := float(p["R"]) * sc
		var c := S * 0.5 + (Vector2(p["x"], p["y"]) - cam * 0.3) * sc
		var q: float = p["quad"]
		var node: Sprite2D = p["node"]
		var off := (c.x + r * q < -60.0 or c.x - r * q > S.x + 60.0 or c.y + r * q < -60.0 or c.y - r * q > S.y + 60.0)
		if off and z < 1200.0 and not p["moon"]:
			dead.append(p)
			continue
		node.visible = (z > 8.0 and r > 0.7 and not off)
		node.position = c
		node.scale = Vector2.ONE * (r * q)
		var mat: ShaderMaterial = p["mat"]
		mat.set_shader_parameter("rot", p["rot"])
		mat.set_shader_parameter("cloud_rot", p["crot"])
		mat.set_shader_parameter("fade", clampf(float(p["age"]) * 0.9, 0.0, 1.0))
	for d in dead:
		if planets.has(d):
			_free_planet(d)
	# ordem de desenho: mais distante primeiro
	var sorted := planets.duplicate()
	sorted.sort_custom(func(a, b): return a["z"] > b["z"])
	for i in sorted.size():
		var nd: Sprite2D = sorted[i]["node"]
		planet_layer.move_child(nd, i)


# ---------------------------------------------------------------
# ROCHAS DECORATIVAS E COMETA
# ---------------------------------------------------------------
func _update_rocks(dt: float) -> void:
	if quality == 0:
		return
	if rocks.size() < [0, 8, 14][quality] and randf() < dt * 0.9:
		var shape: Array = []
		for i in 9:
			shape.append(randf_range(0.7, 1.15))
		var ang := randf() * TAU
		var dist := randf_range(260.0, 900.0)
		rocks.append({"x": cos(ang) * dist, "y": sin(ang) * dist * 0.6, "z": 2000.0, "s": randf_range(7.0, 20.0),
			"rot": randf() * TAU, "spin": randf_range(-1.2, 1.2), "shape": shape, "v": randf_range(0.8, 1.3)})
	var v := travel * 300.0
	for r in rocks:
		r["z"] = float(r["z"]) - v * float(r["v"]) * dt
		r["rot"] = float(r["rot"]) + float(r["spin"]) * dt
	rocks = rocks.filter(func(r): return r["z"] > 30.0)


func _update_comet(dt: float) -> void:
	if quality == 0:
		return
	if comet.is_empty():
		comet_t -= dt
		if comet_t <= 0.0:
			var from_left := randf() < 0.5
			var y0 := randf_range(0.08, 0.4) * S.y
			comet = {"p": Vector2(-60.0 if from_left else S.x + 60.0, y0),
				"v": Vector2((1.0 if from_left else -1.0) * randf_range(420.0, 620.0), randf_range(60.0, 160.0)) * K, "life": 0.0}
			comet_t = randf_range(18.0, 40.0)
	else:
		comet["p"] = comet["p"] + comet["v"] * dt
		comet["life"] = float(comet["life"]) + dt
		var cp: Vector2 = comet["p"]
		if cp.x < -300.0 or cp.x > S.x + 300.0 or cp.y > S.y + 100.0:
			comet = {}


func update(dt: float) -> void:
	t += dt
	_update_stars(dt)
	if step >= STEPS:
		_update_planets(dt)
		_update_rocks(dt)
		_update_comet(dt)
	queue_redraw()
	add_a.queue_redraw()
	rock_layer.queue_redraw()
	add_b.queue_redraw()


# ---------------------------------------------------------------
# DESENHO
# ---------------------------------------------------------------
func sun_pos() -> Vector2:
	return Vector2(S.x * 0.14, S.y * 0.17) - cam * 0.02 * K


func _draw() -> void:
	var c1 := Color(0.005, 0.01, 0.05)
	var c2 := Color(0.055, 0.025, 0.12)
	draw_polygon(
		PackedVector2Array([Vector2(-80, -80), Vector2(S.x + 80, -80), Vector2(S.x + 80, S.y + 80), Vector2(-80, S.y + 80)]),
		PackedColorArray([c1, c1, c2, c2]))


func _draw_add_a() -> void:
	if step < STEPS:
		return
	# nebulosas panorâmicas (maiores que o ecrã, com paralaxe)
	var pars := [0.02, 0.045, 0.08]
	for i in [1, 2, 3][quality]:
		var tx: ImageTexture = tex["neb%d" % i]
		var sz := S * (1.7 + 0.25 * float(i))
		var c := S * 0.5 - cam * float(pars[i]) * K + Vector2(sin(t * 0.03 + float(i)) * 25.0, cos(t * 0.025 + float(i)) * 14.0) * K
		var rot := t * 0.004 * (1.0 if i % 2 == 0 else -1.0)
		add_a.draw_set_transform(c, rot, Vector2.ONE * (1.0 + 0.02 * sin(t * 0.1 + float(i))))
		add_a.draw_texture_rect(tx, Rect2(-sz * 0.5, sz), false, Color(1, 1, 1, 0.9 if i == 0 else 0.75))
	# galáxias distantes
	if quality > 0:
		for g in galaxies:
			var gp: Vector2 = g["p"]
			var gc := Vector2(S.x * gp.x, S.y * gp.y) - cam * float(g["par"]) * K
			var rr: float = float(g["r"]) * K
			add_a.draw_set_transform(gc, float(g["rot"]) + t * 0.01, Vector2(1.0, float(g["tilt"])))
			add_a.draw_texture_rect(tex[g["tex"]], Rect2(Vector2(-rr, -rr), Vector2(rr, rr) * 2.0), false, Color(1, 1, 1, 0.7))
	add_a.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# sol distante + reflexos de lente
	var sp := sun_pos()
	add_a.draw_texture_rect(glow, Rect2(sp - Vector2(380, 380) * K, Vector2(760, 760) * K), false, Color(1.0, 0.85, 0.6, 0.35))
	add_a.draw_texture_rect(glow, Rect2(sp - Vector2(150, 150) * K, Vector2(300, 300) * K), false, Color(1.0, 0.95, 0.85, 0.75))
	add_a.draw_circle(sp, 7.0 * K, Color(1, 1, 1, 0.95))
	if quality > 1:
		var ctr := S * 0.5
		var ghosts := [[0.35, 60.0, Color(0.5, 0.8, 1.0, 0.10)], [0.6, 36.0, Color(1.0, 0.7, 0.4, 0.09)], [0.85, 90.0, Color(0.6, 1.0, 0.8, 0.06)]]
		for gh in ghosts:
			var gp2 := sp.lerp(ctr, float(gh[0]))
			var gr: float = float(gh[1]) * K
			add_a.draw_texture_rect(glow, Rect2(gp2 - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, gh[2])
	# estrelas distantes (várias camadas, cores e brilhos)
	var m := 40.0
	var w2 := S.x + 2.0 * m
	var h2 := S.y + 2.0 * m
	for i in far_stars.size():
		var s: Vector4 = far_stars[i]
		var par := 0.01 + s.z * 0.02
		var px := fposmod(s.x * w2 - cam.x * par * K, w2) - m
		var py := fposmod(s.y * h2 - cam.y * par * K, h2) - m
		var tw := 0.72 + 0.28 * sin(t * (1.2 + s.w * 0.25) + s.w * 9.0)
		var col := far_cols[i]
		col.a = tw
		if s.z > 1.7:
			var gs := s.z * 7.0 * K
			add_a.draw_texture_rect(glow, Rect2(Vector2(px - gs, py - gs), Vector2(gs, gs) * 2.0), false, Color(col, 0.35 * tw))
			if s.z > 2.4 and quality > 0:
				var ln := s.z * 5.0 * K
				add_a.draw_line(Vector2(px - ln, py), Vector2(px + ln, py), Color(col, 0.35), 1.0)
				add_a.draw_line(Vector2(px, py - ln), Vector2(px, py + ln), Color(col, 0.35), 1.0)
			add_a.draw_circle(Vector2(px, py), s.z * 0.55 * K, col)
		else:
			var sz := maxf(1.0, s.z * K)
			add_a.draw_rect(Rect2(px, py, sz, sz), col)


func _draw_rocks() -> void:
	for r in rocks:
		var z: float = r["z"]
		var sc := FOC * K / maxf(z, 1.0)
		var rad := float(r["s"]) * sc
		if rad < 1.2:
			continue
		var c := S * 0.5 + (Vector2(r["x"], r["y"]) - cam * 0.3) * sc
		if c.x < -rad * 2.0 or c.x > S.x + rad * 2.0 or c.y < -rad * 2.0 or c.y > S.y + rad * 2.0:
			continue
		var shape: Array = r["shape"]
		var pts := PackedVector2Array()
		var pts2 := PackedVector2Array()
		var rot: float = r["rot"]
		for i in shape.size():
			var a := rot + TAU * float(i) / float(shape.size())
			var pt := c + Vector2(cos(a), sin(a)) * rad * float(shape[i])
			pts.append(pt)
			pts2.append(c + (pt - c) * 0.78 + Vector2(-0.18, -0.18) * rad)
		var fade := clampf((2000.0 - z) / 300.0, 0.0, 1.0)
		rock_layer.draw_colored_polygon(pts, Color(0.16, 0.15, 0.18, fade))
		rock_layer.draw_colored_polygon(pts2, Color(0.42, 0.40, 0.44, fade))


func _draw_add_b() -> void:
	if step < STEPS:
		return
	# estrelas rápidas (sensação de velocidade)
	var sp := 0.12 + 0.7 * travel
	for sv in near_stars:
		var s: Vector3 = sv
		var base := Vector2(s.x, s.y) - cam * 0.6
		var c := S * 0.5 + base * K / s.z
		if c.x < -50.0 or c.x > S.x + 50.0 or c.y < -50.0 or c.y > S.y + 50.0:
			continue
		var tail := S * 0.5 + base * K / (s.z + sp * 0.1 + 0.01)
		var b := clampf(1.25 - s.z * 0.2, 0.12, 1.0)
		add_b.draw_line(tail, c, Color(0.75, 0.88, 1.0, b * 0.85), maxf(1.0, 1.6 * K / s.z), true)
	# poeira cósmica
	for dv in dust:
		var d: Vector3 = dv
		var c2 := S * 0.5 + (Vector2(d.x, d.y) - cam * 0.5) * K / d.z
		var rad := 26.0 * K / d.z
		var a := clampf(1.2 - d.z * 0.25, 0.0, 1.0) * 0.12
		add_b.draw_texture_rect(glow, Rect2(c2 - Vector2(rad, rad), Vector2(rad, rad) * 2.0), false, Color(0.6, 0.7, 1.0, a))
	# cometa
	if not comet.is_empty():
		var cp: Vector2 = comet["p"]
		var cv: Vector2 = comet["v"]
		var dir := cv.normalized()
		for i in 16:
			var f := float(i) / 16.0
			add_b.draw_circle(cp - dir * f * 220.0 * K, (5.0 - 4.0 * f) * K, Color(0.6, 0.85, 1.0, (1.0 - f) * 0.5))
		add_b.draw_texture_rect(glow, Rect2(cp - Vector2(30, 30) * K, Vector2(60, 60) * K), false, Color(0.8, 0.95, 1.0, 0.8))
		add_b.draw_circle(cp, 3.5 * K, Color(1, 1, 1, 1))
