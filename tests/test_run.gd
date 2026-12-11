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

	print("== tropas: cada batalha tem tipo, força pela camada e a peça da tropa")
	var bad_troop := 0
	var over_budget := 0
	var no_sig := 0
	var too_big := 0
	var kinds := {}
	var avg := []
	for layer in run.LAYERS:
		avg.append([0, 0])
	for k in 40:
		run.new_run()
		for layer in run.LAYERS:
			for nd in run.data.map[layer]:
				if not nd.kind in ["battle", "elite"]:
					continue
				var troop: String = nd.get("troop", "")
				kinds[troop] = true
				if not run.TROOPS.has(troop) or (nd.kind == "elite") != (troop == "guarda"):
					bad_troop += 1
					continue
				var mat: int = run.material(nd.enemy)
				if mat > run.budget(layer, nd.kind):
					over_budget += 1
				var sig: int = run.TROOPS[troop][3]
				if troop == "guarda" and layer >= 5:
					sig = RemorseGame.QUEEN
				if sig > 0 and run.budget(layer, nd.kind) - 2 >= run.VALUE[sig] and not sig in nd.enemy:
					no_sig += 1
				if nd.enemy.size() > run.MAX_ARMY or nd.enemy.count(RemorseGame.PAWN) > 8:
					too_big += 1
				if nd.kind == "battle":
					avg[layer][0] += mat
					avg[layer][1] += 1
	check(bad_troop == 0, "toda batalha tem tropa (elite = Guarda Cinzenta)")
	check(over_budget == 0, "nenhuma tropa passa do orçamento da camada")
	check(no_sig == 0, "a peça da tropa sempre vem quando cabe")
	check(too_big == 0, "tropas cabem no tabuleiro (até 15 peças, até 8 peões)")
	check(kinds.size() >= 5, "os tipos de tropa variam (%d tipos em 40 campanhas)" % kinds.size())
	var curve := []
	var rising := true
	for layer in run.LAYERS:
		var m: float = float(avg[layer][0]) / maxf(1, avg[layer][1])
		curve.append(snappedf(m, 0.1))
		if layer > 0 and m < curve[layer - 1] - 0.01:
			rising = false
	print("    força média por camada: ", curve)
	check(rising, "a força média sobe a cada camada")

	# devolve o save do jogador como estava
	run.data = {}
	if had_save:
		var f := FileAccess.open(run.PATH, FileAccess.WRITE)
		f.store_buffer(backup)
	elif FileAccess.file_exists(run.PATH):
		DirAccess.remove_absolute(saved_path)
	print("RESULTADO: ", "TUDO OK" if fails == 0 else "%d FALHAS" % fails)
	quit(1 if fails > 0 else 0)
