extends Node2D
## MISSÃO TABUADA ESPACIAL — jogo educativo (Godot 4)
## Tudo é desenhado por código: não precisa de imagens nem de áudio externos.
## Cena: um único Node2D (main.tscn) com este script.

enum State { MENU, HOWTO, PLAYING, GAMEOVER, WIN }
enum Phase { ACTIVE, FEEDBACK }

# ---------------------------------------------------------------
# CONFIGURAÇÃO (ajuste aqui para adaptar ao seu público)
# ---------------------------------------------------------------
const START_LIVES := 3
const POINTS_PER_HIT := 100
const QUESTIONS_PER_LEVEL := 5          # perguntas por nível
const LEVELS_IN_MISSION := 5            # missão = 5 x 5 = 25 perguntas
const MAX_FACTOR := [5, 7, 9, 11, 12]   # maior fator da tabuada em cada nível
const MIN_FACTOR := 2
const SPEED_BASE := 0.11                # velocidade inicial dos asteroides
const SPEED_PER_QUESTION := 0.008       # aumento a cada pergunta respondida
const SPEED_MAX := 0.34
const D_FAR := 2.4                      # profundidade inicial dos asteroides
const D_NEAR := 0.9                     # profundidade do impacto
const AST_RADIUS := 86.0                # raio (mundo) do asteroide
const WORLD_X := 480.0
const WORLD_Y := 190.0
const CAM_X := 500.0
const CAM_Y := 220.0
const SAVE_PATH := "user://tabuada_save.cfg"

# ---------------------------------------------------------------
# ESTADO
# ---------------------------------------------------------------
var state: int = State.MENU
var phase: int = Phase.ACTIVE
var state_time := 0.0
var S := Vector2(1280, 720)
var K := 1.0
var t := 0.0
var font: Font = ThemeDB.fallback_font

var score := 0
var lives := START_LIVES
var answered := 0
var correct_count := 0
var streak := 0
var best_score := 0
var new_record := false
var endless := false
var is_halted := false

var question_text := ""
var correct_answer := 0
var q_a := 2
var q_b := 2
var recent: Array = []
var asteroids: Array = []
var ast_d := D_FAR
var feedback_text := ""
var feedback_good := false
var feedback_timer := 0.0
var banner_text := ""
var banner_sub := ""
var banner_timer := 0.0
var intro_pending := false

var cam := Vector2.ZERO
var cam_vel := Vector2.ZERO
var fire_cd := 0.0
var muzzle_t := 0.0
var bolts: Array = []
var particles: Array = []
var rings: Array = []
var floaters: Array = []
var stars: Array = []
var star_speed := 0.2
var shake := 0.0
var flash := 0.0
var flash_color := Color.WHITE

var touches := {}
var touch_mode := false
var mouse_pos := Vector2(-1000, -1000)
var buttons: Array = []

var muted := false
var sfx := {}
var players: Array = []
var player_idx := 0

var fx: Node2D
var sb_btn: StyleBoxFlat
var sb_btn_hover: StyleBoxFlat
var sb_primary: StyleBoxFlat
var sb_panel: StyleBoxFlat

var menu_asts: Array = []
var nebulas := [
	{"p": Vector2(0.20, 0.30), "r": 420.0, "col": Color(0.45, 0.20, 0.85)},
	{"p": Vector2(0.80, 0.65), "r": 380.0, "col": Color(0.10, 0.55, 0.80)},
	{"p": Vector2(0.55, 0.10), "r": 300.0, "col": Color(0.85, 0.20, 0.55)},
]
var planets := [
	{"p": Vector2(0.13, 0.30), "r": 74.0, "col": Color(0.25, 0.55, 0.95), "ring": false, "par": 0.05},
	{"p": Vector2(0.87, 0.24), "r": 50.0, "col": Color(0.95, 0.52, 0.30), "ring": true, "par": 0.08},
	{"p": Vector2(0.74, 0.80), "r": 30.0, "col": Color(0.62, 0.42, 0.92), "ring": false, "par": 0.12},
]
var rock_colors := [
	Color(0.38, 0.31, 0.36), Color(0.31, 0.34, 0.44),
	Color(0.42, 0.34, 0.27), Color(0.30, 0.38, 0.36),
]


# ---------------------------------------------------------------
# INICIALIZAÇÃO
# ---------------------------------------------------------------
func _ready() -> void:
	randomize()
	_update_size()
	get_viewport().size_changed.connect(_update_size)
	fx = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = mat
	add_child(fx)
	fx.draw.connect(_draw_fx)
	_make_styles()
	_init_stars()
	_init_menu_asteroids()
	_load_best()
	_init_audio()
	_goto_menu()


func _update_size() -> void:
	S = get_viewport_rect().size
	K = minf(S.x / 1280.0, S.y / 720.0)


func _make_styles() -> void:
	sb_btn = _sb(Color(0.05, 0.16, 0.30, 0.92), Color(0.35, 0.85, 1.0), 3)
	sb_btn_hover = _sb(Color(0.08, 0.30, 0.50, 0.98), Color(0.75, 1.0, 1.0), 4)
	sb_primary = _sb(Color(0.05, 0.30, 0.20, 0.95), Color(0.45, 1.0, 0.65), 3)
	sb_panel = _sb(Color(0.02, 0.05, 0.14, 0.82), Color(0.30, 0.75, 1.0, 0.8), 2)


func _sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(16)
	s.shadow_color = Color(border, 0.35)
	s.shadow_size = 10
	return s


func _init_stars() -> void:
	stars.clear()
	for i in 230:
		stars.append(Vector3(randf_range(-1000, 1000), randf_range(-700, 700), randf_range(0.2, 6.0)))


func _init_menu_asteroids() -> void:
	var vals := [56, 42, 72, 81, 63, 108]
	var pos := [Vector2(0.10, 0.62), Vector2(0.90, 0.58), Vector2(0.24, 0.86), Vector2(0.78, 0.88), Vector2(0.50, 0.40), Vector2(0.95, 0.90)]
	var rad := [60.0, 70.0, 48.0, 56.0, 0.0, 0.0]
	for i in 4:
		var a := {"val": vals[i], "p": pos[i], "r": rad[i], "ph": randf() * TAU, "rot": randf() * TAU, "spin": randf_range(-0.5, 0.5)}
		_look(a)
		menu_asts.append(a)


## Gera o visual aleatório (forma, crateras, cor) de um asteroide.
func _look(a: Dictionary) -> void:
	var shape: Array = []
	for i in 14:
		shape.append(randf_range(0.84, 1.08))
	a["shape"] = shape
	var craters: Array = []
	for i in 3:
		craters.append({"ang": randf() * TAU, "dist": randf_range(0.72, 0.9), "size": randf_range(0.07, 0.14)})
	a["craters"] = craters
	a["col"] = rock_colors[randi() % rock_colors.size()]


func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best_score = int(cf.get_value("game", "best", 0))


func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "best", best_score)
	cf.save(SAVE_PATH)


# ---------------------------------------------------------------
# ÁUDIO (sons gerados por código)
# ---------------------------------------------------------------
func _init_audio() -> void:
	sfx = {
		"shoot": _tone(980.0, 260.0, 0.14, 0.28, 0.0, 1),
		"good": _tone(520.0, 1180.0, 0.24, 0.35),
		"bad": _tone(260.0, 70.0, 0.40, 0.40, 0.45, 1),
		"boom": _tone(260.0, 40.0, 0.45, 0.50, 0.85),
		"level": _tone(400.0, 1300.0, 0.45, 0.30),
	}
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)


func _tone(f0: float, f1: float, dur: float, vol: float = 0.4, noise: float = 0.0, wave: int = 0) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var f := lerpf(f0, f1, k)
		ph += TAU * f / float(rate)
		var s := sin(ph)
		if wave == 1:
			s = signf(s) * 0.6
		s = s * (1.0 - noise) + randf_range(-1.0, 1.0) * noise
		var env := (1.0 - k) * minf(1.0, k * 30.0)
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


func _play(sfx_name: String) -> void:
	if muted or not sfx.has(sfx_name):
		return
	var p: AudioStreamPlayer = players[player_idx]
	player_idx = (player_idx + 1) % players.size()
	p.stream = sfx[sfx_name]
	p.volume_db = -4.0
	p.play()


# ---------------------------------------------------------------
# FLUXO DE TELAS
# ---------------------------------------------------------------
func _goto_menu() -> void:
	state = State.MENU
	state_time = 0.0
	is_halted = false


func _start_game() -> void:
	score = 0
	lives = START_LIVES
	answered = 0
	correct_count = 0
	streak = 0
	new_record = false
	endless = false
	is_halted = false
	recent.clear()
	asteroids.clear()
	bolts.clear()
	particles.clear()
	rings.clear()
	floaters.clear()
	cam = Vector2.ZERO
	cam_vel = Vector2.ZERO
	state = State.PLAYING
	state_time = 0.0
	intro_pending = false
	_start_intro()


func _continue_endless() -> void:
	endless = true
	state = State.PLAYING
	state_time = 0.0
	is_halted = false
	_start_intro()


func _game_over() -> void:
	_finish_run()
	state = State.GAMEOVER
	state_time = 0.0


func _win() -> void:
	_finish_run()
	state = State.WIN
	state_time = 0.0
	_play("level")


func _finish_run() -> void:
	asteroids.clear()
	if score > best_score:
		best_score = score
		new_record = true
		_save_best()


## Mostra o aviso de nível e depois começa a pergunta.
func _start_intro() -> void:
	var lvl := _level()
	banner_text = "NÍVEL %d" % lvl
	banner_sub = "Tabuada do 2 ao %d" % _max_factor()
	if endless:
		banner_sub += "  •  Modo infinito"
	banner_timer = 1.9
	phase = Phase.FEEDBACK
	feedback_text = ""
	feedback_timer = 1.9
	question_text = "Prepare-se!"
	asteroids.clear()
	_play("level")


# ---------------------------------------------------------------
# REGRAS / PERGUNTAS
# ---------------------------------------------------------------
func _level() -> int:
	return 1 + floori(answered / float(QUESTIONS_PER_LEVEL))


func _max_factor() -> int:
	var idx := mini(_level(), MAX_FACTOR.size()) - 1
	return MAX_FACTOR[idx]


func _ast_count() -> int:
	return mini(4 + floori((_level() - 1) * 0.5), 6)


func _speed() -> float:
	return minf(SPEED_BASE + SPEED_PER_QUESTION * float(answered), SPEED_MAX)


func _new_question() -> void:
	var lvl := _level()
	var mx := _max_factor()
	var a := MIN_FACTOR
	var b := MIN_FACTOR
	for i in 30:
		a = randi_range(MIN_FACTOR, mx)
		b = randi_range(MIN_FACTOR, mx)
		if lvl > 1 and randf() < 0.6:
			var pm: int = MAX_FACTOR[mini(lvl, MAX_FACTOR.size()) - 2]
			if pm < mx:
				if randf() < 0.5:
					a = randi_range(pm + 1, mx)
				else:
					b = randi_range(pm + 1, mx)
		var key := "%d_%d" % [mini(a, b), maxi(a, b)]
		if not recent.has(key):
			break
	var key2 := "%d_%d" % [mini(a, b), maxi(a, b)]
	recent.append(key2)
	if recent.size() > 6:
		recent.pop_front()

	q_a = a
	q_b = b
	correct_answer = a * b
	question_text = "Quanto é %d × %d ?" % [a, b]
	feedback_text = ""

	var n := _ast_count()
	var opts := _make_options(a, b, n)
	opts.shuffle()
	asteroids.clear()
	for i in n:
		var ax := -WORLD_X + 2.0 * WORLD_X * float(i) / float(n - 1)
		var ast := {
			"val": opts[i], "x": ax, "y": randf_range(-WORLD_Y, WORLD_Y),
			"off": randf_range(0.0, 0.16), "ph": randf() * TAU,
			"rot": randf() * TAU, "spin": randf_range(-0.7, 0.7), "alive": true,
		}
		_look(ast)
		asteroids.append(ast)
	asteroids.sort_custom(func(p, q): return p["off"] > q["off"])
	ast_d = D_FAR
	phase = Phase.ACTIVE
	rings.append({"p": S * 0.5, "r": 10.0 * K, "vr": 340.0 * K, "life": 0.55, "m": 0.55, "col": Color(0.4, 0.9, 1.0), "w": 3.0 * K})


func _make_options(a: int, b: int, n: int) -> Array:
	var ans := a * b
	var pool: Array = [(a + 1) * b, (a - 1) * b, a * (b + 1), a * (b - 1), ans + 10, ans - 10,
		ans + 2, ans - 2, a + b, ans + a, ans - b, ans + b, ans - a]
	pool.shuffle()
	var res: Array = []
	for v in pool:
		if v > 3 and v != ans and not res.has(v):
			res.append(v)
			if res.size() >= n - 1:
				break
	while res.size() < n - 1:
		var w := ans + randi_range(-14, 14)
		if w > 3 and w != ans and not res.has(w):
			res.append(w)
	res.append(ans)
	return res


func _ast_world(a: Dictionary) -> Vector2:
	var x: float = a["x"]
	var y: float = a["y"]
	var ph: float = a["ph"]
	return Vector2(x + sin(t * 1.1 + ph) * 8.0, y + cos(t * 0.9 + ph) * 14.0)


func _proj(w: Vector2, d: float) -> Vector2:
	return S * 0.5 + (w - cam) * K / d


func _resolve_hit(a: Dictionary) -> void:
	var ad: float = ast_d + float(a["off"])
	var sp := _proj(_ast_world(a), ad)
	var r_px := AST_RADIUS * K / ad
	var eq := "%d × %d = %d" % [q_a, q_b, correct_answer]
	if int(a["val"]) == correct_answer:
		score += POINTS_PER_HIT
		correct_count += 1
		streak += 1
		_explode(sp, r_px, Color(0.3, 1.0, 0.6), 80)
		floaters.append({"p": sp, "t": 0.0, "txt": "+%d" % POINTS_PER_HIT, "col": Color(0.5, 1.0, 0.7)})
		_flash(Color(0.3, 1.0, 0.6), 0.18)
		var praise: Array = ["Correto!", "Isso mesmo!", "Perfeito!", "Boa!", "Excelente!"]
		feedback_text = "%s %s" % [praise[randi() % praise.size()], eq]
		feedback_good = true
		feedback_timer = 1.0
		_play("good")
		_play("boom")
	else:
		lives -= 1
		streak = 0
		_explode(sp, r_px, Color(1.0, 0.35, 0.3), 60)
		floaters.append({"p": sp, "t": 0.0, "txt": "-1 VIDA", "col": Color(1.0, 0.45, 0.4)})
		shake = 16.0
		_flash(Color(1.0, 0.2, 0.2), 0.3)
		feedback_text = "Ops! %s" % eq
		feedback_good = false
		feedback_timer = 2.3
		_play("bad")
	_end_round()


func _timeout() -> void:
	for a in asteroids:
		var ad: float = ast_d + float(a["off"])
		_explode(_proj(_ast_world(a), ad), AST_RADIUS * K / ad, Color(1.0, 0.45, 0.25), 24)
	lives -= 1
	streak = 0
	shake = 22.0
	_flash(Color(1.0, 0.2, 0.2), 0.35)
	feedback_text = "Tempo esgotado! %d × %d = %d" % [q_a, q_b, correct_answer]
	feedback_good = false
	feedback_timer = 2.3
	_play("bad")
	_play("boom")
	_end_round()


func _end_round() -> void:
	answered += 1
	asteroids.clear()
	phase = Phase.FEEDBACK
	if lives > 0 and answered % QUESTIONS_PER_LEVEL == 0:
		intro_pending = true


func _flash(c: Color, amount: float) -> void:
	flash_color = c
	flash = amount


func _explode(p: Vector2, r: float, col: Color, n: int) -> void:
	for i in n:
		var ang := randf() * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var life := randf_range(0.4, 1.1)
		particles.append({
			"p": p + dir * randf() * r * 0.5, "v": dir * randf_range(60.0, 520.0) * K,
			"life": life, "m": life, "col": col.lerp(Color(1, 1, 1), randf() * 0.5),
			"size": randf_range(2.0, 6.0) * K,
		})
	rings.append({"p": p, "r": r * 0.4, "vr": 520.0 * K, "life": 0.5, "m": 0.5, "col": col, "w": 5.0 * K})
	rings.append({"p": p, "r": r * 0.2, "vr": 300.0 * K, "life": 0.7, "m": 0.7, "col": Color(1, 1, 1), "w": 2.0 * K})


# ---------------------------------------------------------------
# ENTRADA (teclado, mouse e toque)
# ---------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_mode = true
		if event.pressed:
			touches[event.index] = event.position
			_on_press(event.position)
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			mouse_pos = event.position
			if event.pressed:
				touches[-1] = event.position
				_on_press(event.position)
			else:
				touches.erase(-1)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		mouse_pos = event.position
		if touches.has(-1):
			touches[-1] = event.position
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			_on_key(event.keycode)


func _on_key(k: int) -> void:
	if k == KEY_M:
		muted = not muted
		return
	match state:
		State.MENU:
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				_start_game()
		State.HOWTO:
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				_start_game()
			elif k == KEY_ESCAPE:
				_goto_menu()
		State.PLAYING:
			if k == KEY_P or k == KEY_ESCAPE:
				is_halted = not is_halted
		State.GAMEOVER, State.WIN:
			if state_time > 0.8 and (k == KEY_ENTER or k == KEY_KP_ENTER):
				_start_game()


func _on_press(pos: Vector2) -> void:
	if _sound_rect().has_point(pos):
		muted = not muted
		return
	if is_halted:
		is_halted = false
		return
	for b in buttons:
		var r: Rect2 = b["rect"]
		if r.has_point(pos) and state_time > 0.15:
			_do_button(b["id"])
			return


func _do_button(id: String) -> void:
	match id:
		"start":
			_start_game()
		"how":
			state = State.HOWTO
			state_time = 0.0
		"menu":
			_goto_menu()
		"endless":
			_continue_endless()


func _build_buttons() -> void:
	match state:
		State.MENU:
			_layout_buttons([["start", "INICIAR MISSÃO"], ["how", "COMO JOGAR"]], S.y * 0.58, 76.0, false)
		State.HOWTO:
			_layout_buttons([["menu", "VOLTAR"], ["start", "INICIAR MISSÃO"]], S.y - 96.0 * K, 64.0, true)
		State.GAMEOVER:
			_layout_buttons([["start", "JOGAR NOVAMENTE"], ["menu", "MENU INICIAL"]], S.y * 0.62, 66.0, false)
		State.WIN:
			_layout_buttons([["start", "JOGAR NOVAMENTE"], ["endless", "CONTINUAR (MODO INFINITO)"], ["menu", "MENU INICIAL"]], S.y * 0.58, 62.0, false)
		_:
			buttons.clear()


func _layout_buttons(defs: Array, top: float, h: float, horizontal: bool) -> void:
	buttons.clear()
	var w := 540.0 * K
	var hh := h * K
	var gap := 16.0 * K
	if horizontal:
		var total := defs.size() * w + (defs.size() - 1) * gap
		var x := S.x * 0.5 - total * 0.5
		for d in defs:
			buttons.append({"id": d[0], "text": d[1], "rect": Rect2(x, top, w, hh)})
			x += w + gap
	else:
		var y := top
		for d in defs:
			buttons.append({"id": d[0], "text": d[1], "rect": Rect2(S.x * 0.5 - w * 0.5, y, w, hh)})
			y += hh + gap


func _sound_rect() -> Rect2:
	return Rect2(S.x - 66.0 * K, 16.0 * K, 50.0 * K, 50.0 * K)


func _joy_center() -> Vector2:
	return Vector2(150.0 * K, S.y - 150.0 * K)


func _fire_center() -> Vector2:
	return Vector2(S.x - 150.0 * K, S.y - 150.0 * K)


func _touch_dir() -> Vector2:
	if not touch_mode:
		return Vector2.ZERO
	var jc := _joy_center()
	for k in touches:
		var p: Vector2 = touches[k]
		if p.distance_to(jc) < 190.0 * K:
			var d := (p - jc) / (80.0 * K)
			if d.length() < 0.18:
				return Vector2.ZERO
			return d.limit_length(1.0)
	return Vector2.ZERO


func _touch_fire() -> bool:
	var fc := _fire_center()
	for k in touches:
		var p: Vector2 = touches[k]
		if p.distance_to(fc) < 95.0 * K:
			return true
	return false


# ---------------------------------------------------------------
# ATUALIZAÇÃO
# ---------------------------------------------------------------
func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if is_halted:
		dt = 0.0
	t += dt
	state_time += delta
	_build_buttons()

	var target_speed := 0.18
	if state == State.PLAYING:
		target_speed = 0.3 + _speed() * 2.5
	star_speed = lerpf(star_speed, target_speed, 1.0 - exp(-2.0 * dt))
	_update_stars(dt)
	_update_fx(dt)

	if state == State.PLAYING:
		if not is_halted:
			_update_play(dt)
	else:
		var drift := Vector2(sin(t * 0.3) * 120.0, cos(t * 0.23) * 70.0)
		cam = cam.lerp(drift, 1.0 - exp(-1.5 * dt))

	var sh := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake
	position = sh
	queue_redraw()
	fx.queue_redraw()


func _update_stars(dt: float) -> void:
	for i in stars.size():
		var s: Vector3 = stars[i]
		s.z -= star_speed * dt
		if s.z < 0.2:
			s = Vector3(randf_range(-1000, 1000), randf_range(-700, 700), 6.0)
		stars[i] = s


func _update_fx(dt: float) -> void:
	for p in particles:
		p["p"] = p["p"] + p["v"] * dt
		p["v"] = p["v"] * maxf(0.0, 1.0 - 2.2 * dt)
		p["life"] = p["life"] - dt
	particles = particles.filter(func(p): return p["life"] > 0.0)
	for r in rings:
		r["r"] = r["r"] + r["vr"] * dt
		r["life"] = r["life"] - dt
	rings = rings.filter(func(r): return r["life"] > 0.0)
	for f in floaters:
		f["t"] = f["t"] + dt
		f["p"] = f["p"] + Vector2(0.0, -70.0 * K) * dt
	floaters = floaters.filter(func(f): return f["t"] < 1.2)
	for a in menu_asts:
		a["rot"] = a["rot"] + a["spin"] * dt
	shake = maxf(0.0, shake - 60.0 * dt)
	flash = maxf(0.0, flash - 1.2 * dt)
	banner_timer = maxf(0.0, banner_timer - dt)
	muzzle_t = maxf(0.0, muzzle_t - dt)


func _update_play(dt: float) -> void:
	# --- movimento da nave ---
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		inp.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		inp.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		inp.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		inp.y += 1.0
	inp += _touch_dir()
	if inp.length() > 1.0:
		inp = inp.normalized()
	cam_vel = cam_vel.lerp(inp * 640.0, 1.0 - exp(-9.0 * dt))
	cam += cam_vel * dt
	cam.x = clampf(cam.x, -CAM_X, CAM_X)
	cam.y = clampf(cam.y, -CAM_Y, CAM_Y)

	# --- disparo ---
	fire_cd -= dt
	var fire_held := Input.is_key_pressed(KEY_SPACE) or _touch_fire()
	if fire_held and fire_cd <= 0.0 and state_time > 0.35:
		_fire()

	# --- tiros ---
	for b in bolts:
		var old_d: float = b["d"]
		b["d"] = old_d + 5.5 * dt
		if phase == Phase.ACTIVE:
			for a in asteroids:
				var ad: float = ast_d + float(a["off"])
				if ad >= old_d - 0.03 and ad <= float(b["d"]) + 0.03:
					if _ast_world(a).distance_to(b["w"]) < AST_RADIUS:
						b["d"] = 99.0
						_resolve_hit(a)
						break
	bolts = bolts.filter(func(b): return b["d"] < 3.0)

	# --- rodada ---
	if phase == Phase.ACTIVE:
		ast_d -= _speed() * dt
		for a in asteroids:
			a["rot"] = a["rot"] + a["spin"] * dt
		for a in asteroids:
			if ast_d + float(a["off"]) <= D_NEAR:
				_timeout()
				break
	else:
		feedback_timer -= dt
		if feedback_timer <= 0.0:
			if lives <= 0:
				_game_over()
			elif (not endless) and answered >= QUESTIONS_PER_LEVEL * LEVELS_IN_MISSION:
				_win()
			elif intro_pending:
				intro_pending = false
				_start_intro()
			else:
				_new_question()


func _fire() -> void:
	bolts.append({"w": cam, "d": 0.55})
	fire_cd = 0.22
	muzzle_t = 0.1
	_play("shoot")


# ---------------------------------------------------------------
# DESENHO
# ---------------------------------------------------------------
func _draw() -> void:
	_draw_background()
	match state:
		State.MENU:
			_draw_menu()
		State.HOWTO:
			_draw_howto()
		State.PLAYING:
			_draw_play()
		State.GAMEOVER:
			_draw_end(false)
		State.WIN:
			_draw_end(true)
	_draw_buttons()
	_draw_sound_icon()
	if flash > 0.0:
		draw_rect(Rect2(-60, -60, S.x + 120, S.y + 120), Color(flash_color, minf(flash, 0.4)))


func _draw_background() -> void:
	var c1 := Color(0.01, 0.02, 0.07)
	var c2 := Color(0.07, 0.03, 0.15)
	draw_polygon(
		PackedVector2Array([Vector2(-60, -60), Vector2(S.x + 60, -60), Vector2(S.x + 60, S.y + 60), Vector2(-60, S.y + 60)]),
		PackedColorArray([c1, c1, c2, c2]))
	for nb in nebulas:
		var np: Vector2 = nb["p"]
		var c := Vector2(S.x * np.x, S.y * np.y) - cam * 0.02 * K
		var nr: float = nb["r"]
		var ncol: Color = nb["col"]
		for i in 7:
			draw_circle(c, nr * K * (1.0 - float(i) * 0.12), Color(ncol, 0.035))
	for pl in planets:
		var pp: Vector2 = pl["p"]
		var par: float = pl["par"]
		var c := Vector2(S.x * pp.x, S.y * pp.y) - cam * par * K
		_draw_planet(c, float(pl["r"]) * K, pl["col"], pl["ring"])
	for sv in stars:
		var s: Vector3 = sv
		var base := Vector2(s.x, s.y) - cam * 0.6
		var c := S * 0.5 + base * K / s.z
		if c.x < -50.0 or c.x > S.x + 50.0 or c.y < -50.0 or c.y > S.y + 50.0:
			continue
		var ctail := S * 0.5 + base * K / (s.z + star_speed * 0.09 + 0.01)
		var b := clampf(1.25 - s.z * 0.2, 0.12, 1.0)
		draw_line(ctail, c, Color(0.75, 0.88, 1.0, b), maxf(1.0, 1.7 * K / s.z), true)


func _draw_planet(c: Vector2, r: float, col: Color, ring: bool) -> void:
	for i in 4:
		draw_circle(c, r * (1.25 - float(i) * 0.06), Color(col.lightened(0.3), 0.05))
	if ring:
		_draw_ring(c, r, col, true)
	draw_circle(c, r, col.darkened(0.55))
	for i in 8:
		var f := float(i) / 7.0
		draw_circle(c + Vector2(-0.28, -0.28) * r * f, r * (1.0 - 0.55 * f), col.darkened(0.55).lerp(col.lightened(0.25), f))
	if ring:
		_draw_ring(c, r, col, false)


func _draw_ring(c: Vector2, r: float, col: Color, back: bool) -> void:
	draw_set_transform(c, -0.35, Vector2(1.0, 0.3))
	var a0 := PI if back else 0.0
	for k in 3:
		draw_arc(Vector2.ZERO, r * (1.55 + float(k) * 0.16), a0, a0 + PI, 40,
			Color(col.lightened(0.4), 0.55 - float(k) * 0.12), r * 0.06, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_asteroid(c: Vector2, r: float, a: Dictionary, glow: float = 0.0) -> void:
	var shape: Array = a["shape"]
	var rot: float = a["rot"]
	var base: Color = a["col"]
	var n := shape.size()
	var pts := PackedVector2Array()
	for i in n:
		var ang := rot + TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(ang), sin(ang)) * r * float(shape[i]))
	draw_circle(c, r * 1.35, Color(0.3, 0.8, 1.0, 0.06))
	draw_circle(c, r * 1.15, Color(0.3, 0.8, 1.0, 0.07))
	draw_colored_polygon(pts, base)
	var pts2 := PackedVector2Array()
	for p in pts:
		pts2.append(c + (p - c) * 0.82 + Vector2(-r * 0.06, -r * 0.06))
	draw_colored_polygon(pts2, base.lightened(0.12))
	for cr in a["craters"]:
		var cang: float = rot + float(cr["ang"])
		var cp := c + Vector2(cos(cang), sin(cang)) * r * float(cr["dist"])
		draw_circle(cp, r * float(cr["size"]), base.darkened(0.4))
	var closed := pts.duplicate()
	closed.append(pts[0])
	var edge := Color(0.55, 0.92, 1.0, 0.95)
	if glow > 0.0:
		edge = Color(1.0, 0.85, 0.3, 1.0)
		draw_arc(c, r * 1.22, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, 0.55), 4.0 * K, true)
	draw_polyline(closed, edge, maxf(1.5, 2.5 * K), true)
	# placa escura atrás do número, para leitura perfeita
	draw_circle(c, r * 0.66, Color(0.02, 0.04, 0.10, 0.85))
	draw_arc(c, r * 0.66, 0.0, TAU, 40, Color(0.5, 0.95, 1.0, 0.9), maxf(1.5, 2.0 * K), true)
	var txt := str(a["val"])
	var fsz := r * (0.78 if txt.length() <= 2 else 0.62)
	_txt_px(txt, c, fsz, Color(1, 1, 1), 1, maxf(2.0, r * 0.07))


func _txt(text: String, pos: Vector2, size: float, col: Color, align: int = 1, outline: float = 6.0) -> void:
	_txt_px(text, pos, size * K, col, align, outline * K)


## Texto com tamanho já em pixels de tela. pos = centro vertical da linha.
func _txt_px(text: String, pos: Vector2, size_px: float, col: Color, align: int = 1, outline_px: float = 4.0) -> void:
	var fs := maxi(8, int(size_px))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(pos.x - w * float(align) * 0.5, pos.y + fs * 0.35)
	if outline_px > 0.0:
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(outline_px), Color(0.0, 0.02, 0.08, 0.92))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _heart_pts(c: Vector2, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		var x := 16.0 * pow(sin(a), 3.0)
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(c + Vector2(x, y) * (s / 17.0))
	return pts


func _star_pts(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := -PI / 2.0 + float(i) * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


func _draw_buttons() -> void:
	for i in buttons.size():
		var b: Dictionary = buttons[i]
		var r: Rect2 = b["rect"]
		var hover := r.has_point(mouse_pos)
		var sb: StyleBoxFlat = sb_btn
		if hover:
			sb = sb_btn_hover
		elif b["id"] == "start":
			sb = sb_primary
		draw_style_box(sb, r)
		_txt(b["text"], r.get_center(), 30.0, Color(1, 1, 1), 1, 4.0)


func _draw_sound_icon() -> void:
	var r := _sound_rect()
	var c := r.get_center()
	var s := 1.0 * K
	draw_style_box(sb_panel, r)
	var sp := PackedVector2Array([Vector2(-10, -5), Vector2(-4, -5), Vector2(3, -11), Vector2(3, 11), Vector2(-4, 5), Vector2(-10, 5)])
	for i in sp.size():
		sp[i] = c + sp[i] * s * 1.1
	draw_colored_polygon(sp, Color(0.8, 0.95, 1.0))
	if muted:
		draw_line(c + Vector2(7, -7) * s, c + Vector2(17, 7) * s, Color(1, 0.4, 0.4), 3.0 * K, true)
		draw_line(c + Vector2(17, -7) * s, c + Vector2(7, 7) * s, Color(1, 0.4, 0.4), 3.0 * K, true)
	else:
		draw_arc(c + Vector2(4, 0) * s, 8.0 * s, -0.9, 0.9, 10, Color(0.8, 0.95, 1.0), 2.0 * K, true)
		draw_arc(c + Vector2(4, 0) * s, 14.0 * s, -0.9, 0.9, 10, Color(0.8, 0.95, 1.0), 2.0 * K, true)


func _draw_menu() -> void:
	for a in menu_asts:
		var pp: Vector2 = a["p"]
		var c := Vector2(S.x * pp.x, S.y * pp.y) + Vector2(sin(t * 0.4 + float(a["ph"])) * 20.0, cos(t * 0.3 + float(a["ph"])) * 14.0) * K
		_draw_asteroid(c, float(a["r"]) * K, a)
	var cx := S.x * 0.5
	_txt("MISSÃO", Vector2(cx, S.y * 0.14), 40.0, Color(0.5, 0.95, 1.0), 1, 6.0)
	_txt("TABUADA ESPACIAL", Vector2(cx, S.y * 0.27), 88.0, Color(1.0, 1.0, 1.0), 1, 12.0)
	_txt("Destrua o asteroide com a resposta certa!", Vector2(cx, S.y * 0.42), 30.0, Color(0.7, 0.9, 1.0), 1, 5.0)
	if best_score > 0:
		_txt("RECORDE: %d" % best_score, Vector2(cx, S.y * 0.50), 26.0, Color(1.0, 0.85, 0.3), 1, 5.0)
	_txt("Setas/WASD mover  •  Espaço atirar  •  M som", Vector2(cx, S.y - 30.0 * K), 20.0, Color(0.6, 0.75, 0.9), 1, 4.0)


func _draw_howto() -> void:
	var cx := S.x * 0.5
	var pr := Rect2(cx - 520.0 * K, 56.0 * K, 1040.0 * K, S.y - 190.0 * K)
	draw_style_box(sb_panel, pr)
	_txt("COMO JOGAR", Vector2(cx, pr.position.y + 50.0 * K), 50.0, Color(0.5, 0.95, 1.0), 1, 6.0)
	var lines: Array = [
		"Leia a pergunta no topo da tela. Ex.: Quanto é 7 × 8 ?",
		"Mova a nave: SETAS ou W A S D  (no celular, use o joystick).",
		"Atire com ESPAÇO (ou botão FOGO) só no asteroide com a resposta CERTA.",
		"Acertou: +100 pontos!   Errou ou deixou passar: -1 vida.",
		"Você tem 3 vidas. A cada pergunta, os asteroides ficam mais rápidos.",
		"Complete 5 níveis (25 perguntas) para vencer!   P = pausa   M = som",
	]
	var y := pr.position.y + 125.0 * K
	for i in lines.size():
		var cp := Vector2(pr.position.x + 56.0 * K, y)
		draw_circle(cp, 17.0 * K, Color(0.1, 0.4, 0.6))
		draw_arc(cp, 17.0 * K, 0.0, TAU, 28, Color(0.5, 0.95, 1.0), 2.0 * K, true)
		_txt_px(str(i + 1), cp, 20.0 * K, Color(1, 1, 1), 1, 0.0)
		_txt_px(lines[i], Vector2(pr.position.x + 92.0 * K, y), 24.0 * K, Color(0.92, 0.97, 1.0), 0, 3.0 * K)
		y += 58.0 * K


func _draw_play() -> void:
	# --- asteroides ---
	var locked := -1
	if phase == Phase.ACTIVE:
		for i in asteroids.size():
			if _ast_world(asteroids[i]).distance_to(cam) < AST_RADIUS * 0.95:
				locked = i
	for i in asteroids.size():
		var a: Dictionary = asteroids[i]
		var ad: float = ast_d + float(a["off"])
		var c := _proj(_ast_world(a), ad)
		_draw_asteroid(c, AST_RADIUS * K / ad, a, 1.0 if i == locked else 0.0)

	# --- alerta de impacto ---
	var frac := clampf((D_FAR - ast_d) / (D_FAR - D_NEAR), 0.0, 1.0)
	if phase == Phase.ACTIVE and frac > 0.7:
		var pulse := 0.5 + 0.5 * sin(t * 12.0)
		draw_rect(Rect2(0, 0, S.x, S.y), Color(1.0, 0.1, 0.1, 0.22 * pulse * (frac - 0.7) / 0.3), false, 12.0 * K)

	_draw_cockpit()
	_draw_crosshair(locked >= 0)
	_draw_hud(frac)
	_draw_touch_controls()

	for f in floaters:
		var tt: float = f["t"]
		var col: Color = f["col"]
		_txt_px(f["txt"], f["p"], 46.0 * K * (1.0 + 0.3 * minf(tt * 4.0, 1.0)), Color(col, clampf((1.2 - tt) * 2.0, 0.0, 1.0)), 1, 6.0 * K)

	if banner_timer > 0.0 and banner_text != "":
		var al := clampf(banner_timer * 2.0, 0.0, 1.0)
		_txt(banner_text, Vector2(S.x * 0.5, S.y * 0.42), 96.0, Color(1.0, 0.9, 0.4, al), 1, 10.0)
		_txt(banner_sub, Vector2(S.x * 0.5, S.y * 0.42 + 78.0 * K), 34.0, Color(0.8, 0.95, 1.0, al), 1, 5.0)

	if is_halted:
		draw_rect(Rect2(0, 0, S.x, S.y), Color(0, 0, 0, 0.55))
		_txt("PAUSADO", S.y * Vector2(0.0, 0.0) + Vector2(S.x * 0.5, S.y * 0.45), 90.0, Color(1, 1, 1), 1, 10.0)
		_txt("Pressione P (ou toque na tela) para continuar", Vector2(S.x * 0.5, S.y * 0.58), 28.0, Color(0.8, 0.95, 1.0), 1, 5.0)


func _draw_cockpit() -> void:
	var off := Vector2(-cam_vel.x * 0.015, -cam_vel.y * 0.01) * K
	draw_set_transform(off, 0.0, Vector2.ONE)
	var W := S.x
	var H := S.y
	var dash := PackedVector2Array([
		Vector2(-20, H + 20), Vector2(-20, H - 80.0 * K), Vector2(W * 0.10, H - 48.0 * K),
		Vector2(W * 0.30, H - 34.0 * K), Vector2(W * 0.70, H - 34.0 * K),
		Vector2(W * 0.90, H - 48.0 * K), Vector2(W + 20, H - 80.0 * K), Vector2(W + 20, H + 20)])
	draw_colored_polygon(dash, Color(0.03, 0.05, 0.10, 0.96))
	draw_polyline(dash.slice(1, 7), Color(0.3, 0.85, 1.0, 0.75), 2.5 * K, true)
	var lp := PackedVector2Array([Vector2(-20, H * 0.20), Vector2(W * 0.018, H * 0.20), Vector2(W * 0.06, H - 52.0 * K), Vector2(-20, H - 80.0 * K)])
	var rp := PackedVector2Array([Vector2(W + 20, H * 0.20), Vector2(W * 0.982, H * 0.20), Vector2(W * 0.94, H - 52.0 * K), Vector2(W + 20, H - 80.0 * K)])
	draw_colored_polygon(lp, Color(0.03, 0.05, 0.10, 0.96))
	draw_colored_polygon(rp, Color(0.03, 0.05, 0.10, 0.96))
	draw_line(lp[1], lp[2], Color(0.3, 0.85, 1.0, 0.6), 2.0 * K, true)
	draw_line(rp[1], rp[2], Color(0.3, 0.85, 1.0, 0.6), 2.0 * K, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_crosshair(locked: bool) -> void:
	var c := S * 0.5
	var col := Color(0.4, 1.0, 1.0, 0.9)
	var r := 28.0 * K
	if locked:
		col = Color(1.0, 0.85, 0.3, 1.0)
		r = 22.0 * K
	draw_arc(c, r, 0.0, TAU, 40, col, 2.5 * K, true)
	for k in 4:
		var d := Vector2.from_angle(float(k) * PI / 2.0)
		draw_line(c + d * (r + 4.0 * K), c + d * (r + 16.0 * K), col, 2.5 * K, true)
	draw_circle(c, 3.0 * K, col)


func _draw_hud(frac: float) -> void:
	var cx := S.x * 0.5
	# painel de pontos
	var hp := Rect2(16.0 * K, 16.0 * K, 250.0 * K, 118.0 * K)
	draw_style_box(sb_panel, hp)
	_txt("PONTOS", Vector2(hp.position.x + 16.0 * K, hp.position.y + 22.0 * K), 18.0, Color(0.5, 0.95, 1.0), 0, 3.0)
	_txt("%06d" % score, Vector2(hp.position.x + 16.0 * K, hp.position.y + 56.0 * K), 40.0, Color(1, 1, 1), 0, 5.0)
	var prog := "Pergunta %d" % (answered + 1)
	if not endless:
		prog += " / %d" % (QUESTIONS_PER_LEVEL * LEVELS_IN_MISSION)
	_txt("NÍVEL %d   %s" % [_level(), prog], Vector2(hp.position.x + 16.0 * K, hp.position.y + 90.0 * K), 18.0, Color(0.85, 0.95, 1.0), 0, 3.0)
	if streak >= 2:
		_txt("SEQUÊNCIA x%d" % streak, Vector2(hp.position.x + 16.0 * K, hp.position.y + 150.0 * K), 20.0, Color(1.0, 0.85, 0.3), 0, 4.0)

	# pergunta
	var pw := 640.0 * K
	var pr := Rect2(cx - pw * 0.5, 16.0 * K, pw, 92.0 * K)
	draw_style_box(sb_panel, pr)
	_txt(question_text, pr.get_center(), 52.0, Color(1, 1, 1), 1, 6.0)

	# barra de impacto
	var br := Rect2(cx - pw * 0.5, pr.end.y + 10.0 * K, pw, 9.0 * K)
	draw_rect(br, Color(0.05, 0.1, 0.2, 0.8))
	if phase == Phase.ACTIVE:
		var col := Color(0.3, 1.0, 0.6).lerp(Color(1.0, 0.3, 0.25), frac)
		draw_rect(Rect2(br.position, Vector2(br.size.x * (1.0 - frac), br.size.y)), col)

	# feedback
	if feedback_text != "":
		var fc := Color(0.5, 1.0, 0.7) if feedback_good else Color(1.0, 0.5, 0.45)
		_txt(feedback_text, Vector2(cx, br.end.y + 42.0 * K), 40.0, fc, 1, 7.0)

	# vidas
	for j in START_LIVES:
		var hc := Vector2(S.x - 90.0 * K - float(START_LIVES - 1 - j) * 46.0 * K, 42.0 * K)
		var pts := _heart_pts(hc, 22.0 * K)
		if j < lives:
			draw_colored_polygon(pts, Color(1.0, 0.25, 0.4))
		else:
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, Color(0.6, 0.35, 0.45, 0.8), 2.0 * K, true)


func _draw_touch_controls() -> void:
	var fc := _fire_center()
	var pressed := _touch_fire() or Input.is_key_pressed(KEY_SPACE)
	draw_circle(fc, 80.0 * K, Color(1.0, 0.3, 0.25, 0.45 if pressed else 0.25))
	draw_arc(fc, 80.0 * K, 0.0, TAU, 40, Color(1.0, 0.6, 0.5, 0.8), 3.0 * K, true)
	_txt("FOGO", fc, 30.0, Color(1, 1, 1, 0.95), 1, 4.0)
	if touch_mode:
		var jc := _joy_center()
		draw_circle(jc, 90.0 * K, Color(0.3, 0.8, 1.0, 0.18))
		draw_arc(jc, 90.0 * K, 0.0, TAU, 40, Color(0.5, 0.95, 1.0, 0.7), 3.0 * K, true)
		draw_circle(jc + _touch_dir() * 55.0 * K, 36.0 * K, Color(0.6, 0.95, 1.0, 0.7))


func _draw_end(win: bool) -> void:
	var cx := S.x * 0.5
	if win:
		_txt("MISSÃO CONCLUÍDA!", Vector2(cx, S.y * 0.12), 76.0, Color(1.0, 0.88, 0.35), 1, 10.0)
		for i in 3:
			var col := Color(1.0, 0.85, 0.25) if i < lives else Color(0.35, 0.35, 0.45, 0.7)
			draw_colored_polygon(_star_pts(Vector2(cx + float(i - 1) * 110.0 * K, S.y * 0.27), 46.0 * K), col)
	else:
		_txt("FIM DE JOGO", Vector2(cx, S.y * 0.16), 90.0, Color(1.0, 0.4, 0.4), 1, 10.0)
	var acc := int(round(correct_count * 100.0 / maxf(1.0, float(answered))))
	var y := S.y * (0.39 if win else 0.33)
	_txt("Pontuação: %d" % score, Vector2(cx, y), 44.0, Color(1, 1, 1), 1, 6.0)
	_txt("Acertos: %d de %d  (%d%%)" % [correct_count, answered, acc], Vector2(cx, y + 54.0 * K), 28.0, Color(0.8, 0.95, 1.0), 1, 5.0)
	if new_record:
		_txt("NOVO RECORDE!", Vector2(cx, y + 100.0 * K), 30.0, Color(1.0, 0.85, 0.3), 1, 5.0)
	else:
		_txt("Recorde: %d" % best_score, Vector2(cx, y + 100.0 * K), 24.0, Color(1.0, 0.85, 0.3), 1, 5.0)
	if not win:
		_txt("Quase lá! Treine mais um pouco e tente de novo.", Vector2(cx, y + 150.0 * K), 24.0, Color(0.7, 0.9, 1.0), 1, 4.0)


func _muzzle(side: float) -> Vector2:
	return Vector2(S.x * 0.5 + side * S.x * 0.30, S.y - 40.0 * K)


## Camada de efeitos (brilho aditivo): lasers, partículas e ondas.
func _draw_fx() -> void:
	if state == State.PLAYING:
		for b in bolts:
			var bd: float = b["d"]
			var u := clampf((bd - 0.55) / 2.05, 0.0, 1.0)
			var target := _proj(b["w"], bd)
			var f_tip := clampf(u * 3.2, 0.0, 1.0)
			var f_tail := clampf(u * 3.2 - 0.4, 0.0, 1.0)
			for side in [-1.0, 1.0]:
				var m := _muzzle(side)
				var tip := m.lerp(target, f_tip)
				var tail := m.lerp(target, f_tail)
				fx.draw_line(tail, tip, Color(0.2, 0.9, 1.0, 0.35), 14.0 * K, true)
				fx.draw_line(tail, tip, Color(0.85, 1.0, 1.0, 1.0), 4.0 * K, true)
		if muzzle_t > 0.0:
			for side in [-1.0, 1.0]:
				fx.draw_circle(_muzzle(side), 30.0 * K * muzzle_t / 0.1, Color(0.5, 1.0, 1.0, 0.7))
	for r in rings:
		var life: float = r["life"]
		var col: Color = r["col"]
		fx.draw_arc(r["p"], r["r"], 0.0, TAU, 48, Color(col, clampf(life / float(r["m"]), 0.0, 1.0)), r["w"], true)
	for p in particles:
		var col2: Color = p["col"]
		var al := clampf(float(p["life"]) / float(p["m"]), 0.0, 1.0)
		fx.draw_circle(p["p"], float(p["size"]) * (0.4 + 0.6 * al), Color(col2, al))
