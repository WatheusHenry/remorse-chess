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
const RECRUIT_CHANCE := {"battle": 50, "elite": 75, "arena": 0}   ## porcentagem por vitória

## Paradas no caminho (nós sem batalha)
const EXTRA_STOPS := ["forge", "camp", "oracle", "dice", "altar", "library", "event"]
const STOPS := ["chapel", "shop", "grave", "tavern"] + EXTRA_STOPS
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
	"coroa": ["Coroa de Sangue", "Uma captura com culpa por batalha. Rende 1 de ouro na vitória."],
	"livro": ["Livro dos Mortos", "Cada soldado perdido rende 2 de ouro na vitória."],
	"sino": ["Sino da Redenção", "A primeira absolvição da batalha perdoa todo o exército."],
	"bandeira": ["Bandeira dos Humildes", "Com quatro ou mais peões, eles ficam imunes à culpa."],
	"esperanca": ["Última Esperança", "Ao restarem até dois soldados, absolva ambos uma vez."],
	"contrato": ["Contrato Sombrio", "Dobra o ouro da vitória. Um aliado começa com culpa."],
}
const PRICE := {P: 3, N: 6, B: 7, R: 9, Q: 15}
const INDULGENCE := 3       ## preço para absolver uma peça no mercado
const START_GOLD := 4

## Estado (Dictionary para salvar fácil com store_var)
var data := {}
var memory := MemoryBook.new()


func available_relics() -> Array:
	var pool := RELICS.keys()
	if not "blood" in data.get("unlocks", []):
		pool.erase("coroa")
		pool.erase("contrato")
	return pool


func power_choices() -> Array:
	return data.get("powers", ["pardon", "summon", "decree"])


func choose_power(key: String) -> bool:
	if data.get("power", "") != "" or not key in power_choices():
		return false
	data.power = key
	save()
	return true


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
	# Nas antigas ofertas de três peças, mantenha a primeira já sorteada.
	if data.reward.size() > 1:
		data.reward.resize(1)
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
	if not data.map[0][0].has("point"):
		# Reposiciona o mapa salvo sem sortear encontros nem trocar as ligações.
		MapLayout.arrange(data.map, data.seed)
	return true


func save() -> void:
	if data.is_empty():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_var(data)


## Segurar R na campanha liga isto e volta ao menu, que abre direto a escolha de nova
## campanha (guarda e poder). A run atual só é trocada quando o novo poder é escolhido.
var restart_pending := false


func clear() -> void:
	data = {}
	_remove_save()


func _remove_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


# ---------------------------------------------------------------- nova campanha

func new_run(power := "", legion := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	data = {"seed": rng.seed, "pos": [-1, 0], "map": [], "army": [], "next_uid": 1,
		"names": NAMES.duplicate(), "fallen": [], "wins": 0, "reward": [], "battle": [],
		"outcome": "", "last_report": {},
		"gold": START_GOLD, "visit": [],
		"relics": [], "relic_offer": [], "seen": [], "placement": {}, "blocked": []}
	data.unlocks = memory.owned.duplicate()
	data.powers = memory.powers()
	data.power = power if power in data.powers else ""
	data.names.shuffle()
	_add_unit(K, Lore.KING)
	_add_unit(B, "Abade")
	var troops := [N, R, P, P, P]
	if legion and "legion" in data.unlocks:
		troops = [N, P, P, P, P, P, P, P, P]
	for t in troops:
		_add_unit(t)
	_gen_map(rng)
	start_battle(0, 0)


func _add_unit(type: int, nm := "", guilty := false) -> void:
	if nm == "":
		nm = data.names.pop_back() if not data.names.is_empty() else "Soldado %d" % data.next_uid
	data.army.append({"uid": data.next_uid, "name": nm, "type": type, "guilty": guilty})
	data.next_uid += 1


func _gen_map(rng: RandomNumberGenerator) -> void:
	# Três paradas especiais distintas e uma arena, além dos serviços fixos.
	# Mercado e taverna se alternam entre o começo e a reta final.
	var extras := EXTRA_STOPS.duplicate()
	var relic_pool := available_relics()
	var market_first := rng.randf() < 0.5
	var rest := rng.randi_range(3, 4)
	var first_elite := rng.randi_range(2, rest - 1)
	var map: Array = []
	for layer in LAYERS:
		var kinds: Array = ["battle", "battle"]
		if layer == 0:
			kinds = ["battle"]   # a primeira escolha de rota vem depois da vitória
		elif layer == 1 or layer == 6:
			var shop := (layer == 1) == market_first
			kinds = [extras.pop_at(rng.randi_range(0, extras.size() - 1)), "battle", "shop" if shop else "tavern"]
			if rng.randf() < 0.5:
				kinds.reverse()
		elif layer == rest:
			kinds = ["grave", "battle", "chapel"]
			if rng.randf() < 0.5:
				kinds.reverse()
		elif layer == LAYERS - 1:
			kinds.insert(1, "chapel")
		elif layer in [first_elite, 5, 7]:
			if rng.randf() < 0.5:
				kinds.append("battle")
			kinds[rng.randi_range(0, kinds.size() - 1)] = "elite"

		elif layer > 1:
			# A arena disputa uma rota com um serviço e uma batalha comum.
			kinds = ["arena", "battle", extras.pop_at(rng.randi_range(0, extras.size() - 1))]
			if rng.randf() < 0.5:
				kinds.reverse()

		var nodes: Array = []
		var troops := TROOPS.keys().filter(func(k): return TROOPS[k][4] <= layer)
		# Nos dois primeiros orçamentos, Patrulha e Cavalaria são idênticas.
		if layer <= 1:
			troops.erase("patrulha" if rng.randf() < 0.5 else "cavalaria")
		for i in kinds.size():
			var kind: String = kinds[i]
			var nd := {"kind": kind, "done": false, "links": [], "troop": "", "enemy": [], "ai": 0}
			if kind in ["battle", "elite", "arena"]:
				nd.troop = "guarda"
				if kind == "battle":
					nd.troop = troops.pop_at(rng.randi_range(0, troops.size() - 1))
				nd.enemy = _gen_enemy(rng, layer, kind, nd.troop)
				nd.ai = _ai_for(layer, kind)
			nodes.append(nd)
			if nd.kind == "shop":
				nd.stock = _roll_stock(rng, layer)
				nd.relic = relic_pool[rng.randi() % relic_pool.size()] if rng.randf() < 0.6 else ""
			if nd.kind == "tavern":
				var pool := [P, P, P, N, B, R]
				nd.recruits = [pool[rng.randi() % pool.size()], pool[rng.randi() % pool.size()]]
		map.append(nodes)
	map.append([{"kind": "boss", "done": false, "links": [],
		"enemy": [Q, R, R, B, N, P, P, P, P, P, P], "ai": 1,
		"power": BOSS_POWERS.keys()[rng.randi() % BOSS_POWERS.size()]}])
	# Em fileiras de três, cada ala alcança o centro e o seu lado.
	# O centro pode mudar de ala. Assim nenhum destino fica isolado
	# e sempre há uma batalha comum, inclusive ao lado de cada elite.
	for layer in LAYERS:
		var row: Array = map[layer]
		var width: int = map[layer + 1].size()
		for i in row.size():
			if row.size() == 1 or width <= 2 or (row.size() == 3 and i == 1):
				row[i].links = range(width)
			else:
				row[i].links = [0, 1] if i == 0 else [1, 2]
	MapLayout.arrange(map, rng.seed)
	data.map = map


func _roll_stock(rng: RandomNumberGenerator, layer: int) -> Array:
	var pool := [P, P, N, N, B, B, R] if layer < 5 else [P, N, B, B, R, R, Q]
	var out: Array = []
	for i in 3:
		out.append(pool[rng.randi() % pool.size()])
	out.sort_custom(func(a, b): return VALUE[a] < VALUE[b])
	return out


func _ai_for(layer: int, kind: String) -> int:
	if kind in ["elite", "arena"]:
		return 1
	return 0 if layer < 4 else 1


static func budget(layer: int, kind: String) -> int:
	var bonus := ELITE_BONUS if kind in ["elite", "arena"] else 0
	if kind == "arena":
		bonus += 2
	return BUDGET[clampi(layer, 0, BUDGET.size() - 1)] + bonus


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


func army_strength() -> int:
	var total := 0
	for u in data.army:
		total += VALUE.get(u.type, 0)
	return total


## Força da tropa comparada com o seu exército (material, sem os reis).
func strength_word(node: Dictionary) -> String:
	var ratio := float(material(node.enemy)) / maxf(1.0, army_strength())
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


## Sorteios ficam no próprio nó. Reabrir a visita não muda as escolhas.
func visit(layer: int, i: int) -> void:
	data.map[layer][i].done = true
	data.pos = [layer, i]
	data.visit = [layer, i]
	var node := visit_node()
	if node.kind in EXTRA_STOPS and not node.has("offer"):
		node.offer = _unowned_relics().slice(0, 2)
		if node.kind == "event":
			var events := ["village", "pilgrim"]
			if "letter" in data.get("unlocks", []):
				events.append("letter")
			node.event = events.pick_random()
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


## Saves anteriores à abertura direta têm duas batalhas iniciais no mapa.
func in_opening() -> bool:
	return active() and data.battle == [0, 0] and data.map[0].size() == 1


func battle_node() -> Dictionary:
	if data.is_empty() or data.battle.is_empty():
		return {}
	return data.map[data.battle[0]][data.battle[1]]


## Fim de batalha. outcome: "win", "draw" ou "loss". survivors: [{uid, type, guilty}].
func end_battle(outcome: String, survivors: Array, crown_gold := 0) -> void:
	if data.battle.is_empty() or data.outcome != "":
		return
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
		# O resumo ainda precisa do exército e da etapa, mas a derrota já é definitiva.
		data.outcome = "loss"
		data.last_report.shards = memory.award(data.seed, data.wins, false)
		_remove_save()
		return
	if outcome != "win":
		# retirada ou empate: ninguém avança e o inimigo continua no caminho
		data.blocked = data.battle.duplicate()
		# Sem mapa ainda, Continuar repete o confronto com os sobreviventes.
		if not in_opening():
			data.battle = []
		save()
		return
	data.blocked = []
	node.done = true
	data.pos = data.battle.duplicate()
	data.battle = []
	if data.has("promised"):
		if not has_relic(data.promised):
			data.relics.append(data.promised)
			data.last_report.relic = data.promised
		data.erase("promised")
	if node.kind == "boss":
		data.outcome = "act_won"
		data.last_report.shards = memory.award(data.seed, data.wins, true)
	else:
		data.wins += 1
		var g := victory_gold(node.kind, randi_range(0, 2))
		if has_relic("livro"):
			g += 2 * fallen.size()
		if has_relic("coroa"):
			g += clampi(crown_gold, 0, 1)
		data.gold += g
		data.last_report.gold = g
		data.last_report.pending = true   # mostrar o ouro mesmo sem voluntário
		data.reward = _roll_reward(node.kind)
		if node.kind in ["elite", "arena"]:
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

func victory_gold(kind: String, roll: int) -> int:
	var base := 12 if kind == "arena" else (8 if kind == "elite" else 4)
	return (base + roll + (2 if has_relic("moeda") else 0)) * (2 if has_relic("contrato") else 1)


func has_relic(key: String) -> bool:
	return not data.is_empty() and key in data.get("relics", [])


func _unowned_relics() -> Array:
	var out: Array = available_relics().filter(func(k): return not k in data.relics and k != data.get("promised", ""))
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
	if key == "" or key == data.get("promised") or has_relic(key) or data.gold < RELIC_PRICE:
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
	if army_full() or randi_range(1, 100) > RECRUIT_CHANCE[kind]:
		return []
	var pool := [P, P, P, N, N, B, B, R]
	if kind == "elite":
		pool = [N, B, B, R, R, Q]
	return [pool.pick_random()]


func reward_pending() -> bool:
	return data.last_report.get("pending", not data.reward.is_empty())


func take_reward(type: int) -> void:
	if not reward_pending() or (type != 0 and type not in data.reward):
		return
	if type != 0 and not army_full():
		_add_unit(type)
	data.reward = []
	data.last_report.pending = false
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


func army_tint() -> Color:
	return Color("#80efd1") if memory.jade and "jade" in memory.owned else Color.WHITE
