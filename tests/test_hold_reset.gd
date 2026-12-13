extends SceneTree
## Testes do "segurar R para reiniciar": godot --headless --path . -s tests/test_hold_reset.gd
## Partida livre (segurar pouco não faz nada, segurar até o fim recomeça, pausa bloqueia),
## batalha da campanha e mapa (volta à escolha de nova campanha, com poder novo, sem fragmentos).

var fails := 0
var run


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		fails += 1
		print("  FALHOU  ", msg)


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)   # os autoloads entram depois do _initialize


func _wait(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _key(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_R
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await process_frame


## Segura R por `sec` segundos de tempo real e solta.
func _hold(sec: float) -> void:
	await _key(true)
	await _wait(sec)
	await _key(false)


func _sq(name: String) -> int:
	return RemorseGame.sq("abcdefgh".find(name[0]), int(name[1]) - 1)


func _play(scene, from: String, to: String) -> void:
	for m in scene.game.legal_moves(_sq(from)):
		if m.to == _sq(to):
			scene._commit(m)
			break
	while not scene.move_fx.is_empty():
		await process_frame


func _scene(path: String):
	change_scene_to_file(path)
	await scene_changed
	return current_scene


func _check_free() -> void:
	print("== partida livre")
	var scene = await _scene("res://scenes/game.tscn")
	scene.ai_color = -1
	await _play(scene, "e2", "e4")
	check(scene.game.move_log.size() == 1, "lance feito antes de reiniciar")

	await _hold(0.3)
	check(scene.game.move_log.size() == 1, "segurar pouco não reinicia")
	await _wait(0.4)
	check(scene.hold_reset.progress() == 0.0, "soltar antes do fim esvazia a placa")

	scene._open_pause()
	await _key(true)
	await _wait(0.4)
	check(scene.hold_reset.progress() == 0.0, "com a pausa aberta, R é ignorado")
	await _key(false)
	scene._close_pause()
	await process_frame

	await _key(true)
	await _wait(0.45)
	check(scene.hold_reset.progress() > 0.3, "a placa enche enquanto R está apertado")
	await _wait(0.6)
	check(scene.game.move_log.is_empty(), "segurar até o fim recomeça a partida")
	check(current_scene == scene, "na partida livre fica na mesma tela")
	await _wait(1.0)
	check(scene.game.move_log.is_empty() and scene.hold_reset.progress() == 0.0,
		"continuar segurando depois de reiniciar não reinicia de novo")
	await _key(false)

	await _play(scene, "e2", "e4")
	await _hold(1.1)
	check(scene.game.move_log.is_empty(), "solta e segura de novo: reinicia outra vez")


## Botões do painel aberto na tela atual (procura em todos os filhos).
func _buttons(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_buttons(c))
	return out


## Segura R até trocar de tela e confere que caiu na escolha de nova campanha.
func _hold_to_picker(seed_before: int) -> Array:
	await _key(true)
	await _wait(1.1)
	await scene_changed
	await _key(false)
	await _wait(0.5)   # a cortina da troca de tela ignora cliques até abrir
	check(current_scene.scene_file_path == "res://scenes/menu.tscn", "volta ao menu")
	check(run.data.seed == seed_before and run.has_save(), "a run antiga só sai quando o novo poder é escolhido")
	var names := {}
	for key in MemoryBook.POWERS:
		names[MemoryBook.POWERS[key][0]] = key
	var picks := _buttons(current_scene).filter(func(b): return names.has(b.text))
	var expected := mini(3, run.memory.powers().size())
	check(picks.size() == expected, "a escolha de nova campanha abre sozinha com %d poderes sorteados" % expected)
	return [picks, names]


func _check_campaign() -> void:
	print("== campanha: R na batalha")
	var powers: Array = run.memory.powers()
	run.new_run(powers[0] if not powers.is_empty() else "")
	var seed0: int = run.data.seed
	var shards0: int = run.memory.shards

	var scene = await _scene("res://scenes/game.tscn")
	check(scene.run_mode, "batalha da campanha aberta")
	scene.ai_color = -1
	await _play(scene, "e2", "e4")
	var found: Array = await _hold_to_picker(seed0)
	var picks: Array = found[0]
	if not picks.is_empty():
		var chosen: String = found[1][picks[-1].text]
		picks[-1].pressed.emit()
		await scene_changed
		scene = current_scene
		check(run.data.seed != seed0, "escolher o poder começa uma run nova")
		check(run.data.power == chosen, "a run nova usa o poder escolhido agora (%s)" % chosen)
		check(scene.scene_file_path == "res://scenes/game.tscn" and scene.run_mode \
			and scene.game.move_log.is_empty(), "e segue para a primeira batalha")
		check(run.memory.shards == shards0, "abandonar não conta como derrota nem dá fragmentos")
		check(run.data.outcome == "", "a run nova começa sem resultado")

	print("== campanha: R no mapa e Voltar")
	var seed1: int = run.data.seed
	scene = await _scene("res://scenes/run_map.tscn")
	await _wait(0.2)
	if scene.layer_overlay != null:
		scene._close_overlay()
		await process_frame
	await _hold_to_picker(seed1)
	var back := _buttons(current_scene).filter(func(b): return b.text == "Voltar")
	check(back.size() == 1, "a escolha tem Voltar")
	if back.size() == 1:
		back[0].pressed.emit()
		await process_frame
		check(run.has_save() and run.data.seed == seed1, "Voltar mantém a run antiga salva")


func _run() -> void:
	var settings = root.get_node("Settings")
	run = root.get_node("Run")
	var onboarded: bool = settings.onboarded
	settings.onboarded = true   # sem o guia da primeira partida
	var had_save := FileAccess.file_exists(run.PATH)
	var save_backup := FileAccess.get_file_as_bytes(run.PATH) if had_save else PackedByteArray()
	var memory = run.memory
	run.memory = MemoryBook.new("")

	await _check_free()
	await _check_campaign()

	await _wait(0.5)
	run.memory = memory
	run.clear()
	if had_save:
		var sf := FileAccess.open(run.PATH, FileAccess.WRITE)
		sf.store_buffer(save_backup)
		sf.close()
	settings.onboarded = onboarded
	for player in root.get_node("Music").get_children():
		player.stop()
	print("RESULTADO: ", "TUDO OK" if fails == 0 else "%d FALHA(S)" % fails)
	quit(1 if fails > 0 else 0)
