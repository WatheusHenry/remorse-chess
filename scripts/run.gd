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
const BOSS_NAME := "General Cinzento"
const INTRO := "A guerra contra o Reino Cinzento já dura sete invernos.\n\n" \
	+ "O Rei dá as ordens. Quem captura, quem fere, quem carrega o peso, são vocês.\n\n" \
	+ "Você é o [color=#ffe48a]Abade[/color]. Seu dever é atravessar a fronteira e trazer estes soldados de volta... de preferência inteiros."

## Poderes do chefe: cada campanha sorteia um.
const BOSS_POWERS := {
	"sem_remorso": ["Sem Remorso", "As peças do General nunca ficam culpadas."],
	"peso": ["Peso na Consciência", "Suas 3 peças mais fortes começam a batalha culpadas."],
	"terror": ["Terror", "Quando o General captura, suas peças vizinhas ficam culpadas."],
	"reforcos": ["Reforços", "A cada 5 lances do General, um peão novo entra do lado dele."],
	"excomunhao": ["Excomunhão", "Seus bispos não conseguem absolver nesta batalha."],
}
const REINFORCE_EVERY := 5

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
		"intro": true, "outcome": "", "last_report": {}}
	data.names.shuffle()
	_add_unit(K, "Rei")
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
		var n := rng.randi_range(2, 3) if layer == 0 else rng.randi_range(2, 4)
		if layer == LAYERS - 1:
			n = rng.randi_range(2, 3)
		elif layer >= 3 and rng.randf() < 0.18:
			n = 1   # gargalo: todos os caminhos passam por aqui
		var nodes: Array = []
		for i in n:
			var kind := "battle"
			if layer >= 2 and (rng.randf() < 0.28 or (n == 1 and rng.randf() < 0.6)):
				kind = "elite"
			# posição orgânica: espalhado na largura, com um pouco de ruído
			var x := (i + 0.5) / n + rng.randf_range(-0.22, 0.22) / n
			nodes.append({"kind": kind, "done": false, "links": [], "x": clampf(x, 0.08, 0.92),
				"dy": rng.randf_range(-7, 7), "enemy": _gen_enemy(rng, layer, kind), "ai": _ai_for(layer, kind)})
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


func _ai_for(layer: int, kind: String) -> int:
	if kind == "elite":
		return 1
	return 0 if layer < 4 else 1


## Exército inimigo por "orçamento" de material, que cresce a cada camada.
func _gen_enemy(rng: RandomNumberGenerator, layer: int, kind: String) -> Array:
	var budget := 4 + int(layer * 1.6) + (5 if kind == "elite" else 0)
	var out: Array = [P, P]
	budget -= 2
	var options := [P, P, P, N, B, R] if layer < 4 else [P, P, N, B, R, R, Q]
	var tries := 0
	while budget > 0 and tries < 50 and out.size() < MAX_ARMY:
		tries += 1
		var t: int = options[rng.randi() % options.size()]
		if VALUE[t] <= budget:
			out.append(t)
			budget -= VALUE[t]
	return out


# ---------------------------------------------------------------- mapa

func reachable(layer: int, i: int) -> bool:
	var pos: Array = data.pos
	if layer != pos[0] + 1:
		return false
	if pos[0] < 0:
		return true
	return i in data.map[pos[0]][pos[1]].links


func start_battle(layer: int, i: int) -> void:
	data.battle = [layer, i]
	save()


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
	var kept: Array = []
	for u in data.army:
		if alive.has(u.uid):
			u.type = alive[u.uid].type      # peão promovido continua promovido
			u.guilty = alive[u.uid].guilty   # culpa continua para a próxima batalha
			kept.append(u)
		else:
			fallen.append(u.name)
	data.army = kept
	data.fallen.append_array(fallen)
	data.last_report = {"outcome": outcome, "fallen": fallen}
	var node := battle_node()
	if outcome == "loss":
		data.outcome = "loss"
		save()
		return
	if node.kind == "boss" and outcome != "win":
		data.battle = []   # recuou do chefe: ele continua esperando
		save()
		return
	node.done = true
	data.pos = data.battle.duplicate()
	data.battle = []
	if node.kind == "boss" and outcome == "win":
		data.outcome = "act_won"
	elif outcome == "win":
		data.wins += 1
		data.reward = _roll_reward(node.kind)
	save()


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
