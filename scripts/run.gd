extends Node
## Autoload "Run": estado da campanha roguelike (etapa 1).
## Mapa em camadas, exército persistente com nomes, morte permanente, culpa que
## continua entre batalhas e recrutas como recompensa. Salvo em user://run.save.

const PATH := "user://run.save"
const P := RemorseGame.PAWN
const N := RemorseGame.KNIGHT
const B := RemorseGame.BISHOP
const R := RemorseGame.ROOK
const Q := RemorseGame.QUEEN
const K := RemorseGame.KING
const VALUE := {P: 1, N: 3, B: 3, R: 5, Q: 9}
const LAYERS := 9            ## camadas antes do chefe
const MAX_ARMY := 15         ## peças além do rei

const NAMES := ["Tomé", "Inês", "Bento", "Clara", "Joaquim", "Rosa", "Firmino", "Luzia", "Amaro",
	"Benedita", "Caetano", "Dores", "Elias", "Filipa", "Gaspar", "Helena", "Isidoro", "Joana",
	"Lauro", "Madalena", "Nuno", "Olívia", "Pascoal", "Quitéria", "Rufino", "Severina", "Tadeu",
	"Úrsula", "Vicente", "Zulmira"]

const ACT_TITLE := "Ato I - A Fronteira"
const BOSS_NAME := "General Cinzento"   ## a história e as falas ficam em lore.gd

## Poderes do chefe: cada campanha sorteia um.
const BOSS_POWERS := {
	"sem_remorso": ["Sem Remorso", "As peças do General nunca ficam culpadas."],
	"peso": ["Peso na Consciência", "Suas 3 peças mais fortes começam a batalha culpadas."],
	"terror": ["Terror", "Quando o General captura, suas peças vizinhas ficam culpadas."],
	"reforcos": ["Reforços", "A cada 5 lances do General, um peão novo entra do lado dele."],
	"excomunhao": ["Excomunhão", "Seus bispos não conseguem absolver nesta batalha."],
}
const REINFORCE_EVERY := 5

## Tipos de tropa inimiga: [nome, descrição, peças para sortear, peça-assinatura, camada mínima].
## A assinatura entra primeiro (se couber no orçamento) e é o que aparece no mapa.
const TROOPS := {
	"patrulha": ["Patrulha", "Peões em fileira, com um cavalo de olho.", [P, P, P, N], N, 0],
	"cavalaria": ["Cavalaria", "Cavalos pulam por cima da sua linha de peões.", [N, N, N, P], N, 0],
	"clerigos": ["Clérigos", "Os bispos deles absolvem os culpados deles.", [B, B, B, P], B, 0],
	"muralha": ["Muralha", "Torres atrás de uma parede de peões.", [R, P, P, P], R, 2],
	"vanguarda": ["Vanguarda", "Tropa mista: um pouco de cada peça.", [P, N, B, R], -1, 3],
	"guarda": ["Guarda Cinzenta", "A guarda do General: peças pesadas e, mais à frente, a dama.",
		[N, B, R, R, Q], R, 99],
}
## Força (material, sem o rei) das tropas comuns em cada camada; a elite ganha ELITE_BONUS.
const BUDGET := [5, 6, 8, 9, 11, 12, 14, 15, 17]
const ELITE_BONUS := 5

## Paradas no caminho (nós sem batalha)
const STOPS := ["chapel", "shop", "grave", "tavern"]
const SOBER_PRICE := 2      ## taverna: pagar café para o recruta chegar sóbrio
const RELIC_PRICE := 8

## Relíquias: bônus permanentes da campanha. [nome, descrição] (ícones em MapArt)
const RELICS := {
	"rosario": ["Rosário", "A primeira peça sua capturada em cada batalha sobrevive."],
	"agua_benta": ["Água Benta", "No começo de cada batalha, sua peça culpada mais forte é absolvida."],
	"moeda": ["Moeda da Sorte", "+2 de ouro a cada vitória."],
	"estandarte": ["Estandarte", "Um peão mercenário luta ao seu lado em cada batalha."],
	"mortalha": ["Mortalha", "Quem volta do cemitério volta sem culpa."],
	"ferradura": ["Ferradura", "Seus cavalos nunca ficam culpados."],
}
const PRICE := {P: 3, N: 6, B: 7, R: 9, Q: 15}
const INDULGENCE := 3       ## preço para absolver uma peça no mercado
const START_GOLD := 4

## Estado (Dictionary para salvar fácil com store_var)
var data := {}


func active() -> bool:
	return not data.is_empty()


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func load_save() -> bool:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var d = f.get_var()
	if typeof(d) != TYPE_DICTIONARY or not d.has("army"):
		return false
	data = d
	var boss: Dictionary = data.map[-1][0]
	if not boss.has("power"):   # save antigo, de antes dos poderes
		boss.power = BOSS_POWERS.keys().pick_random()
	if not data.has("relics"):  # save antigo, de antes das relíquias
		data.relics = []
		data.relic_offer = []
	if not data.has("gold"):    # save antigo, de antes do mercado
		data.gold = START_GOLD
		data.visit = []
	for k in data.fallen.size():   # caídos antigos eram só nomes
		if typeof(data.fallen[k]) == TYPE_STRING:
			data.fallen[k] = {"uid": -1, "name": data.fallen[k], "type": P, "guilty": false}
	for layer in data.map:      # save antigo, de antes do mapa vertical
		for i in layer.size():
			if not layer[i].has("x"):
				layer[i].x = (i + 0.5) / layer.size()
				layer[i].dy = 0.0
	return true


func save() -> void:
	if data.is_empty():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_var(data)


func clear() -> void:
	data = {}
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


# ---------------------------------------------------------------- nova campanha

func new_run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	data = {"seed": rng.seed, "pos": [-1, 0], "map": [], "army": [], "next_uid": 1,
		"names": NAMES.duplicate(), "fallen": [], "wins": 0, "reward": [], "battle": [],
		"intro": true, "outcome": "", "last_report": {},
		"gold": START_GOLD, "visit": [],
		"relics": [], "relic_offer": [], "seen": [], "placement": {}, "blocked": []}
	data.names.shuffle()
	_add_unit(K, Lore.KING)
	_add_unit(B, "Abade")
	for t in [N, R, P, P, P]:
		_add_unit(t)
	_gen_map(rng)
	save()


func _add_unit(type: int, nm := "", guilty := false) -> void:
	if nm == "":
		nm = data.names.pop_back() if not data.names.is_empty() else "Soldado %d" % data.next_uid
	data.army.append({"uid": data.next_uid, "name": nm, "type": type, "guilty": guilty})
	data.next_uid += 1


func _gen_map(rng: RandomNumberGenerator) -> void:
	var map: Array = []
	for layer in LAYERS:
		var n := 2 if layer == 0 else rng.randi_range(2, 3)   # começo com só 2 opções
		if layer == LAYERS - 1:
			n = rng.randi_range(2, 3)
		elif layer >= 3 and rng.randf() < 0.18:
			n = 1   # gargalo: todos os caminhos passam por aqui
		var nodes: Array = []
		for i in n:
			var kind := "battle"
			if layer >= 2 and (rng.randf() < 0.28 or (n == 1 and rng.randf() < 0.6)):
				kind = "elite"
			elif layer >= 1 and n > 1 and rng.randf() < 0.38:
				kind = _roll_stop(rng, layer)
			# posição orgânica: espalhado na largura, com um pouco de ruído
			var x := (i + 0.5) / n + rng.randf_range(-0.15, 0.15) / n
			var troop := _roll_troop(rng, layer, kind)
			nodes.append({"kind": kind, "done": false, "links": [], "x": clampf(x, 0.08, 0.92),
				"dy": rng.randf_range(-7, 7), "troop": troop, "enemy": _gen_enemy(rng, layer, kind, troop),
				"ai": _ai_for(layer, kind)})
		# toda camada larga tem pelo menos uma batalha (o ouro vem delas)
		var fights := nodes.filter(func(nd): return nd.kind in ["battle", "elite"])
		if fights.is_empty():
			_make_battle(rng, nodes[0], layer)
		# antes do chefe sempre há uma capela no caminho
		if layer == LAYERS - 1:
			nodes[rng.randi() % n].kind = "chapel"
			if nodes.filter(func(nd): return nd.kind in ["battle", "elite"]).is_empty():
				_make_battle(rng, nodes[0 if nodes[0].kind != "chapel" else 1], layer)
		for nd in nodes:
			if nd.kind in STOPS:
				nd.enemy = []
				nd.troop = ""
				nd.ai = 0
			if nd.kind == "shop":
				nd.stock = _roll_stock(rng, layer)
				nd.relic = RELICS.keys()[rng.randi() % RELICS.size()] if rng.randf() < 0.6 else ""
			if nd.kind == "tavern":
				var pool := [P, P, P, N, B, R]
				nd.recruits = [pool[rng.randi() % pool.size()], pool[rng.randi() % pool.size()]]
		map.append(nodes)
	map.append([{"kind": "boss", "done": false, "links": [], "x": 0.5, "dy": 0.0,
		"enemy": [Q, R, R, B, N, P, P, P, P, P, P], "ai": 1,
		"power": BOSS_POWERS.keys()[rng.randi() % BOSS_POWERS.size()]}])
	# cada nó liga ao vizinho mais próximo (em x) da camada de cima, às vezes a dois;
	# depois ninguém pode ficar órfão. Ligar pelos mais próximos quase não cruza trilhas.
	for layer in map.size() - 1:
		var a: Array = map[layer]
		var b: Array = map[layer + 1]
		for i in a.size():
			var order := range(b.size())
			order.sort_custom(func(p, q): return absf(b[p].x - a[i].x) < absf(b[q].x - a[i].x))
			a[i].links.append(order[0])
			if order.size() > 1 and absf(b[order[1]].x - a[i].x) < 0.4 and rng.randf() < 0.45:
				a[i].links.append(order[1])
		for j in b.size():
			var linked := false
			for i in a.size():
				if j in a[i].links:
					linked = true
			if not linked:
				var best := 0
				for i in a.size():
					if absf(a[i].x - b[j].x) < absf(a[best].x - b[j].x):
						best = i
				a[best].links.append(j)
	data.map = map


func _roll_stop(rng: RandomNumberGenerator, layer: int) -> String:
	var pool := ["chapel", "shop", "shop", "tavern", "tavern"]
	if layer >= 2:
		pool.append_array(["grave", "grave"])
	return pool[rng.randi() % pool.size()]


func _roll_stock(rng: RandomNumberGenerator, layer: int) -> Array:
	var pool := [P, P, N, N, B, B, R] if layer < 5 else [P, N, B, B, R, R, Q]
	var out: Array = []
	for i in 3:
		out.append(pool[rng.randi() % pool.size()])
	out.sort_custom(func(a, b): return VALUE[a] < VALUE[b])
	return out


func _ai_for(layer: int, kind: String) -> int:
	if kind == "elite":
		return 1
	return 0 if layer < 4 else 1


## Um nó que era parada vira batalha comum (com tropa e exército novos).
func _make_battle(rng: RandomNumberGenerator, nd: Dictionary, layer: int) -> void:
	nd.kind = "battle"
	nd.troop = _roll_troop(rng, layer, "battle")
	nd.enemy = _gen_enemy(rng, layer, "battle", nd.troop)
	nd.ai = _ai_for(layer, "battle")


## Tipo de tropa de uma batalha: elite é sempre a Guarda Cinzenta.
func _roll_troop(rng: RandomNumberGenerator, layer: int, kind: String) -> String:
	if kind == "elite":
		return "guarda"
	var pool: Array = TROOPS.keys().filter(func(k): return TROOPS[k][4] <= layer)
	return pool[rng.randi() % pool.size()]


static func budget(layer: int, kind: String) -> int:
	return BUDGET[clampi(layer, 0, BUDGET.size() - 1)] + (ELITE_BONUS if kind == "elite" else 0)


## Exército inimigo: dois peões, a peça-assinatura da tropa e o resto sorteado do jeito
## dela até gastar o orçamento da camada (sobra vira peão).
func _gen_enemy(rng: RandomNumberGenerator, layer: int, kind: String, troop := "patrulha") -> Array:
	var tr: Array = TROOPS.get(troop, TROOPS.patrulha)
	var left := budget(layer, kind)
	var out: Array = [P, P]
	left -= 2
	var sig: int = tr[3]
	if troop == "guarda" and layer >= 5:
		sig = Q
	if sig > 0 and VALUE[sig] <= left:
		out.append(sig)
		left -= VALUE[sig]
	var options: Array = tr[2]
	var tries := 0
	while left > 0 and tries < 60 and out.size() < MAX_ARMY:
		tries += 1
		var t: int = options[rng.randi() % options.size()]
		if (t == Q and out.has(Q)) or (t == P and out.count(P) >= 8):
			continue   # no máximo uma dama e uma fileira de peões
		if VALUE[t] <= left:
			out.append(t)
			left -= VALUE[t]
	while left > 0 and out.count(P) < 8 and out.size() < MAX_ARMY:
		out.append(P)
		left -= 1
	return out


## Material de uma lista de tipos (sem o rei).
static func material(types: Array) -> int:
	var total := 0
	for t in types:
		total += VALUE.get(t, 0)
	return total


## Nome da tropa de uma batalha ("" para paradas e saves antigos sem tropa).
static func troop_name(node: Dictionary) -> String:
	var k: String = node.get("troop", "")
	return TROOPS[k][0] if TROOPS.has(k) else ""


## Força da tropa comparada com o seu exército (material, sem os reis).
func strength_word(node: Dictionary) -> String:
	var mine := 0
	for u in data.army:
		mine += VALUE.get(u.type, 0)
	var ratio := float(material(node.enemy)) / maxf(1.0, mine)
	if ratio < 0.75:
		return "mais fraca que você"
	return "parelha com você" if ratio <= 1.15 else "mais forte que você"


# ---------------------------------------------------------------- mapa

func reachable(layer: int, i: int) -> bool:
	# recuou de uma batalha: o inimigo continua barrando o caminho até ser vencido
	var blocked: Array = data.get("blocked", [])
	if not blocked.is_empty():
		return blocked == [layer, i]
	var pos: Array = data.pos
	if layer != pos[0] + 1:
		return false
	if pos[0] < 0:
		return true
	return i in data.map[pos[0]][pos[1]].links


func start_battle(layer: int, i: int) -> void:
	data.battle = [layer, i]
	save()


func is_stop(layer: int, i: int) -> bool:
	return data.map[layer][i].kind in STOPS


## Entra numa parada (capela, mercado, cemitério). Fica em data.visit até sair.
func visit(layer: int, i: int) -> void:
	data.map[layer][i].done = true
	data.pos = [layer, i]
	data.visit = [layer, i]
	save()


func visit_node() -> Dictionary:
	if data.get("visit", []).is_empty():
		return {}
	return data.map[data.visit[0]][data.visit[1]]


func leave_visit() -> void:
	data.visit = []
	save()


func army_full() -> bool:
	return data.army.size() - 1 >= MAX_ARMY


## Capela: absolve todo mundo. Devolve quantos estavam culpados.
func pray() -> int:
	var n := 0
	for u in data.army:
		if u.guilty:
			u.guilty = false
			n += 1
	save()
	return n


func guilty_units() -> Array:
	return data.army.filter(func(u): return u.guilty)


## Mercado: compra o item k do estoque. Devolve true se deu certo.
func buy(k: int) -> bool:
	var node := visit_node()
	var t: int = node.stock[k]
	if data.gold < PRICE[t] or army_full():
		return false
	data.gold -= PRICE[t]
	node.stock.remove_at(k)
	_add_unit(t)
	save()
	return true


## Mercado: indulgência absolve a peça culpada mais valiosa.
func buy_indulgence() -> String:
	var g := guilty_units()
	if g.is_empty() or data.gold < INDULGENCE:
		return ""
	g.sort_custom(func(a, b): return VALUE.get(a.type, 0) > VALUE.get(b.type, 0))
	data.gold -= INDULGENCE
	g[0].guilty = false
	save()
	return g[0].name


## Cemitério: traz de volta o caído k. Volta culpado: viu demais do outro lado.
func resurrect(k: int) -> String:
	if army_full() or k < 0 or k >= data.fallen.size():
		return ""
	var u: Dictionary = data.fallen[k]
	data.fallen.remove_at(k)
	u.uid = data.next_uid
	data.next_uid += 1
	u.guilty = not has_relic("mortalha")
	data.army.append(u)
	save()
	return u.name


func battle_node() -> Dictionary:
	if data.is_empty() or data.battle.is_empty():
		return {}
	return data.map[data.battle[0]][data.battle[1]]


## Fim de batalha. outcome: "win", "draw" ou "loss". survivors: [{uid, type, guilty}].
func end_battle(outcome: String, survivors: Array) -> void:
	var alive := {}
	for s in survivors:
		alive[s.uid] = s
	var fallen: Array = []
	var fallen_units: Array = []
	var kept: Array = []
	for u in data.army:
		if alive.has(u.uid):
			u.type = alive[u.uid].type      # peão promovido continua promovido
			u.guilty = alive[u.uid].guilty   # culpa continua para a próxima batalha
			kept.append(u)
		else:
			fallen.append(u.name)
			fallen_units.append(u)
	data.army = kept
	data.fallen.append_array(fallen_units)
	data.last_report = {"outcome": outcome, "fallen": fallen, "gold": 0}
	var node := battle_node()
	if outcome == "loss":
		data.outcome = "loss"
		save()
		return
	if outcome != "win":
		# retirada ou empate: ninguém avança e o inimigo continua no caminho
		data.blocked = data.battle.duplicate()
		data.battle = []
		save()
		return
	data.blocked = []
	node.done = true
	data.pos = data.battle.duplicate()
	data.battle = []
	if node.kind == "boss":
		data.outcome = "act_won"
	else:
		data.wins += 1
		var g := (8 if node.kind == "elite" else 4) + randi() % 3 + (2 if has_relic("moeda") else 0)
		data.gold += g
		data.last_report.gold = g
		data.reward = _roll_reward(node.kind)
		if node.kind == "elite":
			data.relic_offer = _unowned_relics().slice(0, 2)
	save()


# ---------------------------------------------------------------- história

## Falas que só aparecem uma vez por campanha (primeira culpa, primeiro caído...).
func seen(key: String) -> bool:
	return key in data.get("seen", [])


func mark_seen(key: String) -> void:
	if not data.has("seen"):
		data.seen = []
	if not key in data.seen:
		data.seen.append(key)
	save()


# ---------------------------------------------------------------- formação

## Formação do exército: uid -> casa (0..15 = 1ª e 2ª fileiras das brancas).
## Usa a formação salva no mapa e encaixa quem ainda não tem lugar.
func placement() -> Dictionary:
	var saved: Dictionary = data.get("placement", {})
	if saved.is_empty():
		return default_placement()
	var out := {}
	var used := {}
	var rest: Array = []
	for u in data.army:
		var s: int = saved.get(u.uid, -1)
		if s >= 0 and s < 16 and not used.has(s):
			out[u.uid] = s
			used[s] = true
		else:
			rest.append(u)
	for u in rest:
		for s in _free_order(u.type):
			if not used.has(s):
				out[u.uid] = s
				used[s] = true
				break
	return out


## Formação automática: rei no meio, peças atrás, peões na frente.
func default_placement() -> Dictionary:
	var types: Array = []
	for u in data.army:
		types.append(u.type)
	var out := {}
	for e in formation(types, RemorseGame.WHITE):
		out[data.army[e[1]].uid] = e[0]
	return out


func set_placement(p: Dictionary) -> void:
	data.placement = p.duplicate()
	save()


## Ordem de casas livres para quem chegou sem lugar (parecida com a formação padrão).
static func _free_order(type: int) -> Array:
	var files := [4, 3, 2, 5, 1, 6, 0, 7]
	var ranks := [1, 0] if type == P else [0, 1]
	var out: Array = []
	for r in ranks:
		for f in files:
			out.append(RemorseGame.sq(f, r))
	return out


# ---------------------------------------------------------------- relíquias

func has_relic(key: String) -> bool:
	return not data.is_empty() and key in data.get("relics", [])


func _unowned_relics() -> Array:
	var out: Array = RELICS.keys().filter(func(k): return not k in data.relics)
	out.shuffle()
	return out


func take_relic(key: String) -> void:
	if key != "" and not has_relic(key):
		data.relics.append(key)
	data.relic_offer = []
	save()


## Mercado: compra a relíquia da banca.
func buy_relic() -> bool:
	var node := visit_node()
	var key: String = node.get("relic", "")
	if key == "" or has_relic(key) or data.gold < RELIC_PRICE:
		return false
	data.gold -= RELIC_PRICE
	data.relics.append(key)
	node.relic = ""
	save()
	return true


## Taverna: recruta k. De graça chega bêbado (culpado); pagando o café chega sóbrio.
func hire(k: int, sober: bool) -> String:
	var node := visit_node()
	if army_full() or node.get("used", false) or (sober and data.gold < SOBER_PRICE):
		return ""
	if sober:
		data.gold -= SOBER_PRICE
	var t: int = node.recruits[k]
	_add_unit(t, "", not sober and not (t == N and has_relic("ferradura")))
	node.used = true
	save()
	return data.army[-1].name


func _roll_reward(kind: String) -> Array:
	var pool := [P, P, P, N, N, B, B, R]
	if kind == "elite":
		pool = [N, B, B, R, R, Q]
	var out: Array = []
	for i in 3:
		out.append(pool.pick_random())
	return out


func take_reward(type: int) -> void:
	if type > 0 and data.army.size() - 1 < MAX_ARMY:
		_add_unit(type)
	data.reward = []
	save()


## [nome, descrição] do poder do chefe desta campanha.
func boss_power() -> Array:
	return BOSS_POWERS[data.map[-1][0].power]


func unit_by_uid(uid: int) -> Dictionary:
	for u in data.army:
		if u.uid == uid:
			return u
	return {}


# ---------------------------------------------------------------- formação

## Casas para um exército: [[casa, índice no array]]. Brancas nas fileiras 1-3, pretas 8-6.
static func formation(types: Array, color: int) -> Array:
	var pref := {K: [4], Q: [3], R: [0, 7], B: [2, 5], N: [1, 6]}
	var pawn_files := [4, 3, 2, 5, 1, 6, 0, 7]
	var used := {}
	var out: Array = []
	var rank := func(r: int) -> int: return r if color == RemorseGame.WHITE else 7 - r
	var order: Array = []
	for i in types.size():
		order.append(i)
	# rei primeiro, depois peças mais valiosas, peões por último
	order.sort_custom(func(a, b): return _rank_order(types[a]) < _rank_order(types[b]))
	for i in order:
		var t: int = types[i]
		var cands: Array = []
		if t == P:
			for f in pawn_files:
				cands.append(RemorseGame.sq(f, rank.call(1)))
			for f in pawn_files:
				cands.append(RemorseGame.sq(f, rank.call(0)))
			for f in pawn_files:
				cands.append(RemorseGame.sq(f, rank.call(2)))
		else:
			for f in pref.get(t, []):
				cands.append(RemorseGame.sq(f, rank.call(0)))
			for f in [4, 3, 5, 2, 6, 1, 7, 0]:
				cands.append(RemorseGame.sq(f, rank.call(0)))
			for f in pawn_files:
				cands.append(RemorseGame.sq(f, rank.call(1)))
			for f in pawn_files:
				cands.append(RemorseGame.sq(f, rank.call(2)))
		for s in cands:
			if not used.has(s):
				used[s] = true
				out.append([s, i])
				break
	return out


static func _rank_order(t: int) -> int:
	return {K: 0, Q: 1, R: 2, B: 3, N: 4, P: 5}[t]
