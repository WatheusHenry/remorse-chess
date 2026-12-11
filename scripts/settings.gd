extends Node
## Autoload "Settings": preferências do jogador, salvas em user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

var guilty_give_check := false
var sound_on := true
var volume := 0.8           ## efeitos
var music_on := true
var music_volume := 0.6
var fullscreen := false
var crt := true            ## filtro de TV antiga (VHS/CRT)
var crt_strength := 1.0    ## intensidade do filtro: 0.25 (sutil) a 2.0 (exagerado)
var shake := true          ## tremor de tela nas capturas

# última configuração de partida
var vs_ai := true
var ai_level := 1        ## 0 fácil, 1 médio, 2 difícil
var human_color := 0     ## 0 brancas, 1 pretas, 2 sorteio
var onboarded := false   ## já viu o tutorial da primeira partida


func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		guilty_give_check = cf.get_value("rules", "guilty_give_check", guilty_give_check)
		sound_on = cf.get_value("audio", "sound_on", sound_on)
		volume = cf.get_value("audio", "volume", volume)
		music_on = cf.get_value("audio", "music_on", music_on)
		music_volume = cf.get_value("audio", "music_volume", music_volume)
		fullscreen = cf.get_value("video", "fullscreen", fullscreen)
		crt = cf.get_value("video", "crt", crt)
		crt_strength = cf.get_value("video", "crt_strength", crt_strength)
		shake = cf.get_value("video", "shake", shake)
		vs_ai = cf.get_value("match", "vs_ai", vs_ai)
		ai_level = cf.get_value("match", "ai_level", ai_level)
		human_color = cf.get_value("match", "human_color", human_color)
		onboarded = cf.get_value("misc", "onboarded", onboarded)
	_apply()


func set_value(key: String, value) -> void:
	set(key, value)
	_apply()
	var cf := ConfigFile.new()
	cf.set_value("rules", "guilty_give_check", guilty_give_check)
	cf.set_value("audio", "sound_on", sound_on)
	cf.set_value("audio", "volume", volume)
	cf.set_value("audio", "music_on", music_on)
	cf.set_value("audio", "music_volume", music_volume)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("video", "crt", crt)
	cf.set_value("video", "crt_strength", crt_strength)
	cf.set_value("video", "shake", shake)
	cf.set_value("match", "vs_ai", vs_ai)
	cf.set_value("match", "ai_level", ai_level)
	cf.set_value("match", "human_color", human_color)
	cf.set_value("misc", "onboarded", onboarded)
	cf.save(PATH)
	changed.emit()


func _apply() -> void:
	var w := get_window()
	if fullscreen and w.mode != Window.MODE_FULLSCREEN:
		w.mode = Window.MODE_FULLSCREEN
	elif not fullscreen and w.mode == Window.MODE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			set_value("fullscreen", not fullscreen)
		elif event.keycode == KEY_M:
			set_value("sound_on", not sound_on)
