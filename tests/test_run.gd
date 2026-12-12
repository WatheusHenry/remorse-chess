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


## As placas têm 90 px de largura. Acima de cada destino ficam o desenho e a seta.
func _valid_layout(map: Array) -> bool:
	var previous_top := MapLayout.CAMP.y
	var previous_bottom := MapLayout.CAMP.y
	for row in map:
		var top: float = row[0].point.y
		var bottom := top
		var left := -INF
		for node in row:
			var p: Vector2 = node.point
			if p.x < 45 or p.x > MapLayout.SIZE.x - 45 or p.x - left < 100:
				return false
			left = p.x
			top = minf(top, p.y)
			bottom = maxf(bottom, p.y)
		if row.size() > 1 and bottom - top < 30:
			return false
		var clearance := MapLayout.TOP if row[0].kind == "boss" else 68
		if previous_top - bottom < 90 or MapLayout.CAMP.y - (previous_bottom - top) < clearance:
			return false
		previous_top = top
		previous_bottom = bottom
	return true


func _clear_trails(scene, map: Array) -> bool:
	scene._build_trails()
	for trail in scene._trails:
		for layer in [trail.from[0], trail.to[0]]:
			if layer < 0:
				continue
			for i in map[layer].size():
				if [layer, i] in [trail.from, trail.to]:
					continue
				var icon: Rect2 = scene._node_rect(layer, i, 0.0)
				var plate: Rect2 = scene._caption_rect(layer, i, 0.0)
				for dot in trail.dots:
					if icon.has_point(dot) or (layer == trail.to[0] and plate.has_point(dot)):
						return false
	return true


## Confere as escolhas de cada posição, inclusive as das duas alas.
func _check_routes(run) -> void:
	var rng := RandomNumberGenerator.new()
	var scene = load("res://scenes/run_map.tscn").instantiate()
	var bad_trails := 0
	var bad_layout := 0
	var bad_start := 0
	var opening_armies := {}
	var dead_ends := 0
	var no_battle := 0
	var no_chapel := 0
	var no_support := 0
	var orphans := 0
	for k in 1000:
		rng.seed = k
		run.data.seed = k
		run._gen_map(rng)
		var map: Array = run.data.map
		if not _clear_trails(scene, map):
			bad_trails += 1
		if not _valid_layout(map):
			bad_layout += 1
		var opening: Dictionary = map[0][0]
		opening_armies[str(opening.enemy)] = true
		if map[0].size() != 1 or opening.kind != "battle" or opening.ai != 0 \
				or run.material(opening.enemy) != run.BUDGET[0] or opening.links.size() != map[1].size():
			bad_start += 1
		var last_support := -1
		for layer in run.LAYERS:
			var targets: Array = map[layer + 1]
			var reached := {}
			var support_for_all := true
			for node in map[layer]:
				var options := {}
				for j in node.links:
					reached[j] = true
					options[targets[j].kind] = true
				if layer == run.LAYERS - 1:
					if node.links != [0] or targets[0].kind != "boss":
						dead_ends += 1
					continue
				if node.links.size() < 2 or node.links[0] == node.links[1]:
					dead_ends += 1
				if not options.has("battle"):
					no_battle += 1
				if layer == run.LAYERS - 2 and not options.has("chapel"):
					no_chapel += 1
				if not options.keys().any(func(kind): return kind in run.STOPS):
					support_for_all = false
			orphans += targets.size() - reached.size()
			if support_for_all and layer < run.LAYERS - 1:
				if layer + 1 - last_support > 3:
					no_support += 1
				last_support = layer + 1
	scene.free()
	check(bad_trails == 0, "trilhas desviam dos demais ícones e placas")
	check(bad_layout == 0, "destinos em alturas distintas, separados e visíveis de cada origem")
	check(bad_start == 0, "abertura fácil com todos os caminhos seguintes disponíveis")
	check(opening_armies.size() > 1, "o inimigo inicial varia entre campanhas")
	check(dead_ends == 0, "duas ou mais saídas até a última camada, depois o chefe")
	check(orphans == 0, "todos os destinos têm entrada")
	check(no_battle == 0, "sempre há batalha comum como alternativa à elite ou parada")
	check(no_support == 0, "no máximo duas lutas obrigatórias entre oportunidades de apoio")
	check(no_chapel == 0, "qualquer rota permite visitar a capela antes do chefe")


func _check_rewards(run) -> void:
	run.new_run()
	seed(42)
	for kind in ["battle", "elite"]:
		var offered := 0
		var valid := true
		var pool := [run.N, run.B, run.R, run.Q] if kind == "elite" else [run.P, run.N, run.B, run.R]
		for i in 10000:
			var reward: Array = run._roll_reward(kind)
			if reward.is_empty():
				continue
			offered += 1
			if reward.size() != 1 or reward[0] not in pool:
				valid = false
		check(valid, "%s oferece no máximo uma peça do grupo certo" % kind)
		check(absi(offered - run.RECRUIT_CHANCE[kind] * 100) < 300,
			"%s ofereceu um recruta em %d de 10000 sorteios" % [kind, offered])

	var d: Dictionary = run.data
	var size: int = d.army.size()
	d.reward = [run.B, run.R, run.P]
	run.save()
	check(run.load_save() and run.data.reward == [run.B], "oferta antiga mantém apenas a primeira peça")
	run.take_reward(run.R)
	check(run.data.army.size() == size and run.reward_pending(), "não aceita peça fora da oferta")
	run.take_reward(run.B)
	run.take_reward(run.B)
	check(run.data.army.size() == size + 1 and run.data.army.back().type == run.B
		and not run.reward_pending(), "recruta a peça uma única vez")

	while not run.army_full():
		run._add_unit(run.P)
	run.data.map[0][0].kind = "elite"
	run.end_battle("win", run.data.army)
	check(run.load_save() and run.data.reward.is_empty() and run.reward_pending(),
		"exército cheio recebe o resumo da vitória sem recruta, mesmo após carregar")
	check(run.data.last_report.gold >= 8 and not run.data.relic_offer.is_empty(),
		"vitória sem recruta preserva ouro e relíquias da elite")
	run.take_reward(0)
	check(run.load_save() and not run.reward_pending() and not run.data.relic_offer.is_empty(),
		"fechar o resumo mantém a relíquia e não repete a vitória")


## Abre a visita pelo save, executa uma ação e sai pelo botão do painel.
func _check_visits(run) -> void:
	for kind in ["chapel", "shop", "tavern", "grave"]:
		run.new_run()
		run.end_battle("win", run.data.army)
		run.take_reward(0)
		run.mark_seen("first_guilt")
		run.mark_seen("first_fallen")
		run.data.gold = 10
		var stop: Dictionary = run.data.map[1][0]
		stop.kind = kind
		match kind:
			"shop":
				stop.stock = [run.N, run.Q, run.P]
				stop.relic = "agua_benta"
			"tavern": stop.recruits = [run.N, run.P]
			"chapel": run.data.army[1].guilty = true
			"grave": run.data.fallen.append(run.data.army.pop_back())
		run.visit(1, 0)
		check(run.load_save(), "retoma a visita em " + kind)
		change_scene_to_file("res://scenes/run_map.tscn")
		await scene_changed
		await create_timer(0.35).timeout
		var layer: Control = current_scene.layer_overlay
		var panels := layer.find_children("*", "PanelContainer", true, false)
		if panels.is_empty() or panels[0].get_script() != load("res://scripts/stop_panel.gd"):
			check(false, "moldura da parada " + kind)
			continue
		var panel = panels[0]
		check(panel.kind == kind and root.get_visible_rect().encloses(panel.get_global_rect()),
			"moldura de %s cabe na tela" % kind)
		var buttons: Array = panel.find_children("*", "Button", true, false)
		if kind == "shop":
			check(buttons.size() == 6 and buttons[1].disabled, "mercado desativa a dama cara")
		buttons[0].pressed.emit()
		await process_frame
		match kind:
			"shop":
				check(panel.gold == 4 and run.visit_node().stock == [run.Q, run.P],
					"compra atualiza saldo e estoque na mesma moldura")
			"tavern": check(run.data.army.back().guilty, "recruta grátis chega com culpa")
			"chapel": check(run.guilty_units().is_empty(), "oração absolve o exército")
			"grave": check(run.data.fallen.is_empty(), "revive a peça escolhida")
		buttons = panel.find_children("*", "Button", true, false)
		if kind != "shop":
			check(buttons.size() == 1 and run.visit_node().used, "ação única em " + kind)
		buttons.back().pressed.emit()
		check(run.visit_node().is_empty() and current_scene.layer_overlay == null,
			"seguir viagem fecha a visita em " + kind)


func _check_memory(run) -> void:
	var path := "user://test-memory-%d.cfg" % Time.get_ticks_usec()
	run.memory = MemoryBook.new(path)
	run.new_run("undo", true)
	check(run.data.power == "" and run.data.army.size() == 7 and not "contrato" in run.available_relics(),
		"perfil novo começa com a guarda e só os poderes básicos")
	run.data.wins = 2
	run.end_battle("loss", run.data.army)
	var book := MemoryBook.new(path)
	check(book.shards == 3 and book.award(run.data.seed, 2, false) == 0, "derrota paga uma vez e persiste")
	check(not book.unlock("undo") and book.unlock("sacrifice") and not book.unlock("sacrifice"),
		"compra exige saldo e não se repete")
	run.memory = MemoryBook.new(path)
	run.new_run("sacrifice")
	check(run.memory.shards == 0 and run.data.power == "sacrifice", "poder desbloqueado na próxima campanha")
	run.start_battle(run.LAYERS, 0)
	run.end_battle("win", run.data.army)
	check(run.memory.shards == 6 and run.load_save() and run.memory.shards == 6, "chefe concede bônus uma vez")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	run.memory = MemoryBook.new("")
	run.memory.owned = MemoryBook.UNLOCKS.keys()
	run.new_run("pardon", true)
	check(run.data.army.size() == 11 and run.army_strength() == 14 and run.available_relics().size() == 12,
		"legião troca a torre por cinco peões sem aumentar a força")
	run.data.erase("power")
	run.data.erase("powers")
	run.data.erase("unlocks")
	run.save()
	check(run.load_save() and run.choose_power("decree") and not run.choose_power("pardon"),
		"campanha antiga aceita a escolha do poder uma única vez")


func _check_road(run) -> void:
	var found := {}
	var valid := true
	var rng := RandomNumberGenerator.new()
	for k in 100:
		rng.seed = k
		run._gen_map(rng)
		var extras := []
		var arenas := 0
		for row in run.data.map:
			for node in row:
				if node.kind in run.EXTRA_STOPS:
					found[node.kind] = true
					valid = valid and not node.kind in extras
					extras.append(node.kind)
				if node.kind == "arena":
					arenas += 1
					valid = valid and node.ai == 1 and not node.enemy.is_empty()
		valid = valid and extras.size() == 3 and arenas == 1
	check(valid and found.size() == run.EXTRA_STOPS.size(), "três paradas especiais distintas e uma arena por mapa")
	for kind in run.EXTRA_STOPS:
		run.new_run("pardon")
		run.end_battle("win", run.data.army)
		run.take_reward(0)
		run.data.map[1][0].kind = kind
		run.data.gold = 10
		run.visit(1, 0)
		var options := Roadside.choices(run)
		check(run.load_save() and not options.is_empty() and Roadside.choices(run) == options, kind + " mantém opções no save")
		if options.is_empty():
			continue
		var choice = options[0][0]
		check(Roadside.act(run, "inexistente") == "" and Roadside.act(run, choice) != ""
			and run.load_save() and Roadside.act(run, choice) == "", kind + " valida a escolha e impede repetição")
		match kind:
			"altar": check(run.data.fallen.size() == 1 and run.data.relics.size() == 1, "troca soldado por relíquia")
			"forge": check(run.unit_by_uid(choice).tempered and run.data.gold == 6, "têmpera salva no soldado")
			"oracle":
				run.leave_visit()
				run.start_battle(2, 0)
				run.battle_node().kind = "arena"
				run.end_battle("win", run.data.army)
				check(run.has_relic(choice) and not choice in run.data.relic_offer and run.data.relic_offer.size() == 2
					and run.data.last_report.gold >= 12 and run.data.reward.is_empty(), "arena cumpre a promessa e oferece relíquias distintas")
			"dice": check(run.data.gold in [8, 12], "aposta ganha ou perde apenas o valor escolhido")
			"library": check(run.data.power == choice, "biblioteca troca o poder")
			"camp": check(run.data.army.any(func(u): return u.get("tempered", false)), "treino aplica têmpera")
	run.new_run()
	run.data.relics = ["livro", "coroa", "contrato", "moeda"]
	run.end_battle("win", run.data.army.slice(0, 6), 1)
	check(run.data.last_report.gold in [15, 17, 19], "contrato dobra a vitória e a moeda antes dos bônus de baixas e captura")


func _check_bishop_carryover(run) -> void:
	var battle := load("res://scenes/game.tscn") as PackedScene
	run.new_run()
	run.battle_node().enemy = [run.P]
	var scene = battle.instantiate()
	scene._setup_run_battle()
	var g: RemorseGame = scene.game
	# O bispo em c1 captura o último soldado em a3 e vence antes de se absolver.
	g.board[16] = g.board[52]
	g.board[52] = null
	g.make_move(g.legal_moves(2).filter(func(m): return m.to == 16).front())
	check(not g.result.is_empty() and g.board[16].guilty, "bispo termina a batalha culpado")
	run.end_battle("win", scene._survivors())
	scene.free()
	run.take_reward(0)
	run.start_battle(1, 1)
	check(run.load_save() and run.data.army[1].guilty, "culpa do bispo persiste até a próxima batalha")
	run.battle_node().power = "excomunhao"
	scene = battle.instantiate()
	scene._setup_run_battle()
	g = scene.game
	g.make_move(g.legal_moves(12).front())
	check(g.board[2].guilty and g.pending.is_empty(), "Excomunhão impede a autoabsolvição herdada")
	scene.free()
	run.battle_node().erase("power")

	scene = battle.instantiate()
	scene._setup_run_battle()
	g = scene.game
	check(g.board[2].guilty and g.absolving_ids().has(g.board[2].id), "bispo já entra em autoabsolvição")
	g.make_move(g.legal_moves(12).front())
	check(not g.board[2].guilty and ["absolved", 2] in g.effect_at,
		"bispo se absolve ao fim do primeiro lance mesmo quando um peão se move")
	g.undo()
	check(g.board[2].guilty and g.absolving_ids().has(g.board[2].id), "desfazer restaura a autoabsolvição")
	g.make_move(g.legal_moves(12).front())
	run.end_battle("draw", scene._survivors())
	check(run.load_save() and not run.data.army[1].guilty, "a culpa não volta após a retirada")
	scene.free()


func _check_boons() -> void:
	var g := RemorseGame.new()
	g.clear_board()
	g._spawn(4, g.KING, g.WHITE)
	g._spawn(60, g.KING, g.BLACK)
	g._spawn(0, g.ROOK, g.WHITE, true)
	g._spawn(8, g.PAWN, g.BLACK)
	g._spawn(16, g.PAWN, g.BLACK)
	g.boons.coroa = true
	var capture := g.legal_moves(0).filter(func(m): return m.to == 8)
	check(capture.size() == 1 and g.blocked_captures(0).is_empty(), "coroa habilita a captura com culpa")
	if capture.is_empty():
		return
	g.make_move(capture[0])
	check(g.boons.has("blood_used") and g.clone().blocked_captures(8).has(16), "IA vê a carga consumida")
	g.undo()
	check(not g.boons.has("blood_used") and g.board[0].guilty, "desfazer restaura a coroa")
	g.board[0].tempered = true
	g.board[0].guilty = false
	g.make_move(capture[0])
	check(not g.board[8].guilty and not g.board[8].tempered, "têmpera dispensa culpa na primeira captura")
	g.boons.esperanca = true
	g.board[8].guilty = true
	g.refresh_boons()
	check(not g.board[8].guilty and g.boons.has("hope_used"), "última esperança absolve os sobreviventes")
	g.reset()
	g.boons.bandeira = true
	g.board[8].guilty = true
	g.refresh_boons()
	check(not g.board[8].guilty and g.protected_piece(g.board[8]), "bandeira protege os peões")
	for i in range(9, 14):
		g.board[i] = null
	check(not g.protected_piece(g.board[8]), "bandeira perde efeito abaixo de quatro peões")


func _check_powers(run) -> void:
	var settings = root.get_node("Settings")
	var original: bool = settings.onboarded
	settings.onboarded = true
	for key in MemoryBook.POWERS:
		run.new_run(key)
		run.data.army[1].guilty = true
		run.data.army[2].guilty = true
		if key == "pardon":
			run.data.relics = ["sino"]
		change_scene_to_file("res://scenes/game.tscn")
		await scene_changed
		var scene = current_scene
		var g: RemorseGame = scene.game
		var target: int = run.placement()[run.data.army[1].uid]
		match key:
			"pardon":
				check(scene._cast(target) and not g.board.any(func(p): return p != null and p.guilty), "perdão toca o sino")
				check(g.pending.is_empty(), "perdão cancela a autoabsolvição pendente")
			"summon":
				check(not scene._cast(target) and scene._cast(3) and g.board[3].type == run.P
					and scene._survivors().size() == 7, "convocação usa só casa livre e não persiste")
			"decree":
				check(scene._cast(12) and g.protected_piece(g.board[12]), "decreto protege o alvo")
				g.ply += 2
				check(not g.protected_piece(g.board[12]), "decreto expira no turno seguinte")
			"sacrifice":
				check(not scene._cast(4) and scene._cast(0) and scene._survivors().size() == 6
					and not g.board[target].guilty, "sacrifício poupa o rei e absolve os aliados")
			"undo":
				var before := g.board.duplicate(true)
				check(not scene._cast(-1), "não desfaz uma partida sem lances")
				scene.ai_color = -1
				scene._commit(g.legal_moves(12)[0])
				scene._finish_fx()
				scene._commit(g.all_legal_moves(g.BLACK)[0])
				scene._finish_fx()
				check(scene._cast(-1) and g.ply == 0 and g.board == before, "última ordem desfaz o turno inteiro")
		check(scene.power_used and not scene._cast(target), "uma ativação por batalha para " + key)
	settings.onboarded = original


func _check_defeat(run) -> void:
	# Evita que a primeira partida altere as preferências locais durante o teste.
	var settings = root.get_node("Settings")
	var onboarded: bool = settings.onboarded
	settings.onboarded = true
	for opening in [true, false]:
		run.new_run()
		if not opening:
			run.data.wins = 1
			run.start_battle(1, 0)
		change_scene_to_file("res://scenes/game.tscn")
		await scene_changed
		var board = current_scene.game
		board.board[12] = null   # um peão caiu
		board.result = "Xeque-mate! Pretas vencem."
		current_scene._open_end()
		check(not run.has_save(), "a derrota remove o save antes da transição")
		await create_timer(0.9).timeout
		check(current_scene.scene_file_path == "res://scenes/defeat.tscn", "derrota vai direto ao resumo")
		if current_scene.scene_file_path != "res://scenes/defeat.tscn":
			break
		var expected := ["1/10", "0", "5", "1"] if opening else ["2/10", "1", "5", "1"]
		check(current_scene._stats == expected and not run.active(), "o resumo conta os soldados sem incluir o rei")
		if opening:
			var buttons := current_scene.find_children("*", "Button", true, false)
			check(buttons.size() == 1 and buttons[0].text == "Voltar ao menu", "única ação volta ao menu")
			if not buttons.is_empty():
				buttons[0].pressed.emit()
		else:
			current_scene._time = current_scene.RETURN_TIME
		await create_timer(0.9).timeout
		check(current_scene.scene_file_path == "res://scenes/menu.tscn" and not run.has_save(),
			"volta ao menu pelo botão" if opening else "volta ao menu ao fim da contagem")
	settings.onboarded = onboarded
	for player in root.get_node("Music").get_children():
		player.stop()
	await create_timer(0.25).timeout


func _run() -> void:
	var run = root.get_node("Run")
	run.memory = MemoryBook.new("")  # não grava fragmentos no perfil do jogador
	var saved_path: String = ProjectSettings.globalize_path(run.PATH)
	var had_save := FileAccess.file_exists(run.PATH)
	var backup := FileAccess.get_file_as_bytes(run.PATH) if had_save else PackedByteArray()

	print("== campanha começa no tabuleiro")
	run.new_run()
	check(run.load_save() and run.in_opening(), "a abertura fica salva antes do primeiro lance")
	var d: Dictionary = run.data
	check(run.battle_node() == d.map[0][0] and d.wins == 0, "enfrenta a primeira tropa sem avançar")
	var survivors: Array = []
	for u in d.army:
		survivors.append({"uid": u.uid, "type": u.type, "guilty": u.guilty})
	run.end_battle("draw", survivors)
	check(d.pos == [-1, 0], "continua no acampamento depois de recuar")
	check(not d.map[0][0].done, "a batalha não conta como feita")
	check(run.reachable(0, 0), "a mesma batalha continua disponível")
	check(run.in_opening() and d.blocked == [0, 0], "a retirada mantém a primeira batalha pendente")
	check(d.reward.is_empty() and d.wins == 0, "sem recompensa nem vitória")

	print("== vencer libera o caminho")
	run.end_battle("win", survivors)
	check(not run.in_opening() and d.battle.is_empty(), "a vitória encerra a abertura")
	check(d.wins == 1 and run.reward_pending() and d.gold > run.START_GOLD, "primeira vitória dá ouro e mostra o resultado")
	check(d.pos == [0, 0], "avança para a batalha vencida")
	check(d.map[0][0].done, "batalha marcada como feita")
	check(d.blocked.is_empty(), "caminho liberado")
	var next_open := false
	for j in d.map[0][0].links:
		if run.reachable(1, j):
			next_open = true
	check(next_open, "a próxima camada abre")

	run.take_reward(0)
	var original_map: Array = d.map.duplicate(true)
	for row in d.map:
		for node in row:
			node.erase("point")
	run.save()
	check(run.load_save() and run.data.map == original_map and run.data.pos == [0, 0],
		"save antigo restaura posições pela semente e preserva encontros, caminhos e progresso")

	print("== formação no mapa")
	var original: Dictionary = run.placement()
	var edited := original.duplicate()
	var king: int = run.data.army[0].uid
	var bishop: int = run.data.army[1].uid
	edited[king] = original[bishop]
	edited[bishop] = original[king]
	run.set_placement(edited)
	check(run.load_save() and run.placement() == edited, "troca de casas persiste no save")
	check(run.data.battle.is_empty() and run.data.pos == [0, 0], "editar não inicia batalha nem avança")
	run._add_unit(RemorseGame.KNIGHT)
	var recruited: Dictionary = run.placement()
	var recruit_uid: int = run.data.army.back().uid
	check(edited.keys().all(func(uid): return recruited[uid] == edited[uid])
		and recruited.has(recruit_uid) and not recruited[recruit_uid] in edited.values(),
		"recruta ocupa casa livre sem deslocar a formação")

	print("== retirada no mapa")
	d = run.data
	run.start_battle(1, 0)
	run.end_battle("draw", survivors)
	check(d.battle.is_empty() and run.reachable(1, 0) and not run.reachable(1, 1),
		"após a abertura, recuar volta ao mapa com o caminho bloqueado")

	print("== empate no chefe tambem nao avanca")
	var last: int = d.map.size() - 1
	d.pos = [last - 1, 0]
	run.start_battle(last, 0)
	run.end_battle("draw", survivors)
	check(d.outcome == "" and d.pos == [last - 1, 0], "chefe continua esperando")

	print("== recrutamento após vitória")
	_check_rewards(run)

	print("== rotas em 1000 sementes")
	_check_routes(run)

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

	print("== visitas às paradas")
	await _check_visits(run)

	print("== memórias, encontros, relíquias e poderes")
	_check_memory(run)
	_check_road(run)
	_check_bishop_carryover(run)
	_check_boons()
	await _check_powers(run)
	print("== derrota e volta ao menu")
	await _check_defeat(run)

	# devolve o save do jogador como estava
	run.data = {}
	if had_save:
		var f := FileAccess.open(run.PATH, FileAccess.WRITE)
		f.store_buffer(backup)
	elif FileAccess.file_exists(run.PATH):
		DirAccess.remove_absolute(saved_path)
	print("RESULTADO: ", "TUDO OK" if fails == 0 else "%d FALHAS" % fails)
	quit(1 if fails > 0 else 0)
