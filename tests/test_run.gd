extends SceneTree
## Testes da campanha (autoload Run): godot --headless --path . -s tests/test_run.gd

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		fails += 1
		print("  FALHOU  ", msg)


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)   # os autoloads entram depois do _initialize


func _run() -> void:
	var run = root.get_node("Run")
	var saved_path: String = ProjectSettings.globalize_path(run.PATH)
	var had_save := FileAccess.file_exists(run.PATH)
	var backup := FileAccess.get_file_as_bytes(run.PATH) if had_save else PackedByteArray()

	print("== retirada nao pula o inimigo")
	run.new_run()
	var d: Dictionary = run.data
	var first: Array = []
	for i in d.map[0].size():
		first.append(i)
	d.map[0][0].kind = "battle"
	d.map[0][0].enemy = [RemorseGame.PAWN]
	run.start_battle(0, 0)
	var survivors: Array = []
	for u in d.army:
		survivors.append({"uid": u.uid, "type": u.type, "guilty": u.guilty})
	run.end_battle("draw", survivors)
	check(d.pos == [-1, 0], "continua no acampamento depois de recuar")
	check(not d.map[0][0].done, "a batalha não conta como feita")
	check(run.reachable(0, 0), "a mesma batalha continua disponível")
	var others_open := false
	for i in first:
		if i != 0 and run.reachable(0, i):
			others_open = true
	check(not others_open, "não dá para trocar de caminho: o inimigo barra")
	check(d.reward.is_empty() and d.wins == 0, "sem recompensa nem vitória")

	print("== vencer libera o caminho")
	run.start_battle(0, 0)
	run.end_battle("win", survivors)
	check(d.pos == [0, 0], "avança para a batalha vencida")
	check(d.map[0][0].done, "batalha marcada como feita")
	check(d.blocked.is_empty(), "caminho liberado")
	var next_open := false
	for j in d.map[0][0].links:
		if run.reachable(1, j):
			next_open = true
	check(next_open, "a próxima camada abre")

	print("== empate no chefe tambem nao avanca")
	var last: int = d.map.size() - 1
	d.pos = [last - 1, 0]
	run.start_battle(last, 0)
	run.end_battle("draw", survivors)
	check(d.outcome == "" and d.pos == [last - 1, 0], "chefe continua esperando")

	# devolve o save do jogador como estava
	run.data = {}
	if had_save:
		var f := FileAccess.open(run.PATH, FileAccess.WRITE)
		f.store_buffer(backup)
	elif FileAccess.file_exists(run.PATH):
		DirAccess.remove_absolute(saved_path)
	print("RESULTADO: ", "TUDO OK" if fails == 0 else "%d FALHAS" % fails)
	quit(1 if fails > 0 else 0)
