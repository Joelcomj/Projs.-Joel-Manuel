extends Node2D
## MISSÃO TABUADA ESPACIAL — jogo educativo (Godot 4)
## Tudo é desenhado por código: não precisa de imagens nem de áudio externos.
## Cena: um único Node2D (main.tscn) com este script.

enum State { MENU, HOWTO, PLAYING, GAMEOVER, WIN, SETTINGS, CREDITS, EXIT }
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
var U := 1.0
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
var has_saved_run := false
var return_state: int = State.MENU
var language := "pt"
var music_volume := 0.62
var sfx_volume := 0.78
var reduced_effects := false
var fullscreen := false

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
var selected_button_index := 0
var buttons_state := -1

var muted := false
var sfx := {}
var players: Array = []
var player_idx := 0
var music_player: AudioStreamPlayer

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
	_apply_music_volume()
	_goto_menu()


func _exit_tree() -> void:
	for player in players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	players.clear()
	if is_instance_valid(music_player):
		music_player.stop()
		music_player.stream = null
	sfx.clear()


func _update_size() -> void:
	S = get_viewport_rect().size
	K = minf(S.x / 1280.0, S.y / 720.0)
	var pixel_scale := 1.0
	if OS.has_feature("web"):
		pixel_scale = clampf(float(JavaScriptBridge.eval("window.devicePixelRatio")), 1.0, 3.0)
	else:
		pixel_scale = clampf(DisplayServer.screen_get_scale(), 1.0, 3.0)
	U = pixel_scale * minf(1.0, maxf(K, minf(S.x / (390.0 * pixel_scale), S.y / (480.0 * pixel_scale))))


func _is_wide() -> bool:
	return S.x >= 720.0 and S.x >= S.y * 1.15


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
	var pos := [Vector2(0.06, 0.78), Vector2(0.94, 0.76), Vector2(0.09, 0.91), Vector2(0.91, 0.91), Vector2(0.50, 0.40), Vector2(0.95, 0.90)]
	var rad := [34.0, 38.0, 30.0, 32.0, 0.0, 0.0]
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
	if cf.load(SAVE_PATH) != OK:
		return
	best_score = maxi(0, int(cf.get_value("game", "best", 0)))
	language = str(cf.get_value("settings", "language", "pt"))
	if language != "en":
		language = "pt"
	music_volume = clampf(float(cf.get_value("settings", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cf.get_value("settings", "sfx_volume", sfx_volume)), 0.0, 1.0)
	reduced_effects = bool(cf.get_value("settings", "reduced_effects", false))
	fullscreen = bool(cf.get_value("settings", "fullscreen", false))
	muted = bool(cf.get_value("settings", "muted", false))
	has_saved_run = bool(cf.get_value("run", "active", false))
	if has_saved_run:
		score = clampi(int(cf.get_value("run", "score", 0)), 0, 100000000)
		lives = clampi(int(cf.get_value("run", "lives", START_LIVES)), 1, START_LIVES)
		answered = clampi(int(cf.get_value("run", "answered", 0)), 0, 1000000)
		correct_count = clampi(int(cf.get_value("run", "correct_count", 0)), 0, answered)
		streak = clampi(int(cf.get_value("run", "streak", 0)), 0, answered)
		endless = bool(cf.get_value("run", "endless", false))


func _save_best() -> void:
	_save_profile()


func _save_settings() -> void:
	_save_profile()


func _save_run() -> void:
	if not endless and answered >= QUESTIONS_PER_LEVEL * LEVELS_IN_MISSION:
		_clear_saved_run()
		return
	has_saved_run = true
	_save_profile()


func _clear_saved_run() -> void:
	has_saved_run = false
	_save_profile()


func _save_profile() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "best", best_score)
	cf.set_value("settings", "language", language)
	cf.set_value("settings", "music_volume", music_volume)
	cf.set_value("settings", "sfx_volume", sfx_volume)
	cf.set_value("settings", "reduced_effects", reduced_effects)
	cf.set_value("settings", "fullscreen", fullscreen)
	cf.set_value("settings", "muted", muted)
	cf.set_value("run", "active", has_saved_run)
	if has_saved_run:
		cf.set_value("run", "score", score)
		cf.set_value("run", "lives", lives)
		cf.set_value("run", "answered", answered)
		cf.set_value("run", "correct_count", correct_count)
		cf.set_value("run", "streak", streak)
		cf.set_value("run", "endless", endless)
	cf.save(SAVE_PATH)


func _tr(portuguese: String, english: String) -> String:
	return portuguese if language == "pt" else english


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
	music_player = AudioStreamPlayer.new()
	music_player.stream = _ambient_loop()
	music_player.volume_db = linear_to_db(maxf(music_volume, 0.001))
	add_child(music_player)
	if DisplayServer.get_name() != "headless":
		music_player.play()


func _ambient_loop() -> AudioStreamWAV:
	var rate := 22050
	var frames := rate * 8
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var clock := float(i) / float(rate)
		var swell := 0.72 + 0.28 * sin(TAU * clock / 8.0)
		var pad := sin(TAU * 110.0 * clock) * 0.52 + sin(TAU * 165.0 * clock) * 0.30 + sin(TAU * 220.0 * clock) * 0.18
		var value := int(clampf(pad * swell * 0.08, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	stream.data = data
	return stream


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
	if DisplayServer.get_name() == "headless" or muted or sfx_volume <= 0.001 or not sfx.has(sfx_name):
		return
	var p: AudioStreamPlayer = players[player_idx]
	player_idx = (player_idx + 1) % players.size()
	p.stream = sfx[sfx_name]
	p.volume_db = linear_to_db(maxf(sfx_volume, 0.001)) - 4.0
	p.play()


func _apply_music_volume() -> void:
	if is_instance_valid(music_player):
		music_player.volume_db = linear_to_db(maxf(music_volume, 0.001))
		music_player.stream_paused = muted or music_volume <= 0.001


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
	_save_run()


func _resume_run() -> void:
	if not has_saved_run:
		return
	is_halted = false
	state = State.PLAYING
	state_time = 0.0
	recent.clear()
	asteroids.clear()
	bolts.clear()
	particles.clear()
	rings.clear()
	floaters.clear()
	cam = Vector2.ZERO
	cam_vel = Vector2.ZERO
	intro_pending = false
	_start_intro()


func _continue_endless() -> void:
	endless = true
	state = State.PLAYING
	state_time = 0.0
	is_halted = false
	_start_intro()
	_save_run()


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
	_clear_saved_run()


## Mostra o aviso de nível e depois começa a pergunta.
func _start_intro() -> void:
	var lvl := _level()
	banner_text = _tr("NÍVEL %d", "LEVEL %d") % lvl
	banner_sub = _tr("Tabuada do 2 ao %d", "Tables from 2 to %d") % _max_factor()
	if endless:
		banner_sub += _tr("  •  Modo infinito", "  •  Endless mode")
	banner_timer = 1.9
	phase = Phase.FEEDBACK
	feedback_text = ""
	feedback_timer = 1.9
	question_text = _tr("Prepare-se!", "Get ready!")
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


func _asteroid_world_radius() -> float:
	return AST_RADIUS * (1.25 if not _is_wide() else 1.0)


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
	question_text = _tr("Quanto é %d × %d?", "What is %d × %d?") % [a, b]
	feedback_text = ""

	var n := _ast_count()
	var opts := _make_options(a, b, n)
	opts.shuffle()
	asteroids.clear()
	var horizontal_span := WORLD_X * (1.35 if not _is_wide() else 1.0)
	var vertical_span := WORLD_Y * (1.35 if not _is_wide() else 1.0)
	for i in n:
		var ax := -horizontal_span + 2.0 * horizontal_span * float(i) / float(n - 1)
		var ast := {
			"val": opts[i], "x": ax, "y": randf_range(-vertical_span, vertical_span),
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
	var r_px := _asteroid_world_radius() * K / ad
	var eq := "%d × %d = %d" % [q_a, q_b, correct_answer]
	if int(a["val"]) == correct_answer:
		score += POINTS_PER_HIT
		correct_count += 1
		streak += 1
		_explode(sp, r_px, Color(0.3, 1.0, 0.6), 80)
		floaters.append({"p": sp, "t": 0.0, "txt": "+%d" % POINTS_PER_HIT, "col": Color(0.5, 1.0, 0.7)})
		_flash(Color(0.3, 1.0, 0.6), 0.18)
		var praise: Array = ["Correto!", "Isso mesmo!", "Perfeito!", "Boa!", "Excelente!"] if language == "pt" else ["Correct!", "That's it!", "Perfect!", "Nice!", "Excellent!"]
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
		feedback_text = _tr("Ops! %s", "Not quite! %s") % eq
		feedback_good = false
		feedback_timer = 2.3
		_play("bad")
	_end_round()


func _timeout() -> void:
	for a in asteroids:
		var ad: float = ast_d + float(a["off"])
		_explode(_proj(_ast_world(a), ad), _asteroid_world_radius() * K / ad, Color(1.0, 0.45, 0.25), 24)
	lives -= 1
	streak = 0
	shake = 22.0
	_flash(Color(1.0, 0.2, 0.2), 0.35)
	feedback_text = _tr("Tempo esgotado! %d × %d = %d", "Time's up! %d × %d = %d") % [q_a, q_b, correct_answer]
	feedback_good = false
	feedback_timer = 2.3
	_play("bad")
	_play("boom")
	_end_round()


func _end_round() -> void:
	answered += 1
	asteroids.clear()
	phase = Phase.FEEDBACK
	if lives > 0:
		_save_run()
	if lives > 0 and answered % QUESTIONS_PER_LEVEL == 0:
		intro_pending = true


func _flash(c: Color, amount: float) -> void:
	flash_color = c
	flash = amount


func _explode(p: Vector2, r: float, col: Color, n: int) -> void:
	var particle_count := maxi(12, int(n / 3)) if reduced_effects else n
	for i in particle_count:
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
			if state == State.SETTINGS:
				_save_settings()
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position
		_drag_audio_slider(event.position)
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
				if state == State.SETTINGS:
					_save_settings()
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		mouse_pos = event.position
		if touches.has(-1):
			touches[-1] = event.position
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_drag_audio_slider(event.position)
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			_on_key(event.keycode)


func _on_key(k: int) -> void:
	if k == KEY_M:
		muted = not muted
		_apply_music_volume()
		_save_settings()
		return
	if k == KEY_TAB or k == KEY_DOWN or k == KEY_RIGHT:
		if not buttons.is_empty():
			selected_button_index = (selected_button_index + 1) % buttons.size()
		return
	if k == KEY_UP or k == KEY_LEFT:
		if not buttons.is_empty():
			selected_button_index = posmod(selected_button_index - 1, buttons.size())
		return
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		if not buttons.is_empty() and (state != State.PLAYING or is_halted):
			selected_button_index = clampi(selected_button_index, 0, buttons.size() - 1)
			_do_button(buttons[selected_button_index]["id"])
			return
	if k == KEY_F11:
		_toggle_fullscreen()
		return
	if k == KEY_ESCAPE:
		if state == State.PLAYING:
			is_halted = not is_halted
			if is_halted:
				_save_run()
			return
		if state == State.HOWTO or state == State.SETTINGS or state == State.CREDITS or state == State.EXIT:
			_return_from_overlay()
			return
	match state:
		State.MENU:
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				_start_game()
		State.HOWTO:
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				if return_state == State.SETTINGS:
					_return_from_overlay()
				else:
					_start_game()
		State.PLAYING:
			if is_halted and (k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE):
				is_halted = false
			elif k == KEY_P:
				is_halted = not is_halted
				if is_halted:
					_save_run()
		State.GAMEOVER, State.WIN:
			if state_time > 0.8 and (k == KEY_ENTER or k == KEY_KP_ENTER):
				_start_game()


func _on_press(pos: Vector2) -> void:
	if _sound_rect().has_point(pos):
		muted = not muted
		_apply_music_volume()
		_save_settings()
		return
	if state == State.SETTINGS and _set_audio_slider(pos):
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
		"continue":
			_resume_run()
		"resume":
			is_halted = false
		"restart":
			_start_game()
		"how":
			return_state = state
			state = State.HOWTO
			state_time = 0.0
		"controls":
			return_state = State.SETTINGS
			state = State.HOWTO
			state_time = 0.0
		"settings":
			return_state = state
			state = State.SETTINGS
			state_time = 0.0
		"credits":
			return_state = State.MENU
			state = State.CREDITS
			state_time = 0.0
		"language":
			language = "en" if language == "pt" else "pt"
			_save_settings()
		"fullscreen":
			_toggle_fullscreen()
		"effects":
			reduced_effects = not reduced_effects
			_save_settings()
		"back":
			_return_from_overlay()
		"menu":
			if state == State.PLAYING and is_halted:
				_save_run()
			_goto_menu()
		"endless":
			_continue_endless()
		"exit":
			if OS.has_feature("web"):
				state = State.EXIT
				state_time = 0.0
			else:
				get_tree().quit()


func _return_from_overlay() -> void:
	state = return_state
	state_time = 0.0
	cam_vel = Vector2.ZERO


func _toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_update_size()
	_save_settings()


func _build_buttons() -> void:
	if buttons_state != state:
		buttons_state = state
		selected_button_index = 0
	var wide := _is_wide()
	match state:
		State.MENU:
			var defs := [["start", _tr("INICIAR MISSÃO", "START MISSION")]]
			if has_saved_run:
				defs.append(["continue", _tr("CONTINUAR MISSÃO", "CONTINUE MISSION")])
			defs.append_array([["how", _tr("COMO JOGAR", "HOW TO PLAY")], ["settings", _tr("CONFIGURAÇÕES", "SETTINGS")], ["credits", _tr("CRÉDITOS", "CREDITS")], ["exit", _tr("SAIR", "EXIT")]])
			_layout_grid_buttons(defs, S.y * (0.50 if wide else 0.45), 56.0 * U if wide else 48.0 * U, 2 if wide else 1)
		State.HOWTO:
			var help_defs := [["back", _tr("VOLTAR", "BACK")]]
			if return_state != State.SETTINGS:
				help_defs.append(["start", _tr("INICIAR MISSÃO", "START MISSION")])
			_layout_grid_buttons(help_defs, S.y - (84.0 if wide else 142.0) * U, 56.0 * U, 2 if wide else 1)
		State.SETTINGS:
			var settings_defs := [
				["language", _tr("IDIOMA: PORTUGUÊS", "LANGUAGE: ENGLISH")],
				["fullscreen", _tr("TELA CHEIA: %s", "FULLSCREEN: %s") % _tr("LIGADA", "ON") if fullscreen else _tr("TELA CHEIA: %s", "FULLSCREEN: %s") % _tr("DESLIGADA", "OFF")],
				["effects", _tr("EFEITOS REDUZIDOS: %s", "REDUCED EFFECTS: %s") % _tr("SIM", "ON") if reduced_effects else _tr("EFEITOS REDUZIDOS: %s", "REDUCED EFFECTS: %s") % _tr("NÃO", "OFF")],
				["controls", _tr("CONTROLES", "CONTROLS")],
				["back", _tr("VOLTAR", "BACK")]
			]
			_layout_grid_buttons(settings_defs, S.y * (0.58 if wide else 0.56), 52.0 * U, 2 if wide else 1)
		State.CREDITS, State.EXIT:
			_layout_grid_buttons([["back", _tr("VOLTAR AO MENU", "BACK TO MENU")]], S.y * 0.74, 58.0 * U, 1)
		State.PLAYING:
			if is_halted:
				_layout_grid_buttons([["resume", _tr("RETOMAR", "RESUME")], ["restart", _tr("RECOMEÇAR", "RESTART")], ["settings", _tr("CONFIGURAÇÕES", "SETTINGS")], ["menu", _tr("MENU INICIAL", "MAIN MENU")]], S.y * 0.55, 56.0 * U, 2 if wide else 1)
			else:
				buttons.clear()
		State.GAMEOVER:
			_layout_grid_buttons([["start", _tr("JOGAR NOVAMENTE", "PLAY AGAIN")], ["menu", _tr("MENU INICIAL", "MAIN MENU")]], S.y * 0.63, 58.0 * U, 2 if wide else 1)
		State.WIN:
			_layout_grid_buttons([["start", _tr("JOGAR NOVAMENTE", "PLAY AGAIN")], ["endless", _tr("MODO INFINITO", "ENDLESS MODE")], ["menu", _tr("MENU INICIAL", "MAIN MENU")]], S.y * 0.61, 56.0 * U, 2 if wide else 1)


func _layout_buttons(defs: Array, top: float, h: float, horizontal: bool) -> void:
	_layout_grid_buttons(defs, top, h * U, 2 if horizontal and _is_wide() else 1)


func _layout_grid_buttons(defs: Array, top: float, h: float, columns: int) -> void:
	buttons.clear()
	if defs.is_empty():
		return
	var cols := mini(maxi(columns, 1), defs.size())
	var gap := 12.0 * U
	var w := minf(520.0 * U, (S.x - 36.0 * U - gap * float(cols - 1)) / float(cols))
	var hh := h
	for i in defs.size():
		var row := int(i / cols)
		var col := i % cols
		var in_row := mini(cols, defs.size() - row * cols)
		var row_width := float(in_row) * w + float(in_row - 1) * gap
		var x := S.x * 0.5 - row_width * 0.5 + float(col) * (w + gap)
		var y := top + float(row) * (hh + gap)
		buttons.append({"id": defs[i][0], "text": defs[i][1], "rect": Rect2(x, y, w, hh)})


func _audio_slider_rect(index: int) -> Rect2:
	var w := minf(360.0 * U, S.x - 72.0 * U)
	var y := S.y * (0.34 if index == 0 else 0.45)
	return Rect2((S.x - w) * 0.5, y, w, 18.0 * U)


func _set_audio_slider_value(index: int, value: float) -> void:
	if index == 0:
		music_volume = value
		_apply_music_volume()
	else:
		sfx_volume = value


func _set_audio_slider(pos: Vector2) -> bool:
	for index in 2:
		var rect := _audio_slider_rect(index)
		var hitbox := rect.grow_individual(0.0, 12.0 * U, 0.0, 12.0 * U)
		if hitbox.has_point(pos):
			_set_audio_slider_value(index, clampf((pos.x - rect.position.x) / rect.size.x, 0.0, 1.0))
			_save_settings()
			return true
	return false


func _drag_audio_slider(pos: Vector2) -> void:
	if state != State.SETTINGS:
		return
	for index in 2:
		var rect := _audio_slider_rect(index)
		if absf(pos.y - rect.get_center().y) <= 28.0 * U:
			_set_audio_slider_value(index, clampf((pos.x - rect.position.x) / rect.size.x, 0.0, 1.0))


func _sound_rect() -> Rect2:
	return Rect2(S.x - 66.0 * U, 16.0 * U, 50.0 * U, 50.0 * U)


func _joy_center() -> Vector2:
	return Vector2(104.0 * U, S.y - 124.0 * U)


func _fire_center() -> Vector2:
	return Vector2(S.x - 104.0 * U, S.y - 124.0 * U)


func _touch_dir() -> Vector2:
	if not touch_mode:
		return Vector2.ZERO
	var jc := _joy_center()
	for k in touches:
		var p: Vector2 = touches[k]
		if p.distance_to(jc) < 106.0 * U:
			var d := (p - jc) / (68.0 * U)
			if d.length() < 0.16:
				return Vector2.ZERO
			return d.limit_length(1.0)
	return Vector2.ZERO


func _touch_fire() -> bool:
	var fc := _fire_center()
	for k in touches:
		var p: Vector2 = touches[k]
		if p.distance_to(fc) < 66.0 * U:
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
					if _ast_world(a).distance_to(b["w"]) < _asteroid_world_radius():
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
		State.SETTINGS:
			_draw_settings()
		State.CREDITS:
			_draw_credits()
		State.EXIT:
			_draw_exit()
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
	for star_index in stars.size():
		if reduced_effects and star_index % 2 == 1:
			continue
		var s: Vector3 = stars[star_index]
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
	_txt_px(text, pos, size * U, col, align, outline * U)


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
		var focused := i == selected_button_index
		var sb: StyleBoxFlat = sb_btn
		if hover or focused:
			sb = sb_btn_hover
		elif b["id"] == "start":
			sb = sb_primary
		draw_style_box(sb, r)
		_txt(b["text"], r.get_center(), 28.0, Color(1, 1, 1), 1, 3.0)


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
	if _is_wide():
		for a in menu_asts:
			var pp: Vector2 = a["p"]
			var c := Vector2(S.x * pp.x, S.y * pp.y) + Vector2(sin(t * 0.4 + float(a["ph"])) * 20.0, cos(t * 0.3 + float(a["ph"])) * 14.0) * K
			_draw_asteroid(c, float(a["r"]) * K, a)
	var cx := S.x * 0.5
	var signature_center := Vector2(cx, S.y * 0.275)
	draw_arc(signature_center, 68.0 * U, t * 0.08, t * 0.08 + TAU * 0.86, 72, Color(0.3, 0.82, 1.0, 0.22), 1.5 * U, true)
	draw_arc(signature_center, 82.0 * U, -t * 0.05, -t * 0.05 + TAU * 0.72, 72, Color(0.92, 0.61, 0.3, 0.18), 1.0 * U, true)
	_txt(_tr("MISSÃO DE TREINO", "TRAINING MISSION"), Vector2(cx, S.y * 0.13), 21.0, Color(0.48, 0.9, 1.0), 1, 3.0)
	if not _is_wide():
		_txt(_tr("TABUADA", "SPACE"), Vector2(cx, S.y * 0.23), 55.0, Color(0.96, 0.98, 1.0), 1, 8.0)
		_txt(_tr("ESPACIAL", "TABLES"), Vector2(cx, S.y * 0.30), 50.0, Color(0.58, 0.88, 1.0), 1, 7.0)
		_txt(_tr("Resolva. Mire. Dispare.", "Solve. Aim. Fire."), Vector2(cx, S.y * 0.365), 19.0, Color(0.8, 0.9, 1.0), 1, 3.0)
	else:
		_txt(_tr("TABUADA ESPACIAL", "SPACE TABLES"), Vector2(cx, S.y * 0.265), 76.0, Color(0.96, 0.98, 1.0), 1, 10.0)
		_txt(_tr("Resolva a multiplicação. Proteja sua nave.", "Solve the equation. Protect your ship."), Vector2(cx, S.y * 0.38), 26.0, Color(0.8, 0.9, 1.0), 1, 4.0)
	if best_score > 0:
		_txt(_tr("RECORDE  %d", "BEST  %d") % best_score, Vector2(cx, S.y * (0.445 if _is_wide() else 0.41)), 20.0, Color(1.0, 0.8, 0.42), 1, 3.0)
	if has_saved_run:
		_txt(_tr("MISSÃO SALVA · NÍVEL %d", "SAVED RUN · LEVEL %d") % _level(), Vector2(cx, S.y * (0.475 if _is_wide() else 0.435)), 17.0, Color(0.56, 0.88, 1.0), 1, 2.0)
	_txt(_tr("WASD / SETAS · ESPAÇO · P PAUSA", "WASD / ARROWS · SPACE · P PAUSE"), Vector2(cx, S.y - 24.0 * U), 15.0, Color(0.62, 0.76, 0.9), 1, 2.0)


func _draw_howto() -> void:
	var cx := S.x * 0.5
	var panel_width := minf(1040.0 * U, S.x - 32.0 * U)
	var pr := Rect2(cx - panel_width * 0.5, 24.0 * U, panel_width, S.y - 184.0 * U)
	draw_style_box(sb_panel, pr)
	_txt(_tr("CONTROLES E MISSÃO", "CONTROLS AND MISSION") if _is_wide() else _tr("CONTROLES", "CONTROLS"), Vector2(cx, pr.position.y + 50.0 * U), 34.0 if _is_wide() else 30.0, Color(0.5, 0.95, 1.0), 1, 4.0)
	var desktop_lines: Array = [
		_tr("Resolva a multiplicação no topo da tela.", "Solve the multiplication at the top."),
		_tr("Mova com WASD, setas ou joystick virtual.", "Move with WASD, arrows, or the virtual stick."),
		_tr("Espaço / FOGO dispara. Mire na resposta certa.", "Space / FIRE shoots. Aim for the right answer."),
		_tr("Erro ou impacto custa uma vida.", "A wrong shot or impact costs one life."),
		_tr("Complete 5 níveis (25 perguntas) para vencer.", "Clear 5 levels (25 questions) to win."),
		_tr("P pausa · M alterna o som · Esc volta", "P pauses · M toggles sound · Esc goes back"),
	]
	var compact_lines: Array = [
		_tr("Resolva a conta no topo.", "Solve the equation above."),
		_tr("Mova: WASD, setas ou joystick.", "Move: WASD, arrows, or joystick."),
		_tr("Espaço / FOGO mira e dispara.", "Space / FIRE aims and shoots."),
		_tr("Erro ou impacto custa uma vida.", "A miss or impact costs one life."),
		_tr("5 níveis · 25 perguntas.", "5 levels · 25 questions."),
		_tr("P pausa · M som · Esc volta.", "P pause · M sound · Esc back."),
	]
	var lines: Array = desktop_lines if _is_wide() else compact_lines
	var line_size := 21.0 * U if _is_wide() else 16.0 * U
	var y := pr.position.y + 112.0 * U
	for i in lines.size():
		var point := Vector2(pr.position.x + 34.0 * U, y)
		draw_circle(point, 4.0 * U, Color(0.42, 0.88, 1.0))
		_txt_px(lines[i], Vector2(pr.position.x + 54.0 * U, y), line_size, Color(0.92, 0.97, 1.0), 0, 1.5 * U)
		y += line_size * 2.0


func _draw_settings() -> void:
	var cx := S.x * 0.5
	var panel := Rect2(16.0 * U, 18.0 * U, S.x - 32.0 * U, S.y - 36.0 * U)
	draw_style_box(sb_panel, panel)
	_txt(_tr("CONFIGURAÇÕES", "SETTINGS"), Vector2(cx, S.y * 0.17), 40.0, Color(0.55, 0.92, 1.0), 1, 5.0)
	var labels := [_tr("MÚSICA", "MUSIC"), _tr("EFEITOS SONOROS", "SOUND EFFECTS")]
	var values := [music_volume, sfx_volume]
	for index in 2:
		var slider := _audio_slider_rect(index)
		var label_y := slider.position.y - 14.0 * U
		_txt(labels[index], Vector2(cx, label_y), 17.0, Color(0.8, 0.9, 1.0), 1, 2.0)
		draw_rect(slider, Color(0.02, 0.05, 0.14, 0.92), true)
		draw_rect(Rect2(slider.position, Vector2(slider.size.x * values[index], slider.size.y)), Color(0.25, 0.78, 1.0), true)
		draw_arc(Vector2(slider.position.x + slider.size.x * values[index], slider.get_center().y), 8.0 * U, 0.0, TAU, 24, Color(0.94, 0.98, 1.0), 2.5 * U, true)
		_txt("%d%%" % roundi(values[index] * 100.0), Vector2(slider.end.x - 8.0 * U, label_y), 15.0, Color(0.75, 0.9, 1.0), 2, 1.5)
	_txt(_tr("Arraste os controles para ajustar o volume.", "Drag the sliders to adjust volume."), Vector2(cx, S.y * 0.52), 16.0, Color(0.6, 0.76, 0.9), 1, 1.5)


func _draw_credits() -> void:
	var cx := S.x * 0.5
	_txt(_tr("CRÉDITOS", "CREDITS"), Vector2(cx, S.y * 0.28), 54.0 if _is_wide() else 38.0, Color(0.55, 0.92, 1.0), 1, 6.0)
	_txt(_tr("MISSÃO TABUADA ESPACIAL", "SPACE TABLES MISSION"), Vector2(cx, S.y * 0.43), 34.0 if _is_wide() else 25.0, Color(0.96, 0.98, 1.0), 1, 4.0)
	_txt(_tr("Uma aventura de matemática feita para jogar.", "A math adventure made to be played."), Vector2(cx, S.y * 0.53), 23.0 if _is_wide() else 17.0, Color(0.76, 0.87, 0.98), 1, 3.0)
	_txt(_tr("Arte procedural · áudio sintetizado · Godot 4", "Procedural art · synthesized audio · Godot 4"), Vector2(cx, S.y * 0.61), 18.0 if _is_wide() else 14.0, Color(0.58, 0.76, 0.91), 1, 2.0)


func _draw_exit() -> void:
	var cx := S.x * 0.5
	_txt(_tr("MISSÃO CONCLUÍDA", "MISSION COMPLETE"), Vector2(cx, S.y * 0.38), 50.0 if _is_wide() else 34.0, Color(0.55, 0.92, 1.0), 1, 6.0)
	_txt(_tr("Você pode fechar esta aba com segurança.", "You can safely close this browser tab."), Vector2(cx, S.y * 0.5), 24.0 if _is_wide() else 17.0, Color(0.82, 0.91, 1.0), 1, 3.0)


func _draw_play() -> void:
	# --- asteroides ---
	var locked := -1
	if phase == Phase.ACTIVE:
		for i in asteroids.size():
			if _ast_world(asteroids[i]).distance_to(cam) < _asteroid_world_radius() * 0.95:
				locked = i
	for i in asteroids.size():
		var a: Dictionary = asteroids[i]
		var ad: float = ast_d + float(a["off"])
		var c := _proj(_ast_world(a), ad)
		_draw_asteroid(c, _asteroid_world_radius() * K / ad, a, 1.0 if i == locked else 0.0)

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

	if not is_halted and banner_timer > 0.0 and banner_text != "":
		var al := clampf(banner_timer * 2.0, 0.0, 1.0)
		var banner_size := 96.0 if _is_wide() else 54.0
		var banner_gap := 78.0 if _is_wide() else 48.0
		var subtitle_size := 34.0 if _is_wide() else 22.0
		_txt(banner_text, Vector2(S.x * 0.5, S.y * 0.42), banner_size, Color(1.0, 0.9, 0.4, al), 1, 8.0)
		_txt(banner_sub, Vector2(S.x * 0.5, S.y * 0.42 + banner_gap * U), subtitle_size, Color(0.8, 0.95, 1.0, al), 1, 4.0)

	if is_halted:
		draw_rect(Rect2(0, 0, S.x, S.y), Color(0.005, 0.02, 0.06, 0.72))
		_txt(_tr("PAUSADO", "PAUSED"), Vector2(S.x * 0.5, S.y * 0.43), 64.0, Color(0.96, 0.98, 1.0), 1, 8.0)
		_txt(_tr("Sua missão está salva neste dispositivo.", "Your mission is saved on this device."), Vector2(S.x * 0.5, S.y * 0.49), 20.0, Color(0.68, 0.84, 0.96), 1, 2.0)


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
	var compact := not _is_wide()
	var prog := _tr("Pergunta %d", "Question %d") % (answered + 1)
	if not endless:
		prog += " / %d" % (QUESTIONS_PER_LEVEL * LEVELS_IN_MISSION)
	if compact:
		var compact_panel := Rect2(10.0 * U, 8.0 * U, S.x - 20.0 * U, 54.0 * U)
		draw_style_box(sb_panel, compact_panel)
		_txt(_tr("PONTOS", "SCORE"), Vector2(compact_panel.position.x + 12.0 * U, compact_panel.position.y + 16.0 * U), 14.0, Color(0.5, 0.95, 1.0), 0, 2.0)
		_txt("%06d" % score, Vector2(compact_panel.position.x + 12.0 * U, compact_panel.position.y + 42.0 * U), 26.0, Color(1, 1, 1), 0, 3.0)
		_txt(_tr("NÍVEL %d", "LEVEL %d") % _level(), Vector2(compact_panel.position.x + 126.0 * U, compact_panel.position.y + 18.0 * U), 15.0, Color(0.85, 0.95, 1.0), 0, 2.0)
		_txt(prog, Vector2(compact_panel.position.x + 126.0 * U, compact_panel.position.y + 42.0 * U), 14.0, Color(0.75, 0.87, 0.98), 0, 2.0)
		for j in START_LIVES:
			var hc := Vector2(S.x - 88.0 * U - float(START_LIVES - 1 - j) * 22.0 * U, compact_panel.position.y + 18.0 * U)
			var pts := _heart_pts(hc, 12.0 * U)
			if j < lives:
				draw_colored_polygon(pts, Color(1.0, 0.25, 0.4))
			else:
				var closed := pts.duplicate()
				closed.append(pts[0])
				draw_polyline(closed, Color(0.6, 0.35, 0.45, 0.8), 1.5 * U, true)
		var compact_question := Rect2(10.0 * U, 70.0 * U, S.x - 20.0 * U, 54.0 * U)
		draw_style_box(sb_panel, compact_question)
		_txt(question_text, compact_question.get_center(), 30.0, Color(1, 1, 1), 1, 4.0)
		var compact_bar := Rect2(compact_question.position.x, compact_question.end.y + 7.0 * U, compact_question.size.x, 6.0 * U)
		draw_rect(compact_bar, Color(0.05, 0.1, 0.2, 0.8))
		if phase == Phase.ACTIVE:
			var bar_color := Color(0.3, 1.0, 0.6).lerp(Color(1.0, 0.3, 0.25), frac)
			draw_rect(Rect2(compact_bar.position, Vector2(compact_bar.size.x * (1.0 - frac), compact_bar.size.y)), bar_color)
		if feedback_text != "":
			var compact_feedback_color := Color(0.5, 1.0, 0.7) if feedback_good else Color(1.0, 0.5, 0.45)
			_txt(feedback_text, Vector2(cx, compact_bar.end.y + 25.0 * U), 19.0, compact_feedback_color, 1, 2.0)
		if streak >= 2:
			_txt(_tr("SEQUÊNCIA x%d", "STREAK x%d") % streak, Vector2(cx, compact_bar.end.y + 52.0 * U), 15.0, Color(1.0, 0.8, 0.42), 1, 2.0)
		return

	var hp := Rect2(16.0 * U, 16.0 * U, 250.0 * U, 118.0 * U)
	draw_style_box(sb_panel, hp)
	_txt(_tr("PONTOS", "SCORE"), Vector2(hp.position.x + 16.0 * U, hp.position.y + 22.0 * U), 18.0, Color(0.5, 0.95, 1.0), 0, 3.0)
	_txt("%06d" % score, Vector2(hp.position.x + 16.0 * U, hp.position.y + 56.0 * U), 40.0, Color(1, 1, 1), 0, 5.0)
	_txt(_tr("NÍVEL %d   %s", "LEVEL %d   %s") % [_level(), prog], Vector2(hp.position.x + 16.0 * U, hp.position.y + 90.0 * U), 18.0, Color(0.85, 0.95, 1.0), 0, 3.0)
	if streak >= 2:
		_txt(_tr("SEQUÊNCIA x%d", "STREAK x%d") % streak, Vector2(hp.position.x + 16.0 * U, hp.position.y + 150.0 * U), 20.0, Color(1.0, 0.85, 0.3), 0, 4.0)
	var pw := minf(640.0 * U, S.x - 300.0 * U)
	var pr := Rect2(cx - pw * 0.5, 16.0 * U, pw, 92.0 * U)
	draw_style_box(sb_panel, pr)
	_txt(question_text, pr.get_center(), 45.0, Color(1, 1, 1), 1, 5.0)
	var br := Rect2(cx - pw * 0.5, pr.end.y + 10.0 * U, pw, 9.0 * U)
	draw_rect(br, Color(0.05, 0.1, 0.2, 0.8))
	if phase == Phase.ACTIVE:
		var col := Color(0.3, 1.0, 0.6).lerp(Color(1.0, 0.3, 0.25), frac)
		draw_rect(Rect2(br.position, Vector2(br.size.x * (1.0 - frac), br.size.y)), col)
	if feedback_text != "":
		var fc := Color(0.5, 1.0, 0.7) if feedback_good else Color(1.0, 0.5, 0.45)
		_txt(feedback_text, Vector2(cx, br.end.y + 42.0 * U), 34.0, fc, 1, 5.0)
	for j in START_LIVES:
		var hc := Vector2(S.x - 82.0 * U - float(START_LIVES - 1 - j) * 40.0 * U, 42.0 * U)
		var pts := _heart_pts(hc, 20.0 * U)
		if j < lives:
			draw_colored_polygon(pts, Color(1.0, 0.25, 0.4))
		else:
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, Color(0.6, 0.35, 0.45, 0.8), 2.0 * U, true)


func _draw_touch_controls() -> void:
	if not touch_mode and not OS.has_feature("mobile") and _is_wide():
		return
	var fc := _fire_center()
	var pressed := _touch_fire() or Input.is_key_pressed(KEY_SPACE)
	draw_circle(fc, 58.0 * U, Color(1.0, 0.3, 0.25, 0.42 if pressed else 0.22))
	draw_arc(fc, 58.0 * U, 0.0, TAU, 40, Color(1.0, 0.6, 0.5, 0.82), 2.5 * U, true)
	_txt(_tr("FOGO", "FIRE"), fc, 19.0, Color(1, 1, 1, 0.95), 1, 3.0)
	var jc := _joy_center()
	draw_circle(jc, 78.0 * U, Color(0.3, 0.8, 1.0, 0.12))
	draw_arc(jc, 78.0 * U, 0.0, TAU, 40, Color(0.5, 0.95, 1.0, 0.68), 2.5 * U, true)
	draw_circle(jc + _touch_dir() * 44.0 * U, 28.0 * U, Color(0.6, 0.95, 1.0, 0.66))


func _draw_end(win: bool) -> void:
	var cx := S.x * 0.5
	if win:
		_txt(_tr("MISSÃO CONCLUÍDA!", "MISSION COMPLETE!"), Vector2(cx, S.y * 0.12), 58.0 if _is_wide() else 36.0, Color(1.0, 0.82, 0.4), 1, 8.0)
		for i in 3:
			var col := Color(1.0, 0.85, 0.25) if i < lives else Color(0.35, 0.35, 0.45, 0.7)
			draw_colored_polygon(_star_pts(Vector2(cx + float(i - 1) * 110.0 * K, S.y * 0.27), 46.0 * K), col)
	else:
		_txt(_tr("FIM DE JOGO", "GAME OVER"), Vector2(cx, S.y * 0.16), 68.0 if _is_wide() else 46.0, Color(1.0, 0.4, 0.4), 1, 9.0)
	var acc := int(round(correct_count * 100.0 / maxf(1.0, float(answered))))
	var y := S.y * (0.39 if win else 0.33)
	_txt(_tr("Pontuação: %d", "Score: %d") % score, Vector2(cx, y), 38.0 if _is_wide() else 28.0, Color(1, 1, 1), 1, 5.0)
	_txt(_tr("Acertos: %d de %d  (%d%%)", "Correct: %d of %d  (%d%%)") % [correct_count, answered, acc], Vector2(cx, y + 50.0 * U), 23.0 if _is_wide() else 18.0, Color(0.8, 0.95, 1.0), 1, 4.0)
	if new_record:
		_txt(_tr("NOVO RECORDE!", "NEW RECORD!"), Vector2(cx, y + 92.0 * U), 25.0 if _is_wide() else 18.0, Color(1.0, 0.82, 0.4), 1, 4.0)
	else:
		_txt(_tr("Recorde: %d", "Best: %d") % best_score, Vector2(cx, y + 92.0 * U), 22.0 if _is_wide() else 17.0, Color(1.0, 0.82, 0.4), 1, 3.0)
	if not win:
		_txt(_tr("Quase lá! Tente novamente.", "Almost there. Try again."), Vector2(cx, y + 134.0 * U), 21.0 if _is_wide() else 16.0, Color(0.7, 0.9, 1.0), 1, 3.0)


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
