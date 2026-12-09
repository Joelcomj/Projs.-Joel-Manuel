extends Node2D
## MISSÃO TABUADA ESPACIAL — jogo educativo (Godot 4)  |  versão cinematográfica
## Cena: um único Node2D (main.tscn) com este script. O ambiente 3D está em env.gd.
## Sem imagens nem áudio externos: tudo é gerado por código.

enum State { LOADING, MENU, LEVELS, SETTINGS, CREDITS, HOWTO, PLAYING, GAMEOVER, WIN }
enum Phase { ACTIVE, FEEDBACK }

# ---------------------------------------------------------------
# CONFIGURAÇÃO DO JOGO (ajuste aqui)
# ---------------------------------------------------------------
const AUTHOR := "Joel"
const START_LIVES := 3
const POINTS_PER_HIT := 100
const QUESTIONS_PER_LEVEL := 5
const LEVELS_IN_MISSION := 5
const MAX_FACTOR := [5, 7, 9, 11, 12]
const MIN_FACTOR := 2
const SPEED_BASE := 0.11
const SPEED_PER_QUESTION := 0.008
const SPEED_MAX := 0.34
const D_FAR := 2.4
const D_NEAR := 0.9
const AST_RADIUS := 86.0
const WORLD_X := 480.0
const WORLD_Y := 190.0
const CAM_X := 500.0
const CAM_Y := 220.0
const SAVE_PATH := "user://tabuada_save.cfg"

# ---------------------------------------------------------------
# TEXTOS (PT / EN)
# ---------------------------------------------------------------
const I18N := {
	"mission": ["MISSÃO", "MISSION"],
	"title": ["TABUADA ESPACIAL", "SPACE TIMES TABLES"],
	"tagline": ["Destrua o asteroide com a resposta certa!", "Destroy the asteroid with the right answer!"],
	"play": ["JOGAR", "PLAY"], "continue": ["CONTINUAR", "CONTINUE"], "levels": ["NÍVEIS", "LEVELS"],
	"settings": ["DEFINIÇÕES", "SETTINGS"], "credits": ["CRÉDITOS", "CREDITS"], "howto": ["COMO JOGAR", "HOW TO PLAY"],
	"quit": ["SAIR", "QUIT"], "back": ["VOLTAR", "BACK"], "resume": ["RETOMAR", "RESUME"],
	"to_menu": ["MENU INICIAL", "MAIN MENU"], "again": ["JOGAR NOVAMENTE", "PLAY AGAIN"],
	"start": ["INICIAR MISSÃO", "START MISSION"], "endless": ["CONTINUAR (MODO INFINITO)", "CONTINUE (ENDLESS MODE)"],
	"sel_level": ["ESCOLHER NÍVEL", "SELECT LEVEL"], "locked": ["BLOQUEADO", "LOCKED"], "table_card": ["Tabuada até ×%d", "Table up to ×%d"],
	"tab_gfx": ["GRÁFICOS", "GRAPHICS"], "tab_audio": ["ÁUDIO", "AUDIO"], "tab_keys": ["TECLADO", "KEYBOARD"],
	"tab_touch": ["TOQUE", "TOUCH"], "tab_lang": ["IDIOMA", "LANGUAGE"],
	"quality": ["Qualidade gráfica", "Graphics quality"], "q_0": ["Baixa", "Low"], "q_1": ["Média", "Medium"], "q_2": ["Alta", "High"],
	"ui_scale": ["Escala da interface", "Interface scale"], "fps": ["Limite de FPS", "FPS limit"], "nolimit": ["Sem limite", "Unlimited"],
	"fullscreen": ["Ecrã inteiro", "Fullscreen"], "show_fps": ["Mostrar FPS", "Show FPS"], "shake": ["Tremor do ecrã", "Screen shake"],
	"vol_master": ["Volume geral", "Master volume"], "vol_sfx": ["Efeitos sonoros", "Sound effects"], "vol_music": ["Música", "Music"],
	"bind_left": ["Esquerda", "Left"], "bind_right": ["Direita", "Right"], "bind_up": ["Cima", "Up"], "bind_down": ["Baixo", "Down"],
	"bind_fire": ["Disparar", "Fire"], "bind_pause": ["Pausa", "Pause"], "press_key": ["Prima uma tecla…", "Press a key…"],
	"joy_side": ["Joystick", "Joystick side"], "side_left": ["Esquerda", "Left"], "side_right": ["Direita", "Right"],
	"touch_size": ["Tamanho dos controlos", "Control size"], "touch_opacity": ["Opacidade dos controlos", "Control opacity"],
	"haptic": ["Vibração", "Vibration"], "lang": ["Idioma", "Language"], "lang_pt": ["Português", "Português"], "lang_en": ["English", "English"],
	"on": ["LIGADO", "ON"], "off": ["DESLIGADO", "OFF"],
	"h_score": ["PONTOS", "SCORE"], "h_level": ["NÍVEL", "LEVEL"], "h_q": ["Pergunta", "Question"], "h_shield": ["ESCUDO", "SHIELD"],
	"h_weapon": ["ARMAS", "WEAPONS"], "h_speed": ["VELOCIDADE", "SPEED"], "h_engine": ["MOTOR", "ENGINE"], "h_impact": ["IMPACTO", "IMPACT"],
	"h_radar": ["RADAR", "RADAR"], "h_target": ["ALVO BLOQUEADO", "TARGET LOCKED"], "h_ready": ["PRONTAS", "READY"],
	"h_cool": ["A ARREFECER", "COOLING"], "warn_impact": ["ALERTA: IMPACTO IMINENTE", "WARNING: IMMINENT IMPACT"],
	"warn_shield": ["ESCUDO CRÍTICO!", "SHIELD CRITICAL!"], "fire": ["FOGO", "FIRE"], "streak": ["SEQUÊNCIA x%d!", "STREAK x%d!"],
	"q_what": ["Quanto é %d × %d ?", "What is %d × %d ?"], "prepare": ["Prepare-se!", "Get ready!"],
	"level_n": ["NÍVEL %d", "LEVEL %d"], "table_to": ["Tabuada do 2 ao %d", "Times table 2 to %d"], "endless_tag": ["Modo infinito", "Endless mode"],
	"praise": ["Correto!|Isso mesmo!|Perfeito!|Boa!|Excelente!", "Correct!|Well done!|Perfect!|Nice!|Excellent!"],
	"oops": ["Ops! %s", "Oops! %s"], "timeout": ["Tempo esgotado! %s", "Time's up! %s"],
	"go_title": ["FIM DE JOGO", "GAME OVER"], "win_title": ["MISSÃO CONCLUÍDA!", "MISSION COMPLETE!"],
	"r_score": ["Pontuação: %d", "Score: %d"], "r_hits": ["Acertos: %d de %d  (%d%%)", "Correct: %d of %d  (%d%%)"],
	"r_best": ["Recorde: %d", "Best: %d"], "r_new": ["NOVO RECORDE!", "NEW RECORD!"],
	"go_hint": ["Quase lá! Treine mais um pouco e tente de novo.", "So close! Practice a little more and try again."],
	"pause": ["PAUSA", "PAUSED"], "loading": ["A CARREGAR…", "LOADING…"],
	"tip1": ["Dica: 6 × 7 = 42. Treine as contas mais difíceis!", "Tip: 6 × 7 = 42. Practice the tricky ones!"],
	"tip2": ["Dica: a mira fica âmbar quando está sobre um asteroide.", "Tip: the crosshair turns amber over an asteroid."],
	"tip3": ["Dica: leia os números cedo, os asteroides aceleram.", "Tip: read the numbers early, asteroids speed up."],
	"hint_move": ["Mova a nave para alinhar a mira com o asteroide certo", "Move the ship to line the crosshair up with the right asteroid"],
	"hint_fire_kb": ["Prima ESPAÇO para disparar", "Press SPACE to fire"], "hint_fire_touch": ["Toque em FOGO para disparar", "Tap FIRE to shoot"],
	"hint_joy": ["Arraste o dedo no lado do joystick para mover", "Drag on the joystick side to move"],
	"how_title": ["COMO JOGAR", "HOW TO PLAY"],
	"how1": ["Leia a pergunta no topo. Ex.: Quanto é 7 × 8 ?", "Read the question at the top. E.g.: What is 7 × 8 ?"],
	"how2": ["Mova a nave: SETAS ou WASD (no telemóvel, arraste no joystick).", "Move the ship: ARROWS or WASD (on mobile, drag the joystick)."],
	"how3": ["Dispare (ESPAÇO ou botão FOGO) só no asteroide com a resposta CERTA.", "Fire (SPACE or FIRE button) only at the asteroid with the RIGHT answer."],
	"how4": ["Acertou: +100 pontos!   Errou ou deixou passar: -1 escudo.", "Correct: +100 points!   Wrong or missed: -1 shield."],
	"how5": ["Tens 3 escudos. A cada pergunta os asteroides ficam mais rápidos.", "You have 3 shields. Asteroids get faster with every question."],
	"how6": ["Completa 5 níveis (25 perguntas) para vencer!   P = pausa   M = som", "Clear 5 levels (25 questions) to win!   P = pause   M = sound"],
	"cr_made": ["Desenvolvido com Godot Engine 4", "Built with Godot Engine 4"],
	"cr_edu": ["Conteúdo educativo: tabuada de multiplicação (2 a 12)", "Educational content: multiplication tables (2 to 12)"],
	"cr_art": ["Gráficos, sons e música gerados por código", "Graphics, sounds and music generated by code"],
	"cr_thanks": ["Obrigado por jogar!", "Thanks for playing!"], "cr_by": ["Criado por", "Created by"],
}

# ---------------------------------------------------------------
# ESTADO
# ---------------------------------------------------------------
var cfg := {
	"quality": 1, "ui_scale": 1.0, "fps": 60, "fullscreen": false, "show_fps": false, "shake": true,
	"vol_master": 0.9, "vol_sfx": 0.8, "vol_music": 0.5, "lang": "pt",
	"joy_side": "left", "touch_size": 1.0, "touch_opacity": 0.75, "haptic": true, "tutorial_done": false,
}
var binds := {
	"bind_left": [KEY_LEFT, KEY_A], "bind_right": [KEY_RIGHT, KEY_D], "bind_up": [KEY_UP, KEY_W],
	"bind_down": [KEY_DOWN, KEY_S], "bind_fire": [KEY_SPACE, KEY_NONE], "bind_pause": [KEY_P, KEY_ESCAPE],
}
var is_mobile := false
var lang_idx := 0

var state: int = State.LOADING
var phase: int = Phase.ACTIVE
var state_time := 0.0
var S := Vector2(1280, 720)
var K := 1.0
var U := 1.0
var mg := Vector4.ZERO   # margens seguras: esquerda, topo, direita, base
var t := 0.0
var font: Font = ThemeDB.fallback_font

var score := 0
var lives := START_LIVES
var answered := 0
var correct_count := 0
var streak := 0
var lost_in_level := 0
var best_score := 0
var new_record := false
var endless := false
var is_halted := false
var unlocked := 1
var level_stars: Array = [0, 0, 0, 0, 0]
var cp_level := 1
var cp_score := 0
var has_progress := false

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
var shake := 0.0
var flash := 0.0
var flash_color := Color.WHITE
var toasts: Array = []
var env_travel := 0.6
var hint_moved := false
var hint_fired := false

# entrada
var touches := {}
var touch_mode := false
var mouse_pos := Vector2(-1000, -1000)
var joy_id := -99
var joy_origin := Vector2.ZERO
var fire_ids := {}
var rebinding := ""
var drag_id := ""
var kb_focus := false
var focus_idx := 0

# interface
var widgets: Array = []
var anim := {}
var settings_tab := "gfx"
var settings_from_pause := false
var fade := 0.0
var fade_dir := 0
var pending_action := Callable()
var load_min_time := 0.0
var music_ready := false
var last_build_key := ""

var env: Node2D
var fx: Node2D
var sb_btn: StyleBoxFlat
var sb_btn_hover: StyleBoxFlat
var sb_primary: StyleBoxFlat
var sb_panel: StyleBoxFlat
var sb_glass: StyleBoxFlat
var sfx := {}
var players: Array = []
var player_idx := 0
var music_player: AudioStreamPlayer
var menu_asts: Array = []
var rock_colors := [
	Color(0.38, 0.31, 0.36), Color(0.31, 0.34, 0.44),
	Color(0.42, 0.34, 0.27), Color(0.30, 0.38, 0.36),
]


# ---------------------------------------------------------------
# INICIALIZAÇÃO
# ---------------------------------------------------------------
func _ready() -> void:
	randomize()
	is_mobile = OS.has_feature("mobile")
	touch_mode = is_mobile or DisplayServer.is_touchscreen_available()
	if is_mobile:
		cfg["quality"] = 1
	get_tree().set_auto_accept_quit(false)
	_load_all()
	env = load("res://env.gd").new()
	env.low_res = is_mobile
	env.quality = int(cfg["quality"])
	add_child(env)
	fx = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = mat
	add_child(fx)
	fx.draw.connect(_draw_fx)
	_update_size()
	get_viewport().size_changed.connect(_update_size)
	_make_styles()
	_init_menu_asteroids()
	_init_audio()
	_apply_cfg()
	state = State.LOADING


func _update_size() -> void:
	S = get_viewport_rect().size
	K = minf(S.x / 1280.0, S.y / 720.0)
	U = K * float(cfg["ui_scale"])
	mg = Vector4.ZERO
	if is_mobile:
		var win := Vector2(DisplayServer.window_get_size())
		var sa := DisplayServer.get_display_safe_area()
		var scr := Vector2(DisplayServer.screen_get_size())
		if win.x > 0.0 and scr.x > 0.0:
			var f := S.x / win.x
			mg = Vector4(maxf(0.0, float(sa.position.x)) * f, maxf(0.0, float(sa.position.y)) * f,
				maxf(0.0, scr.x - float(sa.end.x)) * f, maxf(0.0, scr.y - float(sa.end.y)) * f)
	if env != null:
		env.S = S
		env.K = K


func T(key: String) -> String:
	var e: Array = I18N.get(key, [key, key])
	return e[0] if cfg["lang"] == "pt" else e[1]


func _make_styles() -> void:
	sb_btn = _sb(Color(0.04, 0.14, 0.27, 0.80), Color(0.35, 0.85, 1.0, 0.85), 2)
	sb_btn_hover = _sb(Color(0.08, 0.30, 0.50, 0.92), Color(0.8, 1.0, 1.0), 3)
	sb_primary = _sb(Color(0.04, 0.28, 0.20, 0.88), Color(0.45, 1.0, 0.65), 3)
	sb_panel = _sb(Color(0.02, 0.05, 0.14, 0.82), Color(0.30, 0.75, 1.0, 0.8), 2)
	sb_glass = _sb(Color(0.02, 0.06, 0.14, 0.74), Color(0.30, 0.85, 1.0, 0.45), 1)


func _sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(14)
	s.shadow_color = Color(border, 0.25)
	s.shadow_size = 8
	return s


func _init_menu_asteroids() -> void:
	var vals := [56, 42, 72, 81]
	var pos := [Vector2(0.09, 0.66), Vector2(0.92, 0.62), Vector2(0.22, 0.88), Vector2(0.80, 0.90)]
	var rad := [58.0, 66.0, 44.0, 52.0]
	for i in 4:
		var a := {"val": vals[i], "p": pos[i], "r": rad[i], "ph": randf() * TAU, "rot": randf() * TAU, "spin": randf_range(-0.5, 0.5)}
		_look(a)
		menu_asts.append(a)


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


# ---------------------------------------------------------------
# GUARDAR / CARREGAR / APLICAR DEFINIÇÕES
# ---------------------------------------------------------------
func _load_all() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	for k in cfg.keys():
		cfg[k] = cf.get_value("settings", k, cfg[k])
	for k in binds.keys():
		var v: Array = cf.get_value("binds", k, binds[k])
		if v.size() == 2:
			binds[k] = v
	best_score = int(cf.get_value("progress", "best", 0))
	unlocked = int(cf.get_value("progress", "unlocked", 1))
	level_stars = cf.get_value("progress", "stars", level_stars)
	cp_level = int(cf.get_value("progress", "cp_level", 1))
	cp_score = int(cf.get_value("progress", "cp_score", 0))
	has_progress = bool(cf.get_value("progress", "has_progress", false))


func _save_all() -> void:
	var cf := ConfigFile.new()
	for k in cfg.keys():
		cf.set_value("settings", k, cfg[k])
	for k in binds.keys():
		cf.set_value("binds", k, binds[k])
	cf.set_value("progress", "best", best_score)
	cf.set_value("progress", "unlocked", unlocked)
	cf.set_value("progress", "stars", level_stars)
	cf.set_value("progress", "cp_level", cp_level)
	cf.set_value("progress", "cp_score", cp_score)
	cf.set_value("progress", "has_progress", has_progress)
	cf.save(SAVE_PATH)


func _apply_cfg() -> void:
	U = K * float(cfg["ui_scale"])
	Engine.max_fps = int(cfg["fps"])
	if env != null:
		if env.quality != int(cfg["quality"]):
			env.apply_quality(int(cfg["quality"]))
	if not is_mobile and not OS.has_feature("web"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if cfg["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(cfg["vol_master"]))))
	if music_player != null:
		music_player.volume_db = linear_to_db(maxf(0.0001, float(cfg["vol_music"]) * 0.6))


# ---------------------------------------------------------------
# ÁUDIO (efeitos e música gerados por código)
# ---------------------------------------------------------------
func _init_audio() -> void:
	sfx = {
		"shoot": _tone(980.0, 260.0, 0.14, 0.28, 0.0, 1),
		"good": _tone(520.0, 1180.0, 0.24, 0.35),
		"bad": _tone(260.0, 70.0, 0.40, 0.40, 0.45, 1),
		"boom": _tone(260.0, 40.0, 0.45, 0.50, 0.85),
		"level": _tone(400.0, 1300.0, 0.45, 0.30),
		"click": _tone(900.0, 1300.0, 0.05, 0.25),
		"warn": _tone(700.0, 520.0, 0.18, 0.25, 0.0, 1),
	}
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)


func _tone(f0: float, f1: float, dur: float, vol: float = 0.4, noise: float = 0.0, wave: int = 0) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		ph += TAU * lerpf(f0, f1, k) / float(rate)
		var s := sin(ph)
		if wave == 1:
			s = signf(s) * 0.6
		s = s * (1.0 - noise) + randf_range(-1.0, 1.0) * noise
		var env_v := (1.0 - k) * minf(1.0, k * 30.0)
		data.encode_s16(i * 2, int(clampf(s * env_v * vol, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


func _make_music() -> AudioStreamWAV:
	var rate := 11025
	var n := int(rate * 8.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	var chords := [[110.0, 220.0, 261.63, 329.63], [87.31, 174.61, 220.0, 261.63], [130.81, 261.63, 329.63, 392.0], [98.0, 196.0, 246.94, 293.66]]
	for i in n:
		var tt := float(i) / float(rate)
		var lt := fmod(tt, 2.0)
		var e := minf(1.0, lt / 0.7) * minf(1.0, (2.0 - lt) / 0.7)
		var ch: Array = chords[int(tt / 2.0) % 4]
		var s := 0.0
		for f in ch:
			s += sin(TAU * float(f) * tt)
		s *= e * (0.85 + 0.15 * sin(TAU * 0.25 * tt)) * 0.1
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


func _play(sfx_name: String) -> void:
	if not sfx.has(sfx_name):
		return
	var p: AudioStreamPlayer = players[player_idx]
	player_idx = (player_idx + 1) % players.size()
	p.stream = sfx[sfx_name]
	p.volume_db = linear_to_db(maxf(0.0001, float(cfg["vol_sfx"]) * 0.7))
	p.play()


func _haptic(ms: int) -> void:
	if is_mobile and cfg["haptic"]:
		Input.vibrate_handheld(ms)


# ---------------------------------------------------------------
# TRANSIÇÕES E FLUXO DE ECRÃS
# ---------------------------------------------------------------
func _transition(action: Callable) -> void:
	if fade_dir != 0:
		return
	pending_action = action
	fade_dir = 1


func _goto(st: int) -> void:
	_transition(func(): _set_state(st))


func _set_state(st: int) -> void:
	state = st
	state_time = 0.0
	is_halted = false
	focus_idx = 0
	if st == State.SETTINGS:
		settings_tab = "gfx"


func _start_game(level: int, carry: int) -> void:
	score = carry
	lives = START_LIVES
	answered = (level - 1) * QUESTIONS_PER_LEVEL
	correct_count = 0
	streak = 0
	lost_in_level = 0
	new_record = false
	endless = false
	is_halted = false
	recent.clear()
	asteroids.clear()
	bolts.clear()
	particles.clear()
	rings.clear()
	floaters.clear()
	toasts.clear()
	cam = Vector2.ZERO
	cam_vel = Vector2.ZERO
	state = State.PLAYING
	state_time = 0.0
	intro_pending = false
	hint_moved = false
	hint_fired = false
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
	focus_idx = 0
	_save_all()


func _win() -> void:
	_finish_run()
	state = State.WIN
	state_time = 0.0
	focus_idx = 0
	unlocked = LEVELS_IN_MISSION
	has_progress = false
	cp_level = 1
	cp_score = 0
	_save_all()
	_play("level")


func _finish_run() -> void:
	asteroids.clear()
	if score > best_score:
		best_score = score
		new_record = true


func _start_intro() -> void:
	banner_text = T("level_n") % _level()
	banner_sub = T("table_to") % _max_factor()
	if endless:
		banner_sub += "  •  " + T("endless_tag")
	banner_timer = 1.9
	phase = Phase.FEEDBACK
	feedback_text = ""
	feedback_timer = 1.9
	question_text = T("prepare")
	asteroids.clear()
	_play("level")


# ---------------------------------------------------------------
# REGRAS / PERGUNTAS
# ---------------------------------------------------------------
func _level() -> int:
	return 1 + floori(answered / float(QUESTIONS_PER_LEVEL))


func _max_factor() -> int:
	return MAX_FACTOR[mini(_level(), MAX_FACTOR.size()) - 1]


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
		if not recent.has("%d_%d" % [mini(a, b), maxi(a, b)]):
			break
	recent.append("%d_%d" % [mini(a, b), maxi(a, b)])
	if recent.size() > 6:
		recent.pop_front()
	q_a = a
	q_b = b
	correct_answer = a * b
	question_text = T("q_what") % [a, b]
	feedback_text = ""
	var n := _ast_count()
	var opts := _make_options(a, b, n)
	opts.shuffle()
	asteroids.clear()
	for i in n:
		var ast := {
			"val": opts[i], "x": -WORLD_X + 2.0 * WORLD_X * float(i) / float(n - 1), "y": randf_range(-WORLD_Y, WORLD_Y),
			"off": randf_range(0.0, 0.16), "ph": randf() * TAU, "rot": randf() * TAU, "spin": randf_range(-0.7, 0.7), "alive": true,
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


func _toast(msg: String, col: Color) -> void:
	toasts.append({"txt": msg, "col": col, "t": 0.0})
	if toasts.size() > 3:
		toasts.pop_front()


func _resolve_hit(a: Dictionary) -> void:
	var ad: float = ast_d + float(a["off"])
	var sp := _proj(_ast_world(a), ad)
	var r_px := AST_RADIUS * K / ad
	var eq := "%d × %d = %d" % [q_a, q_b, correct_answer]
	if int(a["val"]) == correct_answer:
		score += POINTS_PER_HIT
		correct_count += 1
		streak += 1
		cfg["tutorial_done"] = true
		_explode(sp, r_px, Color(0.3, 1.0, 0.6), 60 if cfg["quality"] > 0 else 35)
		floaters.append({"p": sp, "t": 0.0, "txt": "+%d" % POINTS_PER_HIT, "col": Color(0.5, 1.0, 0.7)})
		_flash(Color(0.3, 1.0, 0.6), 0.18)
		var praise: PackedStringArray = T("praise").split("|")
		feedback_text = "%s %s" % [praise[randi() % praise.size()], eq]
		feedback_good = true
		feedback_timer = 1.0
		if streak in [3, 5, 8, 10, 15]:
			_toast(T("streak") % streak, Color(1.0, 0.85, 0.3))
		_play("good")
		_play("boom")
		_haptic(25)
	else:
		lives -= 1
		lost_in_level += 1
		streak = 0
		_explode(sp, r_px, Color(1.0, 0.35, 0.3), 45 if cfg["quality"] > 0 else 25)
		floaters.append({"p": sp, "t": 0.0, "txt": "-1", "col": Color(1.0, 0.45, 0.4)})
		shake = 16.0
		_flash(Color(1.0, 0.2, 0.2), 0.3)
		feedback_text = T("oops") % eq
		feedback_good = false
		feedback_timer = 2.3
		if lives == 1:
			_toast(T("warn_shield"), Color(1.0, 0.4, 0.35))
		_play("bad")
		_haptic(120)
	_end_round()


func _timeout() -> void:
	for a in asteroids:
		var ad: float = ast_d + float(a["off"])
		_explode(_proj(_ast_world(a), ad), AST_RADIUS * K / ad, Color(1.0, 0.45, 0.25), 16)
	lives -= 1
	lost_in_level += 1
	streak = 0
	shake = 22.0
	_flash(Color(1.0, 0.2, 0.2), 0.35)
	feedback_text = T("timeout") % ("%d × %d = %d" % [q_a, q_b, correct_answer])
	feedback_good = false
	feedback_timer = 2.3
	if lives == 1:
		_toast(T("warn_shield"), Color(1.0, 0.4, 0.35))
	_play("bad")
	_play("boom")
	_haptic(160)
	_end_round()


func _end_round() -> void:
	answered += 1
	asteroids.clear()
	phase = Phase.FEEDBACK
	if lives > 0 and answered % QUESTIONS_PER_LEVEL == 0:
		var done := answered / QUESTIONS_PER_LEVEL
		var stars := clampi(3 - lost_in_level, 1, 3)
		level_stars[done - 1] = maxi(int(level_stars[done - 1]), stars)
		lost_in_level = 0
		if done < LEVELS_IN_MISSION:
			unlocked = maxi(unlocked, done + 1)
			cp_level = done + 1
			cp_score = score
			has_progress = true
			intro_pending = true
		_save_all()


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
			"life": life, "m": life, "col": col.lerp(Color(1, 1, 1), randf() * 0.5), "size": randf_range(2.0, 6.0) * K,
		})
	rings.append({"p": p, "r": r * 0.4, "vr": 520.0 * K, "life": 0.5, "m": 0.5, "col": col, "w": 5.0 * K})
	rings.append({"p": p, "r": r * 0.2, "vr": 300.0 * K, "life": 0.7, "m": 0.7, "col": Color(1, 1, 1), "w": 2.0 * K})


# ---------------------------------------------------------------
# ENTRADA (teclado, rato e toque)
# ---------------------------------------------------------------
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_all()
		get_tree().quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back_pressed()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if state == State.PLAYING:
			is_halted = true


func _back_pressed() -> void:
	match state:
		State.PLAYING:
			is_halted = not is_halted
		State.SETTINGS:
			_do_button("back")
		State.LEVELS, State.CREDITS, State.HOWTO:
			_goto(State.MENU)
		State.MENU:
			get_tree().quit()
		State.GAMEOVER, State.WIN:
			_goto(State.MENU)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_mode = true
		if event.pressed:
			touches[event.index] = event.position
			_on_press(event.position, event.index)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			mouse_pos = event.position
			if event.pressed:
				touches[-1] = event.position
				_on_press(event.position, -1)
			else:
				_on_release(-1)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		mouse_pos = event.position
		kb_focus = false
		if touches.has(-1):
			touches[-1] = event.position
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			_on_key(event.keycode)


func _on_release(idx: int) -> void:
	touches.erase(idx)
	fire_ids.erase(idx)
	if joy_id == idx:
		joy_id = -99
	if drag_id != "" and touches.is_empty():
		drag_id = ""
		_save_all()


func _is_bound(action: String, k: int) -> bool:
	var arr: Array = binds[action]
	return arr.has(k) and k != KEY_NONE


func _key_down(action: String) -> bool:
	for k in binds[action]:
		if int(k) != KEY_NONE and Input.is_key_pressed(int(k)):
			return true
	return false


func _on_key(k: int) -> void:
	if rebinding != "":
		if k != KEY_ESCAPE:
			binds[rebinding][0] = k
			_save_all()
		rebinding = ""
		return
	if k == KEY_M:
		cfg["vol_master"] = 0.0 if float(cfg["vol_master"]) > 0.0 else 0.9
		_apply_cfg()
		return
	if state == State.PLAYING:
		if _is_bound("bind_pause", k):
			is_halted = not is_halted
			focus_idx = 0
			return
		if not is_halted:
			return
	if fade_dir != 0 or state == State.LOADING:
		return
	# navegação por teclado em menus
	kb_focus = true
	var n := widgets.size()
	if n == 0:
		return
	focus_idx = clampi(focus_idx, 0, n - 1)
	var w: Dictionary = widgets[focus_idx]
	match k:
		KEY_DOWN, KEY_S:
			focus_idx = (focus_idx + 1) % n
		KEY_UP, KEY_W:
			focus_idx = (focus_idx - 1 + n) % n
		KEY_LEFT, KEY_A:
			if w["kind"] in ["slider", "option"]:
				_activate(w, -1)
			else:
				focus_idx = (focus_idx - 1 + n) % n
		KEY_RIGHT, KEY_D:
			if w["kind"] in ["slider", "option"]:
				_activate(w, 1)
			else:
				focus_idx = (focus_idx + 1) % n
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if state_time > 0.3:
				_activate(w, 1)
		KEY_ESCAPE:
			_back_pressed()


func _on_press(pos: Vector2, idx: int) -> void:
	if fade_dir != 0 or state == State.LOADING:
		return
	kb_focus = false
	if state == State.PLAYING and not is_halted:
		if _pause_rect().has_point(pos):
			is_halted = true
			_play("click")
			return
		if _fire_center().distance_to(pos) < 100.0 * U * float(cfg["touch_size"]):
			fire_ids[idx] = true
			return
		if _in_joy_zone(pos) and joy_id == -99:
			joy_id = idx
			joy_origin = pos
		return
	if state_time < 0.2:
		return
	for i in widgets.size():
		var w: Dictionary = widgets[i]
		var r: Rect2 = w["rect"]
		if r.has_point(pos):
			focus_idx = i
			if w["kind"] == "slider":
				drag_id = w["id"]
				_slider_from_x(w, pos.x)
			elif w["kind"] == "option":
				_activate(w, 1 if pos.x > r.get_center().x else -1)
			else:
				_activate(w, 1)
			return


func _activate(w: Dictionary, dir: int) -> void:
	var id: String = w["id"]
	_play("click")
	match w["kind"]:
		"button", "card":
			_do_button(id)
		"tab":
			settings_tab = id.substr(4)
			focus_idx = 0
		"toggle":
			cfg[id] = not cfg[id]
			_apply_cfg()
			_save_all()
		"option":
			var vals: Array = w["vals"]
			var i := vals.find(cfg[id])
			cfg[id] = vals[wrapi(i + dir, 0, vals.size())]
			if id == "lang":
				pass
			_apply_cfg()
			_save_all()
		"slider":
			var span: float = float(w["max"]) - float(w["min"])
			cfg[id] = clampf(float(cfg[id]) + dir * span * 0.05, float(w["min"]), float(w["max"]))
			_apply_cfg()
			_save_all()
		"key":
			rebinding = id


func _slider_from_x(w: Dictionary, x: float) -> void:
	var tr: Rect2 = w["track"]
	var f := clampf((x - tr.position.x) / tr.size.x, 0.0, 1.0)
	cfg[w["id"]] = lerpf(float(w["min"]), float(w["max"]), f)
	if w["id"] == "ui_scale":
		cfg[w["id"]] = snappedf(float(cfg[w["id"]]), 0.05)
	_apply_cfg()


func _do_button(id: String) -> void:
	match id:
		"play":
			_transition(func(): _start_game(1, 0))
		"continue":
			_transition(func(): _start_game(cp_level, cp_score))
		"levels":
			_goto(State.LEVELS)
		"settings":
			settings_from_pause = (state == State.PLAYING and is_halted)
			_goto(State.SETTINGS)
		"credits":
			_goto(State.CREDITS)
		"howto":
			_goto(State.HOWTO)
		"quit":
			_save_all()
			get_tree().quit()
		"menu":
			_goto(State.MENU)
		"back":
			if state == State.SETTINGS and settings_from_pause:
				settings_from_pause = false
				_transition(func():
					state = State.PLAYING
					state_time = 0.0
					is_halted = true
					focus_idx = 0)
			else:
				_goto(State.MENU)
		"resume":
			is_halted = false
		"start", "again":
			_transition(func(): _start_game(1, 0))
		"endless":
			_transition(func(): _continue_endless())
		_:
			if id.begins_with("lvl"):
				var n := int(id.substr(3))
				if n <= unlocked:
					_transition(func(): _start_game(n, 0))


# ---------------------------------------------------------------
# DISPOSIÇÃO DOS CONTROLOS TÁTEIS
# ---------------------------------------------------------------
func _joy_left() -> bool:
	return cfg["joy_side"] == "left"


func _joy_idle() -> Vector2:
	var ts := float(cfg["touch_size"])
	var x := mg.x + 140.0 * U * ts if _joy_left() else S.x - mg.z - 140.0 * U * ts
	return Vector2(x, S.y - mg.w - 140.0 * U * ts)


func _fire_center() -> Vector2:
	var ts := float(cfg["touch_size"])
	var x := S.x - mg.z - 130.0 * U * ts if _joy_left() else mg.x + 130.0 * U * ts
	return Vector2(x, S.y - mg.w - 140.0 * U * ts)


func _in_joy_zone(pos: Vector2) -> bool:
	if pos.y < S.y * 0.22:
		return false
	return (pos.x < S.x * 0.46) if _joy_left() else (pos.x > S.x * 0.54)


func _touch_dir() -> Vector2:
	if joy_id == -99 or not touches.has(joy_id):
		return Vector2.ZERO
	var p: Vector2 = touches[joy_id]
	var d := (p - joy_origin) / (70.0 * U * float(cfg["touch_size"]))
	if d.length() < 0.15:
		return Vector2.ZERO
	return d.limit_length(1.0)


func _pause_rect() -> Rect2:
	return Rect2(S.x - mg.z - 62.0 * U, mg.y + 16.0 * U, 46.0 * U, 46.0 * U)


# ---------------------------------------------------------------
# ATUALIZAÇÃO
# ---------------------------------------------------------------
func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if is_halted:
		dt = 0.0
	t += dt
	state_time += delta
	_update_transition(delta)
	if state == State.LOADING:
		_update_loading(delta)
	else:
		_build_widgets()
		_update_anims(delta)
	if drag_id != "" and not touches.is_empty():
		for w in widgets:
			if w["id"] == drag_id and w["kind"] == "slider":
				var p: Vector2 = touches.values()[0]
				_slider_from_x(w, p.x)

	var target_travel := 0.55
	if state == State.PLAYING:
		target_travel = 0.85 + _speed() * 2.2
	env_travel = lerpf(env_travel, target_travel, 1.0 - exp(-2.0 * delta))
	env.travel = env_travel if not is_halted else 0.0
	env.cam = cam
	env.S = S
	env.K = K
	env.update(dt)
	_update_fx(dt)

	if state == State.PLAYING:
		if not is_halted:
			_update_play(dt)
	else:
		var drift := Vector2(sin(t * 0.3) * 120.0, cos(t * 0.23) * 70.0)
		cam = cam.lerp(drift, 1.0 - exp(-1.5 * delta))

	position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake * (1.0 if cfg["shake"] else 0.0)
	queue_redraw()
	fx.queue_redraw()


func _update_transition(delta: float) -> void:
	if fade_dir > 0:
		fade += delta * 5.0
		if fade >= 1.0:
			fade = 1.0
			if pending_action.is_valid():
				pending_action.call()
			pending_action = Callable()
			fade_dir = -1
	elif fade_dir < 0:
		fade -= delta * 3.5
		if fade <= 0.0:
			fade = 0.0
			fade_dir = 0


func _update_loading(delta: float) -> void:
	load_min_time += delta
	if not env.is_ready():
		env.gen_step()
	elif not music_ready:
		music_player.stream = _make_music()
		music_ready = true
	elif load_min_time > 1.6 and fade_dir == 0:
		_apply_cfg()
		music_player.play()
		_goto(State.MENU)


func _update_anims(delta: float) -> void:
	for i in widgets.size():
		var w: Dictionary = widgets[i]
		var r: Rect2 = w["rect"]
		var on := r.has_point(mouse_pos) or (kb_focus and i == focus_idx)
		for k in touches:
			if r.has_point(touches[k]):
				on = true
		var id: String = w["id"]
		var cur: float = anim.get(id, 0.0)
		anim[id] = lerpf(cur, 1.0 if on else 0.0, 1.0 - exp(-14.0 * delta))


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
	for tt in toasts:
		tt["t"] = tt["t"] + dt
	toasts = toasts.filter(func(x): return x["t"] < 2.6)
	for a in menu_asts:
		a["rot"] = a["rot"] + a["spin"] * dt
	shake = maxf(0.0, shake - 60.0 * dt)
	flash = maxf(0.0, flash - 1.2 * dt)
	banner_timer = maxf(0.0, banner_timer - dt)
	muzzle_t = maxf(0.0, muzzle_t - dt)


func _update_play(dt: float) -> void:
	var inp := Vector2.ZERO
	if _key_down("bind_left"):
		inp.x -= 1.0
	if _key_down("bind_right"):
		inp.x += 1.0
	if _key_down("bind_up"):
		inp.y -= 1.0
	if _key_down("bind_down"):
		inp.y += 1.0
	inp += _touch_dir()
	if inp.length() > 1.0:
		inp = inp.normalized()
	if inp.length() > 0.1:
		hint_moved = true
	cam_vel = cam_vel.lerp(inp * 640.0, 1.0 - exp(-9.0 * dt))
	cam += cam_vel * dt
	cam.x = clampf(cam.x, -CAM_X, CAM_X)
	cam.y = clampf(cam.y, -CAM_Y, CAM_Y)

	fire_cd -= dt
	var fire_held := _key_down("bind_fire") or not fire_ids.is_empty()
	if fire_held and fire_cd <= 0.0 and state_time > 0.35:
		_fire()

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

	if phase == Phase.ACTIVE:
		ast_d -= _speed() * dt
		for a in asteroids:
			a["rot"] = a["rot"] + a["spin"] * dt
		var frac := clampf((D_FAR - ast_d) / (D_FAR - D_NEAR), 0.0, 1.0)
		if frac > 0.75 and fmod(t, 0.5) < dt:
			_play("warn")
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
	hint_fired = true
	_play("shoot")


# ---------------------------------------------------------------
# CONSTRUÇÃO DOS WIDGETS (menus responsivos)
# ---------------------------------------------------------------
func _wd(id: String, kind: String, rect: Rect2, text: String = "") -> Dictionary:
	return {"id": id, "kind": kind, "rect": rect, "text": text}


func _build_widgets() -> void:
	var key := "%d|%s|%s|%s|%d|%d|%s|%s" % [state, settings_tab, str(is_halted), str(S), int(has_progress), unlocked, cfg["lang"], str(cfg["ui_scale"])]
	if key != last_build_key:
		last_build_key = key
	widgets = []
	match state:
		State.MENU:
			var items: Array = [["play", "play"]]
			if has_progress:
				items.append(["continue", "continue"])
			items.append_array([["levels", "levels"], ["settings", "settings"], ["howto", "howto"], ["credits", "credits"]])
			if not OS.has_feature("web"):
				items.append(["quit", "quit"])
			_stack_buttons(items, S.y * 0.33)
		State.LEVELS:
			var gap := 16.0 * U
			var cw := minf(196.0 * U, (S.x - mg.x - mg.z - 40.0 * U - 4.0 * gap) / 5.0)
			var ch := 290.0 * U
			var x0 := S.x * 0.5 - (5.0 * cw + 4.0 * gap) * 0.5
			for i in 5:
				widgets.append(_wd("lvl%d" % (i + 1), "card", Rect2(x0 + float(i) * (cw + gap), S.y * 0.26, cw, ch)))
			widgets.append(_wd("menu", "button", Rect2(S.x * 0.5 - 130.0 * U, S.y - mg.w - 90.0 * U, 260.0 * U, 54.0 * U), T("back")))
		State.SETTINGS:
			_build_settings()
		State.CREDITS:
			widgets.append(_wd("menu", "button", Rect2(S.x * 0.5 - 130.0 * U, S.y - mg.w - 90.0 * U, 260.0 * U, 54.0 * U), T("back")))
		State.HOWTO:
			var bw := 300.0 * U
			widgets.append(_wd("menu", "button", Rect2(S.x * 0.5 - bw - 8.0 * U, S.y - mg.w - 90.0 * U, bw, 56.0 * U), T("back")))
			var st := _wd("start", "button", Rect2(S.x * 0.5 + 8.0 * U, S.y - mg.w - 90.0 * U, bw, 56.0 * U), T("start"))
			st["primary"] = true
			widgets.append(st)
		State.PLAYING:
			if is_halted:
				_stack_buttons([["resume", "resume"], ["settings", "settings"], ["menu", "to_menu"]], S.y * 0.42)
		State.GAMEOVER:
			_stack_buttons([["again", "again"], ["menu", "to_menu"]], S.y * 0.62)
		State.WIN:
			_stack_buttons([["again", "again"], ["endless", "endless"], ["menu", "to_menu"]], S.y * 0.58)
	if state != State.PLAYING or is_halted:
		var sw := _wd("noop", "none", Rect2())
		sw = {}
	if focus_idx >= widgets.size():
		focus_idx = 0


func _stack_buttons(items: Array, top: float) -> void:
	var n := items.size()
	var avail := S.y - mg.w - top - 18.0 * U
	var bh := minf(54.0 * U, avail / float(n) - 10.0 * U)
	var bw := 460.0 * U
	var y := top
	for i in n:
		var w := _wd(items[i][0], "button", Rect2(S.x * 0.5 - bw * 0.5, y, bw, bh), T(items[i][1]))
		w["primary"] = (i == 0)
		widgets.append(w)
		y += bh + 10.0 * U


func _settings_rows() -> Array:
	match settings_tab:
		"gfx":
			var rows: Array = [
				["quality", "option", [0, 1, 2]], ["ui_scale", "slider", 0.8, 1.4], ["fps", "option", [30, 60, 0]],
				["show_fps", "toggle"], ["shake", "toggle"],
			]
			if not is_mobile and not OS.has_feature("web"):
				rows.insert(3, ["fullscreen", "toggle"])
			return rows
		"audio":
			return [["vol_master", "slider", 0.0, 1.0], ["vol_sfx", "slider", 0.0, 1.0], ["vol_music", "slider", 0.0, 1.0]]
		"keys":
			return [["bind_left", "key"], ["bind_right", "key"], ["bind_up", "key"], ["bind_down", "key"], ["bind_fire", "key"], ["bind_pause", "key"]]
		"touch":
			return [["joy_side", "option", ["left", "right"]], ["touch_size", "slider", 0.7, 1.4],
				["touch_opacity", "slider", 0.3, 1.0], ["haptic", "toggle"]]
		_:
			return [["lang", "option", ["pt", "en"]]]


func _settings_panel() -> Rect2:
	var w := minf(960.0 * U, S.x - mg.x - mg.z - 30.0 * U)
	return Rect2(S.x * 0.5 - w * 0.5, mg.y + 20.0 * U, w, S.y - mg.y - mg.w - 120.0 * U)


func _build_settings() -> void:
	var pr := _settings_panel()
	var tabs := ["gfx", "audio", "keys", "touch", "lang"]
	var tw := (pr.size.x - 24.0 * U) / float(tabs.size())
	for i in tabs.size():
		widgets.append(_wd("tab_" + tabs[i], "tab", Rect2(pr.position.x + 12.0 * U + float(i) * tw, pr.position.y + 66.0 * U, tw - 6.0 * U, 44.0 * U), T("tab_" + tabs[i])))
	var y := pr.position.y + 126.0 * U
	var rh := minf(54.0 * U, (pr.end.y - y - 10.0 * U) / 6.0)
	for row in _settings_rows():
		var rect := Rect2(pr.position.x + 20.0 * U, y, pr.size.x - 40.0 * U, rh - 6.0 * U)
		var w := _wd(row[0], row[1], rect, T(row[0]))
		if row[1] == "slider":
			w["min"] = row[2]
			w["max"] = row[3]
			w["track"] = Rect2(rect.position.x + rect.size.x * 0.5, rect.position.y, rect.size.x * 0.36, rect.size.y)
		elif row[1] == "option":
			w["vals"] = row[2]
		widgets.append(w)
		y += rh
	widgets.append(_wd("back", "button", Rect2(S.x * 0.5 - 130.0 * U, S.y - mg.w - 84.0 * U, 260.0 * U, 54.0 * U), T("back")))


func _opt_text(id: String, v: Variant) -> String:
	match id:
		"quality":
			return T("q_%d" % int(v))
		"fps":
			return T("nolimit") if int(v) == 0 else "%d" % int(v)
		"joy_side":
			return T("side_" + str(v))
		"lang":
			return T("lang_" + str(v))
	return str(v)


# ---------------------------------------------------------------
# DESENHO — BASE
# ---------------------------------------------------------------
func _draw() -> void:
	if env.is_ready():
		draw_texture_rect(env.vignette, Rect2(-40, -40, S.x + 80, S.y + 80), false)
	if state != State.PLAYING:
		var e := 1.0 - pow(1.0 - clampf(state_time / 0.45, 0.0, 1.0), 3.0)
		draw_set_transform(Vector2(0.0, (1.0 - e) * 22.0 * U), 0.0, Vector2.ONE)
	match state:
		State.LOADING:
			_draw_loading()
		State.MENU:
			_draw_menu()
		State.LEVELS:
			_draw_levels()
		State.SETTINGS:
			_draw_settings()
		State.CREDITS:
			_draw_credits()
		State.HOWTO:
			_draw_howto()
		State.PLAYING:
			_draw_play()
		State.GAMEOVER:
			_draw_end(false)
		State.WIN:
			_draw_end(true)
	_draw_widgets()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if flash > 0.0:
		draw_rect(Rect2(-60, -60, S.x + 120, S.y + 120), Color(flash_color, minf(flash, 0.4)))
	if cfg["show_fps"]:
		_txt("%d FPS" % Engine.get_frames_per_second(), Vector2(mg.x + 14.0 * U, S.y - mg.w - 16.0 * U), 16.0, Color(0.6, 1.0, 0.7), 0, 3.0)
	if fade > 0.0:
		draw_rect(Rect2(-60, -60, S.x + 120, S.y + 120), Color(0.0, 0.0, 0.03, fade))


func _txt(text: String, pos: Vector2, size: float, col: Color, align: int = 1, outline: float = 6.0) -> void:
	_txt_px(text, pos, size * U, col, align, outline * U)


func _txt_px(text: String, pos: Vector2, size_px: float, col: Color, align: int = 1, outline_px: float = 4.0) -> void:
	var fs := maxi(8, int(size_px))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(pos.x - w * float(align) * 0.5, pos.y + fs * 0.35)
	if outline_px > 0.0:
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(outline_px), Color(0.0, 0.02, 0.08, 0.92))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Painel de vidro holográfico com cantos e linhas de varrimento subtis.
func _panel(r: Rect2, accent: Color = Color(0.3, 0.85, 1.0), scan: bool = true) -> void:
	draw_style_box(sb_glass, r)
	var l := 12.0 * U
	var w := 2.0 * U
	var c := Color(accent, 0.95)
	draw_polyline(PackedVector2Array([r.position + Vector2(0, l), r.position, r.position + Vector2(l, 0)]), c, w, true)
	draw_polyline(PackedVector2Array([Vector2(r.end.x - l, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + l)]), c, w, true)
	draw_polyline(PackedVector2Array([Vector2(r.position.x, r.end.y - l), Vector2(r.position.x, r.end.y), Vector2(r.position.x + l, r.end.y)]), c, w, true)
	draw_polyline(PackedVector2Array([Vector2(r.end.x - l, r.end.y), r.end, Vector2(r.end.x, r.end.y - l)]), c, w, true)
	if scan and cfg["quality"] > 0:
		var y := r.position.y + 6.0 * U
		var sy := fposmod(t * 12.0 * U, 6.0 * U)
		while y + sy < r.end.y - 4.0 * U:
			draw_line(Vector2(r.position.x + 4.0, y + sy), Vector2(r.end.x - 4.0, y + sy), Color(accent, 0.045), 1.0)
			y += 6.0 * U


func _bar(r: Rect2, f: float, col: Color) -> void:
	draw_rect(r, Color(0.03, 0.08, 0.14, 0.85))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0.0, 1.0), r.size.y)), col)
	draw_rect(r, Color(col, 0.5), false, 1.0)


func _heart_pts(c: Vector2, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		pts.append(c + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * (s / 17.0))
	return pts


func _star_pts(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := -PI / 2.0 + float(i) * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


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
		draw_circle(c + Vector2(cos(cang), sin(cang)) * r * float(cr["dist"]), r * float(cr["size"]), base.darkened(0.4))
	var closed := pts.duplicate()
	closed.append(pts[0])
	var edge := Color(0.55, 0.92, 1.0, 0.95)
	if glow > 0.0:
		edge = Color(1.0, 0.85, 0.3, 1.0)
		draw_arc(c, r * 1.22, 0.0, TAU, 48, Color(1.0, 0.85, 0.3, 0.55), 4.0 * K, true)
	draw_polyline(closed, edge, maxf(1.5, 2.5 * K), true)
	draw_circle(c, r * 0.66, Color(0.02, 0.04, 0.10, 0.88))
	draw_arc(c, r * 0.66, 0.0, TAU, 40, Color(0.5, 0.95, 1.0, 0.9), maxf(1.5, 2.0 * K), true)
	var txt := str(a["val"])
	_txt_px(txt, c, r * (0.78 if txt.length() <= 2 else 0.62), Color(1, 1, 1), 1, maxf(2.0, r * 0.07))


func _draw_widgets() -> void:
	for i in widgets.size():
		var w: Dictionary = widgets[i]
		var r: Rect2 = w["rect"]
		var a: float = anim.get(w["id"], 0.0)
		var focused := kb_focus and i == focus_idx
		match w["kind"]:
			"button":
				var rr := r.grow(a * 3.0 * U)
				var sb := sb_btn
				if a > 0.3 or focused:
					sb = sb_btn_hover
				elif w.get("primary", false):
					sb = sb_primary
				draw_style_box(sb, rr)
				_txt(w["text"], rr.get_center(), 26.0, Color(1, 1, 1), 1, 4.0)
			"tab":
				var active: bool = (w["id"] == "tab_" + settings_tab)
				draw_style_box(sb_primary if active else (sb_btn_hover if (a > 0.3 or focused) else sb_btn), r)
				_txt(w["text"], r.get_center(), 18.0, Color(1, 1, 1), 1, 3.0)
			"card":
				_draw_card(w, a, focused)
			"slider", "option", "toggle", "key":
				_draw_row(w, a, focused)


func _draw_card(w: Dictionary, a: float, focused: bool) -> void:
	var r: Rect2 = w["rect"]
	var n := int(String(w["id"]).substr(3))
	var open := n <= unlocked
	var rr := r.grow(a * 4.0 * U) if open else r
	draw_style_box(sb_btn_hover if ((a > 0.3 or focused) and open) else (sb_btn if open else sb_panel), rr)
	var cx := rr.get_center().x
	_txt(T("h_level"), Vector2(cx, rr.position.y + 34.0 * U), 20.0, Color(0.6, 0.9, 1.0), 1, 3.0)
	_txt(str(n), Vector2(cx, rr.position.y + 98.0 * U), 78.0, Color(1, 1, 1) if open else Color(0.5, 0.55, 0.65), 1, 7.0)
	var mf: int = MAX_FACTOR[n - 1]
	_txt(T("table_card") % mf, Vector2(cx, rr.position.y + 162.0 * U), 17.0, Color(0.85, 0.95, 1.0), 1, 3.0)
	if open:
		for i in 3:
			var col := Color(1.0, 0.85, 0.25) if i < int(level_stars[n - 1]) else Color(0.3, 0.33, 0.45, 0.8)
			draw_colored_polygon(_star_pts(Vector2(cx + float(i - 1) * 40.0 * U, rr.position.y + 222.0 * U), 16.0 * U), col)
	else:
		_txt(T("locked"), Vector2(cx, rr.position.y + 222.0 * U), 18.0, Color(1.0, 0.5, 0.45), 1, 3.0)
		var lc := Vector2(cx, rr.position.y + 252.0 * U)
		draw_rect(Rect2(lc - Vector2(9, 3) * U, Vector2(18, 13) * U), Color(1.0, 0.5, 0.45))
		draw_arc(lc - Vector2(0, 3) * U, 6.0 * U, PI, TAU, 12, Color(1.0, 0.5, 0.45), 2.5 * U, true)


func _draw_row(w: Dictionary, a: float, focused: bool) -> void:
	var r: Rect2 = w["rect"]
	var id: String = w["id"]
	if a > 0.05 or focused:
		draw_rect(r, Color(0.3, 0.8, 1.0, 0.10 + 0.08 * a + (0.08 if focused else 0.0)))
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Color(0.3, 0.8, 1.0, 0.18), 1.0)
	_txt(w["text"], Vector2(r.position.x + 12.0 * U, r.get_center().y), 22.0, Color(0.92, 0.97, 1.0), 0, 3.0)
	var rc := Vector2(r.position.x + r.size.x * 0.68, r.get_center().y)
	match w["kind"]:
		"slider":
			var tr: Rect2 = w["track"]
			var f := (float(cfg[id]) - float(w["min"])) / (float(w["max"]) - float(w["min"]))
			var ty := tr.get_center().y
			draw_line(Vector2(tr.position.x, ty), Vector2(tr.end.x, ty), Color(0.2, 0.35, 0.5), 6.0 * U, true)
			draw_line(Vector2(tr.position.x, ty), Vector2(tr.position.x + tr.size.x * f, ty), Color(0.4, 0.95, 1.0), 6.0 * U, true)
			draw_circle(Vector2(tr.position.x + tr.size.x * f, ty), 11.0 * U, Color(1, 1, 1))
			var vt := "%d%%" % int(round(float(cfg[id]) * 100.0))
			_txt(vt, Vector2(r.end.x - 8.0 * U, r.get_center().y), 20.0, Color(0.6, 0.95, 1.0), 2, 3.0)
		"option":
			_txt(_opt_text(id, cfg[id]), rc, 22.0, Color(0.6, 0.95, 1.0), 1, 3.0)
			var al := Vector2(rc.x - 120.0 * U, rc.y)
			var ar := Vector2(rc.x + 120.0 * U, rc.y)
			draw_colored_polygon(PackedVector2Array([al + Vector2(-8, 0) * U, al + Vector2(4, -9) * U, al + Vector2(4, 9) * U]), Color(0.6, 0.95, 1.0))
			draw_colored_polygon(PackedVector2Array([ar + Vector2(8, 0) * U, ar + Vector2(-4, -9) * U, ar + Vector2(-4, 9) * U]), Color(0.6, 0.95, 1.0))
		"toggle":
			var on: bool = cfg[id]
			var pill := Rect2(r.end.x - 110.0 * U, r.get_center().y - 14.0 * U, 90.0 * U, 28.0 * U)
			draw_style_box(sb_primary if on else sb_btn, pill)
			draw_circle(Vector2(pill.end.x - 16.0 * U if on else pill.position.x + 16.0 * U, pill.get_center().y), 10.0 * U, Color(1, 1, 1))
			_txt(T("on") if on else T("off"), Vector2(pill.position.x - 12.0 * U, pill.get_center().y), 16.0, Color(0.8, 0.95, 1.0), 2, 3.0)
		"key":
			var kt := T("press_key") if rebinding == id else OS.get_keycode_string(int(binds[id][0]))
			var kr := Rect2(rc.x - 110.0 * U, r.get_center().y - 19.0 * U, 220.0 * U, 38.0 * U)
			draw_style_box(sb_primary if rebinding == id else sb_btn, kr)
			_txt(kt, kr.get_center(), 20.0, Color(1, 1, 1), 1, 3.0)


# ---------------------------------------------------------------
# DESENHO — ECRÃS DE MENU
# ---------------------------------------------------------------
func _glow_title(text: String, pos: Vector2, size: float, col: Color) -> void:
	_txt(text, pos, size, Color(col, 0.25), 1, 22.0)
	_txt(text, pos, size, col, 1, 8.0)


func _draw_loading() -> void:
	var cx := S.x * 0.5
	_glow_title(T("title"), Vector2(cx, S.y * 0.36), 74.0, Color(1, 1, 1))
	var prog := (float(env.step) + (1.0 if music_ready else 0.0)) / float(env.STEPS + 1)
	var br := Rect2(cx - 260.0 * U, S.y * 0.56, 520.0 * U, 12.0 * U)
	draw_rect(br, Color(0.05, 0.12, 0.2, 0.9))
	draw_rect(Rect2(br.position, Vector2(br.size.x * prog, br.size.y)), Color(0.4, 0.95, 1.0))
	draw_rect(br, Color(0.4, 0.95, 1.0, 0.5), false, 1.0)
	_txt("%s  %d%%" % [T("loading"), int(prog * 100.0)], Vector2(cx, S.y * 0.56 + 38.0 * U), 20.0, Color(0.7, 0.9, 1.0), 1, 3.0)
	_txt(T("tip%d" % (1 + int(t / 3.0) % 3)), Vector2(cx, S.y * 0.80), 20.0, Color(0.8, 0.9, 1.0, 0.85), 1, 3.0)


func _draw_menu() -> void:
	for a in menu_asts:
		var pp: Vector2 = a["p"]
		var c := Vector2(S.x * pp.x, S.y * pp.y) + Vector2(sin(t * 0.4 + float(a["ph"])) * 20.0, cos(t * 0.3 + float(a["ph"])) * 14.0) * K
		_draw_asteroid(c, float(a["r"]) * K, a)
	var cx := S.x * 0.5
	_txt(T("mission"), Vector2(cx, S.y * 0.10 + mg.y), 30.0, Color(0.5, 0.95, 1.0), 1, 5.0)
	_glow_title(T("title"), Vector2(cx, S.y * 0.20 + mg.y), 80.0 if cfg["lang"] == "pt" else 68.0, Color(1, 1, 1))
	_txt(T("tagline"), Vector2(cx, S.y * 0.285 + mg.y), 24.0, Color(0.7, 0.9, 1.0), 1, 4.0)
	if best_score > 0:
		_txt(T("r_best") % best_score, Vector2(S.x - mg.z - 20.0 * U, S.y - mg.w - 22.0 * U), 20.0, Color(1.0, 0.85, 0.3), 2, 4.0)


func _draw_levels() -> void:
	_glow_title(T("sel_level"), Vector2(S.x * 0.5, S.y * 0.13 + mg.y), 52.0, Color(0.5, 0.95, 1.0))


func _draw_settings() -> void:
	var pr := _settings_panel()
	_panel(pr)
	_txt(T("settings"), Vector2(pr.get_center().x, pr.position.y + 32.0 * U), 36.0, Color(0.5, 0.95, 1.0), 1, 5.0)
	if settings_tab == "touch" and not touch_mode:
		_txt("(Android / iOS / touch)", Vector2(pr.get_center().x, pr.end.y - 24.0 * U), 16.0, Color(0.6, 0.75, 0.9), 1, 3.0)


func _draw_credits() -> void:
	var cx := S.x * 0.5
	var lines: Array = [
		[T("title"), 56.0, Color(1, 1, 1)], ["", 0.0, Color.WHITE],
		[T("cr_by"), 20.0, Color(0.6, 0.9, 1.0)], [AUTHOR, 40.0, Color(1.0, 0.9, 0.5)], ["", 0.0, Color.WHITE],
		[T("cr_edu"), 22.0, Color(0.85, 0.95, 1.0)], [T("cr_made"), 22.0, Color(0.85, 0.95, 1.0)],
		[T("cr_art"), 22.0, Color(0.85, 0.95, 1.0)], ["", 0.0, Color.WHITE], [T("cr_thanks"), 34.0, Color(0.5, 1.0, 0.7)],
	]
	var total := 0.0
	for l in lines:
		total += (float(l[1]) + 26.0) * U
	var y := S.y * 0.2 + fposmod(-state_time * 34.0 * U, total + S.y * 0.6) * 0.0
	var off := fposmod(state_time * 36.0 * U, total + S.y * 0.7)
	y = S.y * 0.95 - off
	for l in lines:
		if String(l[0]) != "":
			_txt(l[0], Vector2(cx, y), float(l[1]), l[2], 1, 5.0)
		y += (float(l[1]) + 26.0) * U


func _draw_howto() -> void:
	var cx := S.x * 0.5
	var pr := Rect2(cx - 520.0 * U, mg.y + 40.0 * U, 1040.0 * U, S.y - mg.y - mg.w - 170.0 * U)
	_panel(pr)
	_txt(T("how_title"), Vector2(cx, pr.position.y + 44.0 * U), 46.0, Color(0.5, 0.95, 1.0), 1, 6.0)
	var y := pr.position.y + 116.0 * U
	var step := (pr.end.y - y - 10.0 * U) / 6.0
	for i in 6:
		var cp := Vector2(pr.position.x + 50.0 * U, y)
		draw_circle(cp, 16.0 * U, Color(0.1, 0.4, 0.6))
		draw_arc(cp, 16.0 * U, 0.0, TAU, 28, Color(0.5, 0.95, 1.0), 2.0 * U, true)
		_txt(str(i + 1), cp, 19.0, Color(1, 1, 1), 1, 0.0)
		_txt(T("how%d" % (i + 1)), Vector2(pr.position.x + 84.0 * U, y), 22.0, Color(0.92, 0.97, 1.0), 0, 3.0)
		y += step


func _draw_end(win: bool) -> void:
	var cx := S.x * 0.5
	if win:
		_glow_title(T("win_title"), Vector2(cx, S.y * 0.12 + mg.y), 72.0, Color(1.0, 0.88, 0.35))
		for i in 3:
			var col := Color(1.0, 0.85, 0.25) if i < lives else Color(0.35, 0.35, 0.45, 0.7)
			draw_colored_polygon(_star_pts(Vector2(cx + float(i - 1) * 100.0 * U, S.y * 0.26), 42.0 * U), col)
	else:
		_glow_title(T("go_title"), Vector2(cx, S.y * 0.16 + mg.y), 84.0, Color(1.0, 0.4, 0.4))
	var acc := int(round(correct_count * 100.0 / maxf(1.0, float(answered))))
	var y := S.y * (0.37 if win else 0.33)
	_txt(T("r_score") % score, Vector2(cx, y), 42.0, Color(1, 1, 1), 1, 6.0)
	_txt(T("r_hits") % [correct_count, answered, acc], Vector2(cx, y + 50.0 * U), 26.0, Color(0.8, 0.95, 1.0), 1, 5.0)
	if new_record:
		_txt(T("r_new"), Vector2(cx, y + 94.0 * U), 28.0, Color(1.0, 0.85, 0.3), 1, 5.0)
	else:
		_txt(T("r_best") % best_score, Vector2(cx, y + 94.0 * U), 22.0, Color(1.0, 0.85, 0.3), 1, 5.0)
	if not win:
		_txt(T("go_hint"), Vector2(cx, y + 136.0 * U), 22.0, Color(0.7, 0.9, 1.0), 1, 4.0)


# ---------------------------------------------------------------
# DESENHO — JOGO (cockpit + HUD)
# ---------------------------------------------------------------
func _draw_play() -> void:
	var locked := -1
	if phase == Phase.ACTIVE:
		for i in asteroids.size():
			if _ast_world(asteroids[i]).distance_to(cam) < AST_RADIUS * 0.95:
				locked = i
	for i in asteroids.size():
		var a: Dictionary = asteroids[i]
		var ad: float = ast_d + float(a["off"])
		var c := _proj(_ast_world(a), ad)
		var r := AST_RADIUS * K / ad
		_draw_asteroid(c, r, a, 1.0 if i == locked else 0.0)
		if i == locked:
			_draw_brackets(c, r * 1.4)
			_txt(T("h_target"), c + Vector2(0, r * 1.7), 16.0, Color(1.0, 0.85, 0.3), 1, 3.0)

	var frac := clampf((D_FAR - ast_d) / (D_FAR - D_NEAR), 0.0, 1.0)
	var warn := phase == Phase.ACTIVE and frac > 0.75
	if warn:
		var pulse := 0.5 + 0.5 * sin(t * 12.0)
		draw_rect(Rect2(0, 0, S.x, S.y), Color(1.0, 0.1, 0.1, 0.25 * pulse * (frac - 0.75) / 0.25), false, 12.0 * K)

	_draw_cockpit()
	_draw_crosshair(locked >= 0)
	_draw_hud(frac, warn)
	_draw_touch_controls(locked >= 0)

	for f in floaters:
		var tt: float = f["t"]
		var col: Color = f["col"]
		_txt_px(f["txt"], f["p"], 46.0 * K * (1.0 + 0.3 * minf(tt * 4.0, 1.0)), Color(col, clampf((1.2 - tt) * 2.0, 0.0, 1.0)), 1, 6.0 * K)
	if banner_timer > 0.0 and banner_text != "":
		var al := clampf(banner_timer * 2.0, 0.0, 1.0)
		_txt(banner_text, Vector2(S.x * 0.5, S.y * 0.40), 92.0, Color(1.0, 0.9, 0.4, al), 1, 10.0)
		_txt(banner_sub, Vector2(S.x * 0.5, S.y * 0.40 + 76.0 * U), 32.0, Color(0.8, 0.95, 1.0, al), 1, 5.0)
	if is_halted:
		draw_rect(Rect2(-40, -40, S.x + 80, S.y + 80), Color(0, 0.01, 0.04, 0.65))
		_txt(T("pause"), Vector2(S.x * 0.5, S.y * 0.26), 78.0, Color(1, 1, 1), 1, 9.0)


func _draw_brackets(c: Vector2, r: float) -> void:
	var l := r * 0.35
	var col := Color(1.0, 0.85, 0.3)
	var w := 3.0 * K
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(sx * r, sy * r)
			draw_polyline(PackedVector2Array([corner + Vector2(-sx * l, 0), corner, corner + Vector2(0, -sy * l)]), col, w, true)


func _draw_cockpit() -> void:
	var off := Vector2(-cam_vel.x * 0.015, -cam_vel.y * 0.01) * K
	draw_set_transform(off, 0.0, Vector2.ONE)
	var W := S.x
	var H := S.y
	var hd := 80.0 * K
	var dash := PackedVector2Array([
		Vector2(-20, H + 20), Vector2(-20, H - hd), Vector2(W * 0.10, H - 52.0 * K),
		Vector2(W * 0.30, H - 38.0 * K), Vector2(W * 0.70, H - 38.0 * K),
		Vector2(W * 0.90, H - 52.0 * K), Vector2(W + 20, H - hd), Vector2(W + 20, H + 20)])
	draw_colored_polygon(dash, Color(0.025, 0.04, 0.085, 0.97))
	draw_polyline(dash.slice(1, 7), Color(0.3, 0.85, 1.0, 0.8), 2.5 * K, true)
	draw_polyline(PackedVector2Array([Vector2(W * 0.12, H - 30.0 * K), Vector2(W * 0.31, H - 22.0 * K), Vector2(W * 0.69, H - 22.0 * K), Vector2(W * 0.88, H - 30.0 * K)]), Color(0.3, 0.85, 1.0, 0.25), 1.5 * K, true)
	for i in 8:
		var lc := Color(0.3, 1.0, 0.6) if (int(t * 1.5) + i) % 3 != 0 else Color(1.0, 0.7, 0.2)
		draw_circle(Vector2(W * (0.14 + 0.03 * float(i)), H - 14.0 * K), 3.0 * K, Color(lc, 0.85))
		draw_circle(Vector2(W * (0.86 - 0.03 * float(i)), H - 14.0 * K), 3.0 * K, Color(lc, 0.85))
	var lp := PackedVector2Array([Vector2(-20, H * 0.18), Vector2(W * 0.016, H * 0.18), Vector2(W * 0.055, H - 54.0 * K), Vector2(-20, H - hd)])
	var rp := PackedVector2Array([Vector2(W + 20, H * 0.18), Vector2(W * 0.984, H * 0.18), Vector2(W * 0.945, H - 54.0 * K), Vector2(W + 20, H - hd)])
	draw_colored_polygon(lp, Color(0.025, 0.04, 0.085, 0.97))
	draw_colored_polygon(rp, Color(0.025, 0.04, 0.085, 0.97))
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
	draw_arc(c, r * 1.7, t * 0.6, t * 0.6 + 1.0, 12, Color(col, 0.35), 2.0 * K, true)
	draw_arc(c, r * 1.7, t * 0.6 + PI, t * 0.6 + PI + 1.0, 12, Color(col, 0.35), 2.0 * K, true)
	for k in 4:
		var d := Vector2.from_angle(float(k) * PI / 2.0)
		draw_line(c + d * (r + 4.0 * K), c + d * (r + 16.0 * K), col, 2.5 * K, true)
	draw_circle(c, 3.0 * K, col)


func _draw_hud(frac: float, warn: bool) -> void:
	var cx := S.x * 0.5
	var ml := mg.x + 16.0 * U
	var mt := mg.y + 16.0 * U
	# --- missão (esquerda) ---
	var hp := Rect2(ml, mt, 250.0 * U, 112.0 * U)
	_panel(hp)
	_txt(T("h_score"), Vector2(hp.position.x + 16.0 * U, hp.position.y + 20.0 * U), 16.0, Color(0.5, 0.95, 1.0), 0, 3.0)
	_txt("%06d" % score, Vector2(hp.position.x + 16.0 * U, hp.position.y + 50.0 * U), 36.0, Color(1, 1, 1), 0, 5.0)
	var prog := "%s %d" % [T("h_q"), answered + 1]
	if not endless:
		prog += " / %d" % (QUESTIONS_PER_LEVEL * LEVELS_IN_MISSION)
	_txt("%s %d  •  %s" % [T("h_level"), _level(), prog], Vector2(hp.position.x + 16.0 * U, hp.position.y + 80.0 * U), 15.0, Color(0.85, 0.95, 1.0), 0, 3.0)
	var seg := (hp.size.x - 32.0 * U) / float(QUESTIONS_PER_LEVEL)
	var done_in_level := answered % QUESTIONS_PER_LEVEL
	for i in QUESTIONS_PER_LEVEL:
		var sr := Rect2(hp.position.x + 16.0 * U + float(i) * seg, hp.position.y + 96.0 * U, seg - 4.0 * U, 6.0 * U)
		draw_rect(sr, Color(0.4, 0.95, 1.0) if i < done_in_level else Color(0.15, 0.28, 0.4))
	if streak >= 2:
		_txt(T("streak") % streak, Vector2(hp.position.x + 16.0 * U, hp.end.y + 16.0 * U), 16.0, Color(1.0, 0.85, 0.3), 0, 4.0)

	# --- pergunta (centro) ---
	var pw := minf(640.0 * U, S.x - 2.0 * (ml + 270.0 * U))
	var pr := Rect2(cx - pw * 0.5, mt, pw, 88.0 * U)
	_panel(pr, Color(0.4, 0.9, 1.0))
	_txt(question_text, pr.get_center(), 50.0, Color(1, 1, 1), 1, 6.0)
	var br := Rect2(cx - pw * 0.5, pr.end.y + 8.0 * U, pw, 8.0 * U)
	var impact_t := maxf(0.0, (ast_d - D_NEAR) / _speed())
	if phase == Phase.ACTIVE:
		_bar(br, 1.0 - frac, Color(0.3, 1.0, 0.6).lerp(Color(1.0, 0.3, 0.25), frac))
		_txt("%s %.1fs" % [T("h_impact"), impact_t], Vector2(cx + pw * 0.5, br.end.y + 14.0 * U), 14.0, Color(0.7, 0.9, 1.0), 2, 3.0)
	if feedback_text != "":
		var fc := Color(0.5, 1.0, 0.7) if feedback_good else Color(1.0, 0.5, 0.45)
		_txt(feedback_text, Vector2(cx, br.end.y + 52.0 * U), 36.0, fc, 1, 7.0)

	# --- estado da nave (direita) ---
	var pb := _pause_rect()
	draw_style_box(sb_glass, pb)
	draw_rect(Rect2(pb.position + pb.size * Vector2(0.3, 0.25), pb.size * Vector2(0.14, 0.5)), Color(0.8, 0.95, 1.0))
	draw_rect(Rect2(pb.position + pb.size * Vector2(0.56, 0.25), pb.size * Vector2(0.14, 0.5)), Color(0.8, 0.95, 1.0))
	var sp := Rect2(pb.end.x - 232.0 * U, pb.end.y + 10.0 * U, 232.0 * U, 92.0 * U)
	_panel(sp)
	_txt(T("h_shield"), Vector2(sp.position.x + 14.0 * U, sp.position.y + 20.0 * U), 14.0, Color(0.5, 0.95, 1.0), 0, 3.0)
	for j in START_LIVES:
		var seg_r := Rect2(sp.position.x + 14.0 * U + float(j) * 70.0 * U, sp.position.y + 32.0 * U, 64.0 * U, 12.0 * U)
		var ok := j < lives
		var scol := Color(0.3, 1.0, 0.6) if lives > 1 else Color(1.0, 0.35, 0.3)
		draw_rect(seg_r, Color(scol, 0.85) if ok else Color(0.15, 0.2, 0.3, 0.8))
		draw_rect(seg_r, Color(scol, 0.6), false, 1.0)
	var ready := fire_cd <= 0.0
	_txt(T("h_weapon") + "  " + (T("h_ready") if ready else T("h_cool")), Vector2(sp.position.x + 14.0 * U, sp.position.y + 62.0 * U), 14.0, Color(0.5, 0.95, 1.0), 0, 3.0)
	_bar(Rect2(sp.position.x + 14.0 * U, sp.position.y + 74.0 * U, sp.size.x - 28.0 * U, 8.0 * U), 1.0 - clampf(fire_cd / 0.22, 0.0, 1.0), Color(1.0, 0.75, 0.3))

	# --- aviso ---
	if warn:
		var wa := 0.55 + 0.45 * sin(t * 12.0)
		var wy := S.y * 0.66
		var tri := PackedVector2Array([Vector2(cx - 220.0 * U, wy + 12.0 * U), Vector2(cx - 200.0 * U, wy - 14.0 * U), Vector2(cx - 180.0 * U, wy + 12.0 * U)])
		draw_colored_polygon(tri, Color(1.0, 0.3, 0.25, wa))
		_txt(T("warn_impact"), Vector2(cx + 10.0 * U, wy), 26.0, Color(1.0, 0.4, 0.35, wa), 1, 5.0)

	# --- dica de interação ---
	if not cfg["tutorial_done"] and phase == Phase.ACTIVE:
		var ht := ""
		if not hint_moved:
			ht = T("hint_move") if not touch_mode else T("hint_joy")
		elif not hint_fired:
			ht = T("hint_fire_touch") if touch_mode else T("hint_fire_kb")
		if ht != "":
			_txt(ht, Vector2(cx, S.y * 0.74), 22.0, Color(1.0, 1.0, 0.7, 0.8 + 0.2 * sin(t * 4.0)), 1, 5.0)

	# --- notificações ---
	var ty := br.end.y + 100.0 * U
	for tt in toasts:
		var tm: float = tt["t"]
		var a := clampf(minf(tm * 4.0, (2.6 - tm) * 3.0), 0.0, 1.0)
		var col: Color = tt["col"]
		_txt(tt["txt"], Vector2(cx, ty - (1.0 - a) * 12.0 * U), 26.0, Color(col, a), 1, 5.0)
		ty += 36.0 * U

	# --- instrumentos do cockpit (radar, velocidade, motor) ---
	var rr := (46.0 if touch_mode else 52.0) * U
	var rc := Vector2(cx, S.y - mg.w - rr - 6.0 * U)
	_draw_radar(rc, rr)
	if not touch_mode:
		_draw_speed_gauge(Vector2(cx - 170.0 * U, S.y - mg.w - 52.0 * U), 36.0 * U)
		var ex := cx + 118.0 * U
		var ey := S.y - mg.w - 70.0 * U
		_txt(T("h_engine"), Vector2(ex, ey), 13.0, Color(0.5, 0.95, 1.0), 0, 2.0)
		var eng := 0.92 + 0.06 * sin(t * 7.0) + 0.02 * sin(t * 19.0)
		_bar(Rect2(ex, ey + 12.0 * U, 110.0 * U, 7.0 * U), eng, Color(0.4, 0.8, 1.0))
		_txt("%d%%" % int(eng * 100.0), Vector2(ex + 118.0 * U, ey + 16.0 * U), 13.0, Color(0.8, 0.95, 1.0), 0, 2.0)
		_txt(T("h_impact"), Vector2(ex, ey + 38.0 * U), 13.0, Color(0.5, 0.95, 1.0), 0, 2.0)
		_bar(Rect2(ex, ey + 50.0 * U, 110.0 * U, 7.0 * U), 1.0 - frac, Color(0.3, 1.0, 0.6).lerp(Color(1.0, 0.3, 0.25), frac))


func _draw_speed_gauge(c: Vector2, r: float) -> void:
	var f := clampf(_speed() / SPEED_MAX, 0.0, 1.0)
	draw_arc(c, r, deg_to_rad(135.0), deg_to_rad(405.0), 32, Color(0.15, 0.3, 0.45), 6.0 * U, true)
	draw_arc(c, r, deg_to_rad(135.0), deg_to_rad(135.0 + 270.0 * f), 32, Color(0.4, 0.95, 1.0).lerp(Color(1.0, 0.5, 0.3), f), 6.0 * U, true)
	_txt("%d" % int(_speed() * 100000.0), c, 15.0, Color(1, 1, 1), 1, 3.0)
	_txt("km/s", c + Vector2(0, 16.0 * U), 11.0, Color(0.6, 0.85, 1.0), 1, 2.0)
	_txt(T("h_speed"), c + Vector2(0, -r - 14.0 * U), 12.0, Color(0.5, 0.95, 1.0), 1, 2.0)


func _draw_radar(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color(0.02, 0.08, 0.14, 0.62))
	for k in 3:
		draw_arc(c, r * float(k + 1) / 3.0, 0.0, TAU, 40, Color(0.3, 0.9, 0.9, 0.28), 1.0, true)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(0.3, 0.9, 0.9, 0.2), 1.0)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(0.3, 0.9, 0.9, 0.2), 1.0)
	var sw := t * 1.8
	for i in 6:
		draw_line(c, c + Vector2.from_angle(sw - float(i) * 0.09) * r, Color(0.3, 1.0, 0.8, 0.55 - float(i) * 0.09), 1.5 * U, true)
	# planetas (pontos coloridos, posição de ecrã aproximada)
	for p in env.planets:
		if p["moon"]:
			continue
		var z: float = p["z"]
		var foc: float = env.FOC
		var rel: Vector2 = (Vector2(p["x"], p["y"]) - cam * 0.3) * foc / maxf(z, 1.0)
		var q: Vector2 = (rel / (S * 0.5)).limit_length(1.0) * r * 0.9
		var pc: Color = p["col"]
		draw_circle(c + q, clampf(float(p["R"]) * foc / maxf(z, 1.0) * 0.05 * U, 2.0 * U, 6.0 * U), Color(pc, 0.8))
	# asteroides
	for a in asteroids:
		var rel2 := (_ast_world(a) - cam) / Vector2(1000.0, 450.0)
		var q2 := rel2.limit_length(0.92) * r
		var ad: float = ast_d + float(a["off"])
		var near := 1.0 - clampf((ad - D_NEAR) / (D_FAR - D_NEAR), 0.0, 1.0)
		draw_circle(c + q2, lerpf(2.5, 5.5, near) * U, Color(0.5, 1.0, 1.0, 0.9))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6) * U, c + Vector2(4.5, 5) * U, c + Vector2(-4.5, 5) * U]), Color(1, 1, 1))
	draw_arc(c, r, 0.0, TAU, 48, Color(0.4, 0.95, 1.0, 0.9), 2.0 * U, true)
	_txt(T("h_radar"), c + Vector2(0, -r - 10.0 * U), 12.0, Color(0.5, 0.95, 1.0), 1, 2.0)


func _draw_touch_controls(locked: bool) -> void:
	var ts := float(cfg["touch_size"])
	var op := float(cfg["touch_opacity"])
	var fc := _fire_center()
	var held := not fire_ids.is_empty() or _key_down("bind_fire")
	var fr := 80.0 * U * ts
	var base := Color(1.0, 0.85, 0.3) if locked else Color(1.0, 0.35, 0.3)
	draw_circle(fc, fr, Color(base, (0.5 if held else 0.28) * op))
	draw_arc(fc, fr, 0.0, TAU, 40, Color(1.0, 0.75, 0.6, 0.9 * op), 3.0 * U, true)
	draw_arc(fc, fr * 0.72, 0.0, TAU, 32, Color(1, 1, 1, 0.25 * op), 2.0 * U, true)
	_txt(T("fire"), fc, 26.0 * ts, Color(1, 1, 1, 0.95 * op + 0.05), 1, 4.0)
	if touch_mode:
		var jc := _joy_idle()
		if joy_id != -99:
			jc = joy_origin
		var jr := 80.0 * U * ts
		draw_circle(jc, jr, Color(0.3, 0.8, 1.0, 0.16 * op))
		draw_arc(jc, jr, 0.0, TAU, 40, Color(0.5, 0.95, 1.0, 0.7 * op), 3.0 * U, true)
		draw_circle(jc + _touch_dir() * jr * 0.7, 34.0 * U * ts, Color(0.6, 0.95, 1.0, 0.7 * op))


# ---------------------------------------------------------------
# CAMADA DE EFEITOS ADITIVOS (lasers, partículas, ondas)
# ---------------------------------------------------------------
func _muzzle(side: float) -> Vector2:
	return Vector2(S.x * 0.5 + side * S.x * 0.30, S.y - 40.0 * K)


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
				fx.draw_line(m.lerp(target, f_tail), m.lerp(target, f_tip), Color(0.2, 0.9, 1.0, 0.35), 14.0 * K, true)
				fx.draw_line(m.lerp(target, f_tail), m.lerp(target, f_tip), Color(0.85, 1.0, 1.0, 1.0), 4.0 * K, true)
		if muzzle_t > 0.0:
			for side in [-1.0, 1.0]:
				fx.draw_circle(_muzzle(side), 30.0 * K * muzzle_t / 0.1, Color(0.5, 1.0, 1.0, 0.7))
	for r in rings:
		var col: Color = r["col"]
		fx.draw_arc(r["p"], r["r"], 0.0, TAU, 48, Color(col, clampf(float(r["life"]) / float(r["m"]), 0.0, 1.0)), r["w"], true)
	for p in particles:
		var col2: Color = p["col"]
		var al := clampf(float(p["life"]) / float(p["m"]), 0.0, 1.0)
		fx.draw_circle(p["p"], float(p["size"]) * (0.4 + 0.6 * al), Color(col2, al))
