extends Node2D
## AMBIENTE ESPACIAL — fundo panorâmico, estrelas em movimento, poeira cósmica,
## planetas, luas, asteroides distantes e cometas vindo em direção à nave.
##
## Tudo usa a mesma projeção em perspectiva do jogo:
##   tela = centro + (mundo - câmera) * K / profundidade
## Objetos nascem longe (profundidade alta, minúsculos) e a profundidade diminui
## com a velocidade da nave, então crescem e passam ao lado da cabine.

enum PType { ROCKY, GAS, ICE, VOLCANIC, EARTH, MOON }

const PLANET_SHADER := preload("res://shaders/planet.gdshader")
const BG_SHADER := preload("res://shaders/space_background.gdshader")
const PANORAMAS := [
	"res://SpacePanoramas/SpacePanoramas/panorama1.jpg",
	"res://SpacePanoramas/SpacePanoramas/panorama2.jpg",
	"res://SpacePanoramas/SpacePanoramas/panorama3.jpg",
	"res://SpacePanoramas/SpacePanoramas/panorama4.jpg",
	"res://SpacePanoramas/SpacePanoramas/panorama5.jpg",
	"res://SpacePanoramas/SpacePanoramas/panorama6.jpg",
]

const MAX_PLANETS := 9
const MIN_PLANETS := 4
const FOCAL := 1000.0          # unidades de mundo por unidade de profundidade
const TRAVEL_SCALE := 10.0     # velocidade da nave -> profundidade por segundo
const Z_MIN := 0.22
const FADE_DEPTH := 12.0
const STAR_COUNT := 260
const DUST_COUNT := 70

var S := Vector2(1280, 720)
var K := 1.0
var cam := Vector2.ZERO
var speed := 0.2
var t := 0.0
var travel := 0.0

var star_pos := PackedVector3Array()
var star_col := PackedColorArray()
var star_w := PackedFloat32Array()
var dust := PackedVector3Array()

## Planetas e luas. Cada um é um Dictionary com o nó ColorRect + ShaderMaterial.
var bodies: Array = []
var debris: Array = []
var comets: Array = []
var spawn_cd := 0.0
var debris_cd := 5.0
var comet_cd := 8.0

var planet_layer: Node2D
var near_layer: Node2D
var bg_mat: ShaderMaterial

var pano_idx := -1
var pano_loading := ""
var pano_loaded := 0
var pano_mix := 0.0
var pano_target := 0.0
var pano_strength := 0.0

var star_palette := [
	Color(1.0, 0.70, 0.55), Color(1.0, 0.92, 0.78), Color(0.92, 0.96, 1.0),
	Color(0.92, 0.96, 1.0), Color(0.72, 0.84, 1.0), Color(0.62, 0.78, 1.0),
]
var rock_colors := [
	Color(0.36, 0.31, 0.30), Color(0.30, 0.31, 0.36), Color(0.42, 0.35, 0.28), Color(0.28, 0.30, 0.30),
]


func _ready() -> void:
	show_behind_parent = true
	S = get_viewport_rect().size
	K = minf(S.x / 1280.0, S.y / 720.0)

	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = BG_SHADER
	bg.material = bg_mat
	layer.add_child(bg)

	planet_layer = Node2D.new()
	add_child(planet_layer)
	near_layer = Node2D.new()
	add_child(near_layer)
	near_layer.draw.connect(_draw_near)

	_init_stars()
	_init_dust()
	for i in 6:
		_spawn_planet(randf_range(14.0, 100.0))
	next_panorama(true)


# ---------------------------------------------------------------
# API usada pelo main.gd
# ---------------------------------------------------------------
func step(dt: float, p_cam: Vector2, p_speed: float, p_k: float, p_s: Vector2) -> void:
	cam = p_cam
	speed = p_speed
	K = p_k
	S = p_s
	t += dt
	var dz := speed * TRAVEL_SCALE * dt
	travel += dz
	_update_stars(dt)
	_update_dust(dt)
	_update_bodies(dt, dz)
	_update_debris(dt, dz)
	_update_comets(dt, dz)
	_spawn(dt)
	_update_background(dt)
	queue_redraw()
	near_layer.queue_redraw()


## Troca a panorâmica de fundo (carregada em segundo plano, com transição suave).
func next_panorama(random_pick: bool = false) -> void:
	if pano_loading != "":
		return
	var idx := (pano_idx + 1) % PANORAMAS.size()
	if random_pick or pano_idx < 0:
		idx = randi() % PANORAMAS.size()
	var path: String = PANORAMAS[idx]
	if not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		pano_idx = idx
		pano_loading = path


func proj(w: Vector2, z: float) -> Vector2:
	return S * 0.5 + (w - cam) * K / z


# ---------------------------------------------------------------
# FUNDO PANORÂMICO
# ---------------------------------------------------------------
func _update_background(dt: float) -> void:
	if pano_loading != "":
		var st := ResourceLoader.load_threaded_get_status(pano_loading)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var tex := ResourceLoader.load_threaded_get(pano_loading) as Texture2D
			pano_loading = ""
			if tex:
				if pano_loaded == 0:
					bg_mat.set_shader_parameter("pano_a", tex)
					pano_mix = 0.0
					pano_target = 0.0
				else:
					var slot := 1.0 - pano_target
					bg_mat.set_shader_parameter("pano_b" if slot > 0.5 else "pano_a", tex)
					pano_target = slot
				pano_loaded += 1
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pano_loading = ""

	pano_mix = move_toward(pano_mix, pano_target, dt * 0.45)
	pano_strength = move_toward(pano_strength, 1.0 if pano_loaded > 0 else 0.0, dt * 0.6)
	var drift := Vector2(sin(t * 0.013) * 0.035, cos(t * 0.009) * 0.02)
	var shift := (drift + cam * 0.00005).clamp(Vector2(-0.075, -0.075), Vector2(0.075, 0.075))
	bg_mat.set_shader_parameter("pano_mix", pano_mix)
	bg_mat.set_shader_parameter("pano_strength", pano_strength)
	bg_mat.set_shader_parameter("pano_shift", shift)
	bg_mat.set_shader_parameter("screen_px", S)
	bg_mat.set_shader_parameter("view_offset", cam * K * 0.06)
	bg_mat.set_shader_parameter("time_s", t)


# ---------------------------------------------------------------
# ESTRELAS EM MOVIMENTO E POEIRA
# ---------------------------------------------------------------
func _init_stars() -> void:
	for i in STAR_COUNT:
		star_pos.append(Vector3(randf_range(-1000, 1000), randf_range(-700, 700), randf_range(0.2, 6.0)))
		star_col.append(star_palette[randi() % star_palette.size()])
		star_w.append(randf_range(0.7, 1.9) if randf() < 0.85 else randf_range(2.0, 3.0))


func _init_dust() -> void:
	for i in DUST_COUNT:
		dust.append(Vector3(randf_range(-900, 900), randf_range(-600, 600), randf_range(0.1, 1.6)))


func _update_stars(dt: float) -> void:
	for i in star_pos.size():
		var s := star_pos[i]
		s.z -= speed * dt
		if s.z < 0.2:
			s = Vector3(randf_range(-1000, 1000), randf_range(-700, 700), 6.0)
		star_pos[i] = s


func _update_dust(dt: float) -> void:
	for i in dust.size():
		var p := dust[i]
		p.z -= speed * 1.4 * dt
		if p.z < 0.08:
			p = Vector3(randf_range(-900, 900), randf_range(-600, 600), 1.6)
		dust[i] = p


func _draw() -> void:
	for i in star_pos.size():
		var s := star_pos[i]
		var base := Vector2(s.x, s.y) - cam * 0.6
		var c := S * 0.5 + base * K / s.z
		if c.x < -50.0 or c.x > S.x + 50.0 or c.y < -50.0 or c.y > S.y + 50.0:
			continue
		var tail := S * 0.5 + base * K / (s.z + speed * 0.09 + 0.01)
		var b := clampf(1.25 - s.z * 0.2, 0.08, 1.0) * clampf((6.0 - s.z) * 2.0, 0.0, 1.0)
		var col := star_col[i]
		var w := maxf(1.0, star_w[i] * K / s.z)
		if w > 2.0:
			draw_line(tail, c, Color(col, b * 0.18), w * 2.6, true)
		draw_line(tail, c, Color(col, b), w, true)


# ---------------------------------------------------------------
# PLANETAS E LUAS
# ---------------------------------------------------------------
func _pick_type() -> int:
	var r := randf() * 100.0
	if r < 22.0:
		return PType.ROCKY
	if r < 46.0:
		return PType.GAS
	if r < 62.0:
		return PType.ICE
	if r < 77.0:
		return PType.VOLCANIC
	return PType.EARTH


func _spawn(dt: float) -> void:
	var alive := 0
	for b in bodies:
		if not b.has("host"):
			alive += 1
	spawn_cd -= dt * clampf(speed / 0.6, 0.35, 2.0)
	if alive < MIN_PLANETS or (spawn_cd <= 0.0 and alive < MAX_PLANETS):
		_spawn_planet(randf_range(72.0, 100.0))
		spawn_cd = randf_range(1.6, 4.4)

	debris_cd -= dt * clampf(speed / 0.6, 0.35, 2.0)
	if debris_cd <= 0.0:
		_spawn_debris_cluster()
		debris_cd = randf_range(6.0, 13.0)

	comet_cd -= dt * clampf(speed / 0.6, 0.35, 2.0)
	if comet_cd <= 0.0:
		_spawn_comet()
		comet_cd = randf_range(12.0, 24.0)


func _spawn_planet(z: float) -> void:
	var roll := randf()
	var radius: float
	var lateral: float
	if roll < 0.18:
		radius = randf_range(1600.0, 3200.0)
		lateral = randf_range(5200.0, 10000.0)
		z += randf_range(20.0, 45.0)
	elif roll < 0.70:
		radius = randf_range(300.0, 900.0)
		lateral = radius * 1.4 + randf_range(900.0, 3400.0)
	else:
		radius = randf_range(120.0, 380.0)
		lateral = radius * 1.3 + randf_range(780.0, 1400.0)
	var ang := randf() * TAU
	var pos := Vector2(cos(ang), sin(ang) * 0.8) * lateral
	var b := _make_body(_pick_type(), radius, pos, z)
	bodies.append(b)
	if randf() < 0.4 and radius < 2000.0:
		for i in randi_range(1, 2):
			_spawn_moon(b)


func _spawn_moon(host: Dictionary) -> void:
	var hr: float = host["R"]
	var m := _make_body(PType.MOON, hr * randf_range(0.12, 0.26), host["pos"], host["z"])
	m["host"] = host
	m["orb_r"] = hr * randf_range(1.9, 3.2)
	m["orb"] = randf() * TAU
	m["orb_v"] = randf_range(0.12, 0.35) * (1.0 if randf() < 0.5 else -1.0)
	m["orb_tilt"] = randf_range(0.15, 0.4)
	m["orb_plane"] = randf_range(-0.5, 0.5)
	m["z0"] = float(host["z0"]) + float(m["orb_r"]) / FOCAL + 1.0
	bodies.append(m)


func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _jitter(c: Color) -> Color:
	return Color(c.r * randf_range(0.88, 1.12), c.g * randf_range(0.88, 1.12), c.b * randf_range(0.88, 1.12))


func _make_body(type: int, radius: float, pos: Vector2, z: float) -> Dictionary:
	var a: Color
	var b: Color
	var c: Color
	var atmo_c := Color(0.5, 0.7, 1.0)
	var atmo := 0.3
	var ring_chance := 0.0
	match type:
		PType.ROCKY:
			var pals := [
				[Color(0.62, 0.50, 0.40), Color(0.30, 0.24, 0.20), Color(0.80, 0.70, 0.58)],
				[Color(0.72, 0.40, 0.25), Color(0.36, 0.18, 0.12), Color(0.92, 0.64, 0.44)],
				[Color(0.56, 0.55, 0.52), Color(0.25, 0.25, 0.26), Color(0.76, 0.74, 0.70)],
			]
			var p: Array = pals[randi() % pals.size()]
			a = p[0]; b = p[1]; c = p[2]
			atmo_c = Color(0.95, 0.65, 0.45)
			atmo = randf_range(0.1, 0.28)
			ring_chance = 0.1
		PType.GAS:
			var pals := [
				[Color(0.85, 0.72, 0.55), Color(0.55, 0.36, 0.22), Color(0.96, 0.90, 0.80)],
				[Color(0.92, 0.80, 0.52), Color(0.70, 0.55, 0.30), Color(0.98, 0.92, 0.72)],
				[Color(0.30, 0.50, 0.85), Color(0.16, 0.28, 0.62), Color(0.70, 0.85, 1.00)],
				[Color(0.45, 0.78, 0.76), Color(0.22, 0.50, 0.52), Color(0.82, 0.96, 0.94)],
				[Color(0.82, 0.48, 0.38), Color(0.52, 0.22, 0.20), Color(0.98, 0.80, 0.62)],
			]
			var p: Array = pals[randi() % pals.size()]
			a = p[0]; b = p[1]; c = p[2]
			atmo_c = a.lightened(0.35)
			atmo = randf_range(0.35, 0.6)
			ring_chance = 0.55
		PType.ICE:
			a = Color(0.82, 0.92, 0.98)
			b = Color(0.55, 0.72, 0.86)
			c = Color(0.18, 0.40, 0.66)
			atmo_c = Color(0.55, 0.85, 1.0)
			atmo = randf_range(0.3, 0.5)
			ring_chance = 0.25
		PType.VOLCANIC:
			a = Color(0.24, 0.17, 0.15)
			b = Color(0.08, 0.06, 0.06)
			c = Color(1.0, 0.42, 0.08) if randf() < 0.7 else Color(1.0, 0.25, 0.12)
			atmo_c = Color(1.0, 0.45, 0.2)
			atmo = randf_range(0.3, 0.5)
			ring_chance = 0.05
		PType.EARTH:
			if randf() < 0.65:
				a = Color(0.08, 0.28, 0.62); b = Color(0.20, 0.42, 0.18); c = Color(0.55, 0.46, 0.30)
				atmo_c = Color(0.45, 0.70, 1.0)
			else:
				a = Color(0.06, 0.40, 0.45); b = Color(0.45, 0.38, 0.22); c = Color(0.70, 0.58, 0.42)
				atmo_c = Color(0.5, 0.95, 0.85)
			atmo = randf_range(0.55, 0.8)
			ring_chance = 0.06
		_:
			a = Color(0.62, 0.62, 0.60); b = Color(0.30, 0.30, 0.31); c = Color(0.82, 0.82, 0.80)
			atmo = 0.0

	var has_ring := randf() < ring_chance
	var ring_out := randf_range(1.9, 2.5)
	var extent := ring_out + 0.1 if has_ring else 1.0 + 0.05 + 0.16 * atmo + 0.04

	var mat := ShaderMaterial.new()
	mat.shader = PLANET_SHADER
	mat.set_shader_parameter("ptype", type)
	mat.set_shader_parameter("col_a", _v3(_jitter(a)))
	mat.set_shader_parameter("col_b", _v3(_jitter(b)))
	mat.set_shader_parameter("col_c", _v3(c))
	mat.set_shader_parameter("atmo_col", _v3(atmo_c))
	mat.set_shader_parameter("atmo", atmo)
	mat.set_shader_parameter("seed", randf_range(0.0, 60.0))
	mat.set_shader_parameter("tilt", randf_range(-0.45, 0.45))
	mat.set_shader_parameter("extent", extent)
	mat.set_shader_parameter("has_ring", has_ring)
	if has_ring:
		var ring_cols := [Color(0.86, 0.76, 0.60), Color(0.70, 0.72, 0.76), Color(0.80, 0.62, 0.46), Color(0.62, 0.78, 0.86)]
		mat.set_shader_parameter("ring_col", _v3(ring_cols[randi() % ring_cols.size()]))
		mat.set_shader_parameter("ring_angle", randf_range(-0.6, 0.6))
		mat.set_shader_parameter("ring_flat", randf_range(0.18, 0.4))
		mat.set_shader_parameter("ring_in", randf_range(1.25, 1.5))
		mat.set_shader_parameter("ring_out", ring_out)

	var node := ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.material = mat
	node.visible = false
	planet_layer.add_child(node)

	var spin_v := randf_range(0.05, 0.22) * (2.0 if type == PType.GAS else 1.0)
	if randf() < 0.3:
		spin_v = -spin_v
	return {
		"node": node, "mat": mat, "type": type, "R": radius, "pos": pos, "z": z, "z0": z,
		"extent": extent, "spin": randf() * TAU, "spin_v": spin_v,
		"cloud": randf() * TAU, "cloud_v": spin_v * 1.25 + 0.02, "oct": -1, "dead": false,
	}


func _update_bodies(dt: float, dz: float) -> void:
	for b in bodies:
		if b.has("host"):
			var h: Dictionary = b["host"]
			if h["dead"]:
				b["dead"] = true
				continue
			b["orb"] = float(b["orb"]) + float(b["orb_v"]) * dt
			var o: float = b["orb"]
			var orb_r: float = b["orb_r"]
			var local := Vector2(cos(o) * orb_r, sin(o) * orb_r * float(b["orb_tilt"])).rotated(float(b["orb_plane"]))
			b["pos"] = Vector2(h["pos"]) + local
			b["z"] = float(h["z"]) + sin(o) * orb_r / FOCAL
		else:
			b["z"] = float(b["z"]) - dz
		b["spin"] = float(b["spin"]) + float(b["spin_v"]) * dt
		b["cloud"] = float(b["cloud"]) + float(b["cloud_v"]) * dt
		_place(b)

	var keep: Array = []
	for b in bodies:
		if b["dead"]:
			(b["node"] as Node).queue_free()
		else:
			keep.append(b)
	bodies = keep

	var order := bodies.duplicate()
	order.sort_custom(func(p, q): return float(p["z"]) > float(q["z"]))
	for i in order.size():
		var node: Node = order[i]["node"]
		if node.get_index() != i:
			planet_layer.move_child(node, i)


func _place(b: Dictionary) -> void:
	var z: float = b["z"]
	var node: ColorRect = b["node"]
	if z <= Z_MIN:
		b["dead"] = true
		return
	var r_px: float = float(b["R"]) * K / z
	var half: float = r_px * float(b["extent"])
	var c := proj(b["pos"], z)
	b["screen"] = c
	b["r_px"] = r_px
	var on_screen := c.x + half > 0.0 and c.x - half < S.x and c.y + half > 0.0 and c.y - half < S.y
	if not b.has("host") and ((not on_screen and z < float(b["z0"]) * 0.6) or half > 5000.0):
		b["dead"] = true
		return
	var alpha := clampf((float(b["z0"]) - z) / FADE_DEPTH, 0.0, 1.0)
	node.visible = on_screen and r_px >= 0.7 and alpha > 0.01
	if not node.visible:
		return
	node.position = c - Vector2(half, half)
	node.size = Vector2(half, half) * 2.0
	var mat: ShaderMaterial = b["mat"]
	mat.set_shader_parameter("spin", b["spin"])
	mat.set_shader_parameter("cloud_spin", b["cloud"])
	mat.set_shader_parameter("fade", alpha)
	var oct := 3 if r_px < 24.0 else (4 if r_px < 90.0 else 5)
	if oct != int(b["oct"]):
		b["oct"] = oct
		mat.set_shader_parameter("octaves", oct)


# ---------------------------------------------------------------
# ASTEROIDES DISTANTES E COMETAS (camada próxima, sobre os planetas)
# ---------------------------------------------------------------
func _spawn_debris_cluster() -> void:
	var ang := randf() * TAU
	var center := Vector2(cos(ang), sin(ang) * 0.75) * randf_range(950.0, 2600.0)
	var cz := randf_range(32.0, 48.0)
	for i in randi_range(6, 14):
		var shape: Array = []
		for k in 9:
			shape.append(randf_range(0.7, 1.1))
		debris.append({
			"pos": center + Vector2(randf_range(-520, 520), randf_range(-320, 320)),
			"z": cz + randf_range(-4.0, 4.0), "z0": cz + 4.0, "r": randf_range(14.0, 48.0),
			"rot": randf() * TAU, "spin": randf_range(-1.2, 1.2), "shape": shape,
			"col": rock_colors[randi() % rock_colors.size()],
		})


func _update_debris(dt: float, dz: float) -> void:
	for d in debris:
		d["z"] = float(d["z"]) - dz
		d["rot"] = float(d["rot"]) + float(d["spin"]) * dt
	debris = debris.filter(func(d): return float(d["z"]) > 0.3)
	debris.sort_custom(func(p, q): return float(p["z"]) > float(q["z"]))


func _spawn_comet() -> void:
	var ang := randf() * TAU
	var pos := Vector2(cos(ang), sin(ang) * 0.6) * randf_range(1800.0, 4200.0)
	var dir := (-pos.normalized()).rotated(randf_range(-0.9, 0.9))
	comets.append({
		"pos": pos, "z": randf_range(26.0, 42.0), "vel": dir * randf_range(320.0, 720.0),
		"col": Color(0.65, 0.92, 1.0) if randf() < 0.6 else Color(0.85, 1.0, 0.8),
	})


func _update_comets(dt: float, dz: float) -> void:
	for c in comets:
		c["z"] = float(c["z"]) - dz * 0.8
		c["pos"] = Vector2(c["pos"]) + Vector2(c["vel"]) * dt
	comets = comets.filter(func(c): return float(c["z"]) > 0.6)


func _draw_near() -> void:
	var light := Vector2(-0.6, -0.45).normalized()
	for d in debris:
		var z: float = d["z"]
		var r: float = float(d["r"]) * K / z
		if r < 0.6:
			continue
		var c := proj(d["pos"], z)
		if c.x < -r or c.x > S.x + r or c.y < -r or c.y > S.y + r:
			continue
		var al := clampf((float(d["z0"]) - z) / 8.0, 0.0, 1.0)
		var base: Color = d["col"]
		var shape: Array = d["shape"]
		var rot: float = d["rot"]
		var pts := PackedVector2Array()
		for i in shape.size():
			var a := rot + TAU * float(i) / float(shape.size())
			pts.append(c + Vector2(cos(a), sin(a)) * r * float(shape[i]))
		near_layer.draw_colored_polygon(pts, Color(base.darkened(0.45), al))
		var hi := PackedVector2Array()
		for p in pts:
			hi.append(c + (p - c) * 0.72 + light * r * 0.2)
		near_layer.draw_colored_polygon(hi, Color(base.lightened(0.15), al))

	for cm in comets:
		var z: float = cm["z"]
		var c := proj(cm["pos"], z)
		var col: Color = cm["col"]
		var al := clampf((42.0 - z) / 6.0, 0.0, 1.0)
		var tail_dir := (-light + Vector2(cm["vel"]).normalized() * -0.6).normalized()
		var tl := 900.0 * K / z
		for k in 5:
			var f := float(k) / 4.0
			near_layer.draw_line(c, c + tail_dir.rotated((f - 0.5) * 0.12) * tl * (1.0 - f * 0.35),
				Color(col, al * (0.22 - f * 0.035)), maxf(1.0, (16.0 - f * 10.0) * K / sqrt(z)), true)
		var hr := maxf(1.2, 40.0 * K / z)
		near_layer.draw_circle(c, hr * 3.0, Color(col, al * 0.12))
		near_layer.draw_circle(c, hr, Color(1, 1, 1, al))

	for i in dust.size():
		var p := dust[i]
		var base := Vector2(p.x, p.y) - cam
		var c := S * 0.5 + base * K / p.z
		if c.x < -20.0 or c.x > S.x + 20.0 or c.y < -20.0 or c.y > S.y + 20.0:
			continue
		var tail := S * 0.5 + base * K / (p.z + speed * 0.05 + 0.004)
		var b := clampf((1.6 - p.z) * 1.2, 0.0, 1.0) * 0.22
		near_layer.draw_line(tail, c, Color(0.85, 0.80, 0.70, b), maxf(1.0, 1.4 * K / p.z * 0.25), true)
