extends SceneTree
## Testes dos Impact Frames: godot --headless --path . -s tests/test_impact.gd
## Sem citar UI, Panels ou ImpactFrames pelo nome: este script compila antes dos autoloads,
## e essas classes dependem deles. Níveis: 0 captura, 1 xeque, 2 xeque-mate.
## Preferência (padrão, gravação), painel de Configurações, Fx.impact ligado/desligado e
## capturas de verdade na tela de jogo (normal, culpada, xeque, mate, durante outra animação).

var fails := 0
var settings
var fx
var _seen_impact := false
var _seen_tier := -1


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		fails += 1
		print("  FALHOU  ", msg)


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)   # os autoloads entram depois do _initialize


## Espera em tempo real (o hitstop deixa os timers comuns 20x mais lentos).
func _wait(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _move(g: RemorseGame, from: String, to: String) -> Dictionary:
	var f := RemorseGame.sq("abcdefgh".find(from[0]), int(from[1]) - 1)
	var t := RemorseGame.sq("abcdefgh".find(to[0]), int(to[1]) - 1)
	for m in g.legal_moves(f):
		if m.to == t:
			return m
	return {}


## Faz o lance pela tela (com animação) e espera pousar, anotando se houve Impact Frames.
func _play(scene, from: String, to: String) -> bool:
	var m := _move(scene.game, from, to)
	if m.is_empty():
		print("  (lance ilegal ", from, to, ")")
		return false
	_seen_impact = false
	_seen_tier = -1
	scene._commit(m)
	var start := Time.get_ticks_msec()
	while not scene.move_fx.is_empty() and Time.get_ticks_msec() - start < 3000:
		if fx.impact_active():
			_seen_impact = true
			_seen_tier = fx._impact._tier
		await process_frame
	await _wait(0.45)   # deixa a sequência de retorno terminar
	return scene.move_fx.is_empty()


func _check_settings() -> void:
	print("== preferência")
	var fresh = load("res://scripts/settings.gd").new()
	check(fresh.impact_frames == true, "Impact Frames começam ligados")
	fresh.free()

	settings.set_value("impact_frames", false)
	var cf := ConfigFile.new()
	check(cf.load(settings.PATH) == OK and cf.get_value("video", "impact_frames", true) == false,
		"desligar grava video/impact_frames em user://settings.cfg")
	var reloaded = load("res://scripts/settings.gd").new()
	root.add_child(reloaded)   # _ready lê o arquivo, como ao abrir o jogo de novo
	check(reloaded.impact_frames == false, "a escolha volta ao reabrir o jogo")
	reloaded.queue_free()
	settings.set_value("impact_frames", true)
	cf = ConfigFile.new()
	cf.load(settings.PATH)
	check(cf.get_value("video", "impact_frames", false) == true, "religar também é gravado")


func _check_panel() -> void:
	print("== painel de Configurações (menu e pausa usam o mesmo)")
	var host := Control.new()
	root.add_child(host)
	load("res://scripts/panels.gd").open_settings(host)
	var button: Button
	for b in host.find_children("*", "Button", true, false):
		if "Impact Frames" in b.text:
			button = b
	check(button != null and button.text.begins_with("[x]"), "opção aparece marcada")
	if button != null:
		button.pressed.emit()
		check(settings.impact_frames == false and button.text.begins_with("[ ]"), "clicar desliga e atualiza o texto")
		button.pressed.emit()
		check(settings.impact_frames == true, "clicar de novo liga")
	host.queue_free()
	await process_frame


func _check_fx() -> void:
	print("== Fx.impact")
	var subjects := [{"type": RemorseGame.QUEEN, "color": 0, "pos": Vector2(300, 150), "victim": false},
		{"type": RemorseGame.PAWN, "color": 1, "pos": Vector2(304, 150), "victim": true}]
	settings.set_value("impact_frames", false)
	check(not fx.impact(Vector2(320, 170), subjects) and not fx.impact_active() and Engine.time_scale == 1.0,
		"desligado: não roda nem congela o jogo")
	settings.set_value("impact_frames", true)
	check(fx.impact(Vector2(320, 170), subjects) and fx.impact_active() and Engine.time_scale < 1.0,
		"ligado: roda e congela")
	check(fx._impact.current_mode() == "dark", "começa pelo quadro escuro")
	for tier in [0, 1, 2]:
		var total: float = fx._impact.freeze_time(tier) + fx._impact.RECOVER[tier]
		check(fx._impact.freeze_time(tier) <= 0.16 and total <= 0.45, "nível %d é curto (%.2f s)" % [tier, total])
	var modes := {}
	var start := Time.get_ticks_msec()
	while fx.impact_active() and Time.get_ticks_msec() - start < 2000:
		modes[fx._impact.current_mode()] = true
		await process_frame
	check(modes.has("dark") and modes.has("light") and modes.has("recover"), "passa pelos três quadros")
	check(not fx.impact_active() and Engine.time_scale == 1.0, "termina e devolve a velocidade normal")
	fx.impact(Vector2(320, 170), subjects)
	settings.set_value("impact_frames", false)
	check(not fx.impact_active(), "desligar no meio interrompe na hora")
	await _wait(0.2)
	check(Engine.time_scale == 1.0, "o hitstop do impacto interrompido acaba sozinho")
	settings.set_value("impact_frames", true)


func _new_match():
	change_scene_to_file("res://scenes/game.tscn")
	await scene_changed
	var scene = current_scene
	scene.ai_color = -1
	return scene


func _check_game() -> void:
	print("== capturas na partida livre")
	var scene = await _new_match()
	var g: RemorseGame = scene.game
	for mv in [["e2", "e4"], ["d7", "d5"]]:
		await _play(scene, mv[0], mv[1])
	check(not _seen_impact, "lance sem captura não dispara impacto")
	check(await _play(scene, "e4", "d5") and _seen_impact and _seen_tier == 0,
		"captura normal dispara Impact Frames")
	check(g.board[RemorseGame.sq(3, 4)].guilty and Engine.time_scale == 1.0,
		"a regra de culpa segue igual e o jogo volta à velocidade normal")
	# dama preta captura o peão culpado de d5
	check(await _play(scene, "d8", "d5") and _seen_impact, "captura de peça culpada também dispara")

	print("== desligado")
	settings.set_value("impact_frames", false)
	scene = await _new_match()
	for mv in [["e2", "e4"], ["d7", "d5"]]:
		await _play(scene, mv[0], mv[1])
	check(await _play(scene, "e4", "d5") and not _seen_impact, "desligado: a captura não mostra Impact Frames")
	check(scene.game.board[RemorseGame.sq(3, 4)] != null and Engine.time_scale == 1.0,
		"a captura acontece normalmente, com o hitstop antigo")
	settings.set_value("impact_frames", true)

	print("== xeque e xeque-mate")
	scene = await _new_match()
	for mv in [["e2", "e4"], ["e7", "e5"], ["f1", "c4"], ["b8", "c6"], ["d1", "h5"], ["g8", "f6"]]:
		await _play(scene, mv[0], mv[1])
	check(await _play(scene, "h5", "f7") and _seen_tier == 2, "Dxf7# usa o nível de mate")
	check(scene.game.result.begins_with("Xeque"), "a partida termina em mate como antes")
	scene = await _new_match()
	for mv in [["e2", "e4"], ["e7", "e5"], ["d1", "h5"], ["b8", "c6"]]:
		await _play(scene, mv[0], mv[1])
	check(await _play(scene, "h5", "f7") and _seen_tier == 1 and scene.game.result == "",
		"Dxf7+ usa o nível de xeque")

	print("== captura feita pela IA")
	scene = await _new_match()
	scene.ai_color = RemorseGame.BLACK
	scene.ai_level = 0
	var ai_hit := false
	for i in 14:
		if scene.game.result != "":
			break
		# brancas oferecem peças: lance sem captura para uma casa atacada pelas pretas
		var offer := {}
		var any := {}
		for m in scene.game.all_legal_moves(RemorseGame.WHITE):
			if m.capture >= 0:
				continue
			any = m
			if scene.game.is_attacked(m.to, RemorseGame.BLACK):
				offer = m
		var mine: Dictionary = offer if not offer.is_empty() else any
		if mine.is_empty():
			break
		_seen_impact = false
		scene._commit(mine)
		var t0 := Time.get_ticks_msec()
		var before_ply: int = scene.game.ply
		while (scene.game.ply == before_ply or not scene.move_fx.is_empty()) and Time.get_ticks_msec() - t0 < 6000:
			if fx.impact_active():
				_seen_impact = true
			await process_frame
		if "x" in str(scene.game.move_log[-1]):   # notação do lance da IA marca captura com "x"
			ai_hit = true
			check(_seen_impact, "captura da IA dispara Impact Frames")
			break
	check(ai_hit, "a IA chegou a capturar (cenário válido)")
	if not ai_hit:
		print("  (lances: ", scene.game.move_log, ")")
	await _wait(0.4)

	print("== captura na campanha")
	var run = root.get_node("Run")
	var had_save := FileAccess.file_exists(run.PATH)
	var save_backup := FileAccess.get_file_as_bytes(run.PATH) if had_save else PackedByteArray()
	var memory = run.memory
	run.memory = MemoryBook.new("")
	run.new_run()
	change_scene_to_file("res://scenes/game.tscn")
	await scene_changed
	scene = current_scene
	check(scene.run_mode, "tela de batalha da campanha")
	scene.ai_color = -1
	var run_hit := false
	for i in 40:
		if scene.game.result != "":
			break
		var all: Array = scene.game.all_legal_moves(scene.game.turn)
		var caps := all.filter(func(m): return m.capture >= 0)
		var mv: Dictionary = caps[0] if not caps.is_empty() else all.pick_random()
		_seen_impact = false
		scene._commit(mv)
		var t0 := Time.get_ticks_msec()
		while not scene.move_fx.is_empty() and Time.get_ticks_msec() - t0 < 3000:
			if fx.impact_active():
				_seen_impact = true
			await process_frame
		if mv.capture >= 0:
			run_hit = true
			check(_seen_impact, "captura na campanha dispara Impact Frames")
			break
	check(run_hit, "houve captura na batalha da campanha")
	await _wait(0.4)
	run.memory = memory
	run.clear()
	if had_save:
		var sf := FileAccess.open(run.PATH, FileAccess.WRITE)
		sf.store_buffer(save_backup)
		sf.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(run.PATH))

	print("== captura cortada por outro lance")
	scene = await _new_match()
	for mv in [["e2", "e4"], ["d7", "d5"]]:
		await _play(scene, mv[0], mv[1])
	scene._commit(_move(scene.game, "e4", "d5"))
	var start := Time.get_ticks_msec()
	while not fx.impact_active() and Time.get_ticks_msec() - start < 2000:
		await process_frame
	check(fx.impact_active(), "impacto em andamento")
	scene._commit(_move(scene.game, "d8", "d5"))   # o próximo lance corta a animação
	await _wait(0.7)
	check(scene.move_fx.is_empty() and Engine.time_scale == 1.0 and not fx.impact_active(),
		"lances seguidos não travam o jogo")


func _run() -> void:
	settings = root.get_node("Settings")
	fx = root.get_node("Fx")
	var cfg_path: String = settings.PATH
	var had_cfg := FileAccess.file_exists(cfg_path)
	var backup := FileAccess.get_file_as_bytes(cfg_path) if had_cfg else PackedByteArray()
	var onboarded: bool = settings.onboarded
	var impact: bool = settings.impact_frames
	settings.onboarded = true   # sem o guia da primeira partida

	_check_settings()
	await _check_panel()
	await _check_fx()
	await _check_game()

	settings.onboarded = onboarded
	settings.impact_frames = impact
	if had_cfg:
		var f := FileAccess.open(cfg_path, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))
	for player in root.get_node("Music").get_children():
		player.stop()
	print("RESULTADO: ", "TUDO OK" if fails == 0 else "%d FALHA(S)" % fails)
	quit(1 if fails > 0 else 0)
