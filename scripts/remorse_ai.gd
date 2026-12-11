class_name RemorseAI
extends RefCounted
## IA do Remorse Chess: negamax com poda alfa-beta, quiescência curta e
## avaliação que entende culpa e absolvição.
##
## Uso: var r := RemorseAI.new(level).choose(game.clone())  -> { move, promo }
## Rode numa Thread: a busca é síncrona.

const P := RemorseGame.PAWN
const N := RemorseGame.KNIGHT
const B := RemorseGame.BISHOP
const R := RemorseGame.ROOK
const Q := RemorseGame.QUEEN
const K := RemorseGame.KING

const VALUE := {P: 100, N: 300, B: 330, R: 500, Q: 900, K: 0}
const MATE := 100000

## Por nível: profundidade, profundidade da quiescência, ruído (centipeões), tempo máx (ms)
const LEVELS := [
	{"name": "Fácil", "depth": 1, "qdepth": 0, "noise": 90, "time": 1500},
	{"name": "Médio", "depth": 2, "qdepth": 2, "noise": 12, "time": 3000},
	{"name": "Difícil", "depth": 3, "qdepth": 3, "noise": 0, "time": 6000},
]

var level := 1
var nodes := 0
var _deadline := 0
var _timed_out := false
var _rng := RandomNumberGenerator.new()
var time_scale := 1.0   ## multiplica o tempo máximo de pensar (o navegador usa menos)


func _init(lvl := 1) -> void:
	level = clampi(lvl, 0, LEVELS.size() - 1)
	_rng.randomize()


## Escolhe um lance para quem está na vez. Retorna {} se não houver lances.
func choose(g: RemorseGame) -> Dictionary:
	var cfg: Dictionary = LEVELS[level]
	nodes = 0
	_timed_out = false
	_deadline = Time.get_ticks_msec() + int(cfg.time * time_scale)
	var root := _candidates(g)
	if root.is_empty():
		return {}
	var best: Dictionary = root[0]
	var scores := {}
	# aprofundamento iterativo: se o tempo acabar, fica com a última profundidade completa
	for depth in range(1, int(cfg.depth) + 1):
		var cur_scores := {}
		var alpha := -MATE * 2
		var completed := true
		for i in root.size():
			var c: Dictionary = root[i]
			g.make_move(c.move, c.promo, true)
			# janela: lances a até 2*ruído+1 do melhor recebem placar exato; os outros só
			# um limite superior (que nunca vence o melhor, mesmo com ruído)
			var margin := 2 * int(cfg.noise) + 1
			var sc := -_negamax(g, depth - 1, -MATE * 2, -(alpha - margin), int(cfg.qdepth))
			g.undo()
			if _timed_out:
				completed = false
				break
			cur_scores[i] = sc
			alpha = maxi(alpha, sc)
		if not completed:
			break
		scores = cur_scores
		# reordena: melhores primeiro na próxima iteração
		var idx := scores.keys()
		idx.sort_custom(func(a, b): return scores[a] > scores[b])
		var reordered: Array = []
		var new_scores := {}
		for j in idx.size():
			reordered.append(root[idx[j]])
			new_scores[j] = scores[idx[j]]
		root = reordered
		scores = new_scores
	if scores.is_empty():
		return best
	# ruído: níveis fáceis às vezes escolhem um lance pior
	var pick := 0
	var pick_score := -MATE * 4
	for i in scores.keys():
		var s: int = scores[i]
		if absi(s) < MATE / 2:
			s += _rng.randi_range(-int(cfg.noise), int(cfg.noise))
		if s > pick_score:
			pick_score = s
			pick = i
	return root[pick]


## Pede para a busca parar o quanto antes (o resultado é descartado).
func abort() -> void:
	_deadline = 0
	_timed_out = true


func _negamax(g: RemorseGame, depth: int, alpha: int, beta: int, qdepth: int) -> int:
	nodes += 1
	if (nodes & 255) == 0 and Time.get_ticks_msec() > _deadline:
		_timed_out = true
	if _timed_out:
		return 0
	var cands := _candidates(g)
	if cands.is_empty():
		return -MATE + g.ply if g.in_check(g.turn) else 0
	if depth <= 0:
		return _quiesce(g, alpha, beta, qdepth)
	for c in cands:
		g.make_move(c.move, c.promo, true)
		var sc := -_negamax(g, depth - 1, -beta, -alpha, qdepth)
		g.undo()
		if sc >= beta:
			return sc
		alpha = maxi(alpha, sc)
	return alpha


## Só capturas, para não parar a busca no meio de uma troca.
func _quiesce(g: RemorseGame, alpha: int, beta: int, qdepth: int) -> int:
	var stand := evaluate(g)
	if qdepth <= 0 or stand >= beta:
		return stand
	alpha = maxi(alpha, stand)
	for c in _candidates(g, true):
		g.make_move(c.move, c.promo, true)
		var sc := -_quiesce(g, -beta, -alpha, qdepth - 1)
		g.undo()
		if sc >= beta:
			return sc
		alpha = maxi(alpha, sc)
	return alpha


## Lances legais (com opções de promoção), capturas primeiro (MVV-LVA).
func _candidates(g: RemorseGame, captures_only := false) -> Array:
	var out: Array = []
	for m in g.all_legal_moves(g.turn):
		if captures_only and m.capture < 0:
			continue
		var score := 0
		if m.capture >= 0:
			var victim = g.board[m.capture]
			var attacker = g.board[m.from]
			score = 10 * int(VALUE[victim.type]) - int(VALUE[attacker.type]) + 1000
		if m.promo:
			out.append({"move": m, "promo": Q, "order": score + 800})
			# promover a bispo faz sentido quando não há bispos para absolver
			if not g.has_bishop(g.turn):
				out.append({"move": m, "promo": B, "order": score + 200})
		else:
			out.append({"move": m, "promo": Q, "order": score})
	out.sort_custom(func(a, b): return a.order > b.order)
	return out


## Avaliação do ponto de vista de quem está na vez (centipeões).
func evaluate(g: RemorseGame) -> int:
	var absolving := g.absolving_ids()
	var score := [0, 0]
	var bishops := [0, 0]
	var guilty_count := [0, 0]
	for s in 64:
		var p = g.board[s]
		if p == null:
			continue
		var c: int = p.color
		var f := s % 8
		var r := s / 8
		var rel_rank := r if c == RemorseGame.WHITE else 7 - r
		var v: float = VALUE[p.type]
		# posição
		match p.type:
			P:
				var center := f >= 2 and f <= 5
				v += rel_rank * (5 if center else 2) + (10 if (f == 3 or f == 4) and rel_rank >= 3 else 0)
				if not center and f >= 5 and rel_rank >= 2 and rel_rank <= 4:
					v -= 8  # não abrir o roque à toa
			N, B:
				v += 12 - 4 * (absi(2 * f - 7) + absi(2 * r - 7)) / 2
				if rel_rank == 0:
					v -= 15  # desenvolver as peças menores
			Q:
				v += 4 - (absi(2 * f - 7) + absi(2 * r - 7)) / 2
			K:
				v += 10 if rel_rank == 0 and (f <= 2 or f >= 6) else 0
		# culpa: a peça não ataca nem defende; vale menos (menos ainda se não há como absolver)
		if p.guilty:
			guilty_count[c] += 1
			if p.type == K:
				v -= 15
			else:
				var keep := 0.9 if absolving.has(p.id) else 0.7
				v *= keep
		if p.type == B:
			bishops[c] += 1
		score[c] += int(v)
	for c in 2:
		# bispos valem mais quando há culpados para absolver; sem bispo, culpa é quase permanente
		if bishops[c] > 0:
			score[c] += 10 * mini(guilty_count[c], 3)
		else:
			score[c] -= 15 * guilty_count[c]
	var diff: int = score[RemorseGame.WHITE] - score[RemorseGame.BLACK]
	return diff if g.turn == RemorseGame.WHITE else -diff
