class_name RemorseGame
extends RefCounted
## Regras do Remorse Chess: xadrez normal + mecânica de culpa.
##
## Casas: índice 0..63, sq = rank * 8 + file. rank 0 = fileira "1" (lado das brancas).
## Peça: Dictionary { id, type, color, guilty, moved, last_moved_ply }

const WHITE := 0
const BLACK := 1

const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6

## Peças culpadas não capturam outras peças, mas continuam ameaçando o rei: dão xeque
## e xeque-mate normalmente. Regra fixa (não há opção para mudar).
## Campanha: quem fica só com o rei perde na hora ("debandada").
var rout_wins := false
## Poderes de chefe (por cor): nunca ficam culpadas / bispos não absolvem /
## ao capturar, as peças inimigas vizinhas ficam culpadas.
var guilt_immune := [false, false]
var no_absolve := [false, false]
var terror := [false, false]
var immune_types := [[], []]   # tipos de peça que nunca ficam culpados (relíquias)

const LETTER := {PAWN: "", KNIGHT: "N", BISHOP: "B", ROOK: "R", QUEEN: "Q", KING: "K"}
const NAME_PT := {PAWN: "Peão", KNIGHT: "Cavalo", BISHOP: "Bispo", ROOK: "Torre", QUEEN: "Dama", KING: "Rei"}
const COLOR_PT := ["Brancas", "Pretas"]

const KNIGHT_JUMPS := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2),
	Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]
const KING_STEPS := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const DIAG := [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const ORTHO := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Só a campanha equipa bênçãos. Marcas de uso viajam com o tabuleiro e a IA.
var boons := {}
var board: Array = []
var turn := WHITE
var ply := 0
var ep_square := -1
var next_id := 1
## Absolvições em andamento: { piece_id, bishop_id, created_ply, complete_ply, self_cleanse }
var pending: Array = []
var result := ""          ## "" = em andamento; senão texto do resultado
var move_log: Array = []  ## Strings
var last_move := {}
var events: Array = []    ## mensagens geradas pelo último lance
var effects: Array = []   ## tags do último lance para sons/animações: move, capture, castle, promote, guilt, absolve_start, absolved, interrupted, check, mate, draw
## [tag, casa] dos efeitos localizados do último lance (guilt, absolve_start, absolved, interrupted)
var effect_at: Array = []
var _history: Array = []  ## snapshots para desfazer


func _init() -> void:
	reset()


func reset() -> void:
	boons.clear()
	board.clear()
	board.resize(64)
	turn = WHITE
	ply = 0
	ep_square = -1
	next_id = 1
	pending.clear()
	result = ""
	move_log.clear()
	last_move = {}
	events.clear()
	_history.clear()
	var back := [ROOK, KNIGHT, BISHOP, QUEEN, KING, BISHOP, KNIGHT, ROOK]
	for f in 8:
		_spawn(sq(f, 0), back[f], WHITE)
		_spawn(sq(f, 1), PAWN, WHITE)
		_spawn(sq(f, 6), PAWN, BLACK)
		_spawn(sq(f, 7), back[f], BLACK)


## Coloca uma peça (também usado pelos testes para montar posições).
func _spawn(s: int, type: int, color: int, guilty := false) -> Dictionary:
	var p := {"id": next_id, "type": type, "color": color, "guilty": guilty,
		"moved": false, "last_moved_ply": -99}
	next_id += 1
	board[s] = p
	return p


func clear_board() -> void:
	boons.clear()
	board.clear()
	board.resize(64)
	pending.clear()


# ---------------------------------------------------------------- helpers

static func sq(f: int, r: int) -> int:
	return r * 8 + f

static func file_of(s: int) -> int:
	return s % 8

static func rank_of(s: int) -> int:
	return s / 8

static func on_board(f: int, r: int) -> bool:
	return f >= 0 and f < 8 and r >= 0 and r < 8

static func sq_name(s: int) -> String:
	return "abcdefgh"[file_of(s)] + str(rank_of(s) + 1)

func piece_at(s: int):
	return board[s]

func find_piece_by_id(id: int) -> int:
	for s in 64:
		if board[s] != null and board[s].id == id:
			return s
	return -1

func find_king(color: int) -> int:
	for s in 64:
		var p = board[s]
		if p != null and p.type == KING and p.color == color:
			return s
	return -1

static func adjacent(a: int, b: int) -> bool:
	return a != b and absi(file_of(a) - file_of(b)) <= 1 and absi(rank_of(a) - rank_of(b)) <= 1

func has_bishop(color: int) -> bool:
	for p in board:
		if p != null and p.color == color and p.type == BISHOP:
			return true
	return false


# ---------------------------------------------------------------- ataques

## Culpadas também contam: elas não capturam peças, mas ameaçam o rei.
func _can_threaten(p) -> bool:
	return p != null

## A casa `s` está atacada por alguma peça de `by_color`?
func is_attacked(s: int, by_color: int) -> bool:
	var f := file_of(s)
	var r := rank_of(s)
	# peões
	var pr := r - 1 if by_color == WHITE else r + 1
	for df in [-1, 1]:
		if on_board(f + df, pr):
			var p = board[sq(f + df, pr)]
			if _can_threaten(p) and p.color == by_color and p.type == PAWN:
				return true
	# cavalos
	for d in KNIGHT_JUMPS:
		if on_board(f + d.x, r + d.y):
			var p = board[sq(f + d.x, r + d.y)]
			if _can_threaten(p) and p.color == by_color and p.type == KNIGHT:
				return true
	# rei
	for d in KING_STEPS:
		if on_board(f + d.x, r + d.y):
			var p = board[sq(f + d.x, r + d.y)]
			if _can_threaten(p) and p.color == by_color and p.type == KING:
				return true
	# deslizantes
	for d in DIAG:
		var p = _first_in_ray(f, r, d)
		if _can_threaten(p) and p.color == by_color and (p.type == BISHOP or p.type == QUEEN):
			return true
	for d in ORTHO:
		var p = _first_in_ray(f, r, d)
		if _can_threaten(p) and p.color == by_color and (p.type == ROOK or p.type == QUEEN):
			return true
	return false


func _first_in_ray(f: int, r: int, d: Vector2i):
	var x := f + d.x
	var y := r + d.y
	while on_board(x, y):
		var p = board[sq(x, y)]
		if p != null:
			return p
		x += d.x
		y += d.y
	return null


func in_check(color: int) -> bool:
	var k := find_king(color)
	return k >= 0 and is_attacked(k, 1 - color)


# ---------------------------------------------------------------- geração de lances

func _mv(from: int, to: int, capture := -1, flags := {}) -> Dictionary:
	var m := {"from": from, "to": to, "capture": capture, "promo": false,
		"castle": "", "ep": false, "double": false}
	m.merge(flags, true)
	return m


## Lances pseudo-legais. Se ignore_guilt = true, gera capturas mesmo para culpadas
## (usado só para mostrar na UI as capturas que a culpa bloqueou).
func pseudo_moves(from: int, ignore_guilt := false) -> Array:
	var p = board[from]
	var out: Array = []
	if p == null:
		return out
	var f := file_of(from)
	var r := rank_of(from)
	var can_capture: bool = ignore_guilt or not p.guilty or _blood_capture(p)
	match p.type:
		PAWN:
			var dir := 1 if p.color == WHITE else -1
			var start_rank := 1 if p.color == WHITE else 6
			var last_rank := 7 if p.color == WHITE else 0
			if on_board(f, r + dir) and board[sq(f, r + dir)] == null:
				out.append(_mv(from, sq(f, r + dir), -1, {"promo": r + dir == last_rank}))
				if r == start_rank and board[sq(f, r + 2 * dir)] == null:
					out.append(_mv(from, sq(f, r + 2 * dir), -1, {"double": true}))
			if can_capture:
				for df in [-1, 1]:
					if not on_board(f + df, r + dir):
						continue
					var t := sq(f + df, r + dir)
					var q = board[t]
					if q != null and q.color != p.color:
						out.append(_mv(from, t, t, {"promo": r + dir == last_rank}))
					elif t == ep_square:
						out.append(_mv(from, t, sq(f + df, r), {"ep": true}))
		KNIGHT:
			_steps(from, KNIGHT_JUMPS, can_capture, out)
		KING:
			_steps(from, KING_STEPS, can_capture, out)
			_castles(from, out)
		BISHOP:
			_slides(from, DIAG, can_capture, out)
		ROOK:
			_slides(from, ORTHO, can_capture, out)
		QUEEN:
			_slides(from, DIAG, can_capture, out)
			_slides(from, ORTHO, can_capture, out)
	return out


func _steps(from: int, dirs: Array, can_capture: bool, out: Array) -> void:
	var p = board[from]
	for d: Vector2i in dirs:
		var x := file_of(from) + d.x
		var y := rank_of(from) + d.y
		if not on_board(x, y):
			continue
		var t := sq(x, y)
		var q = board[t]
		if q == null:
			out.append(_mv(from, t))
		elif q.color != p.color and can_capture:
			out.append(_mv(from, t, t))


func _slides(from: int, dirs: Array, can_capture: bool, out: Array) -> void:
	var p = board[from]
	for d: Vector2i in dirs:
		var x := file_of(from) + d.x
		var y := rank_of(from) + d.y
		while on_board(x, y):
			var t := sq(x, y)
			var q = board[t]
			if q == null:
				out.append(_mv(from, t))
			else:
				if q.color != p.color and can_capture:
					out.append(_mv(from, t, t))
				break
			x += d.x
			y += d.y


func _castles(from: int, out: Array) -> void:
	var k = board[from]
	if k.moved:
		return
	var r := rank_of(from)
	if file_of(from) != 4 or r != (0 if k.color == WHITE else 7):
		return
	var enemy: int = 1 - k.color
	if is_attacked(from, enemy):
		return
	# roque pequeno
	var rook = board[sq(7, r)]
	if rook != null and rook.type == ROOK and rook.color == k.color and not rook.moved \
			and board[sq(5, r)] == null and board[sq(6, r)] == null \
			and not is_attacked(sq(5, r), enemy) and not is_attacked(sq(6, r), enemy):
		out.append(_mv(from, sq(6, r), -1, {"castle": "K"}))
	# roque grande
	rook = board[sq(0, r)]
	if rook != null and rook.type == ROOK and rook.color == k.color and not rook.moved \
			and board[sq(1, r)] == null and board[sq(2, r)] == null and board[sq(3, r)] == null \
			and not is_attacked(sq(3, r), enemy) and not is_attacked(sq(2, r), enemy):
		out.append(_mv(from, sq(2, r), -1, {"castle": "Q"}))


func _blood_capture(p: Dictionary) -> bool:
	return p.color == WHITE and boons.has("coroa") and not boons.has("blood_used")


func protected_piece(p: Dictionary) -> bool:
	return p.type == KING or guilt_immune[p.color] or p.type in immune_types[p.color] \
		or p.get("decree_until", -1) >= ply or (p.color == WHITE and p.type == PAWN \
		and boons.has("bandeira") and _pawn_count() >= 4)


func _pawn_count() -> int:
	var count := 0
	for p in board:
		if p != null and p.color == WHITE and p.type == PAWN:
			count += 1
	return count


func absolve(p: Dictionary) -> void:
	p.guilty = false
	pending = pending.filter(func(a): return a.piece_id != p.id)


func refresh_boons(forgiven := false) -> void:
	if boons.is_empty():
		return
	var soldiers := 0
	var banner := boons.has("bandeira") and _pawn_count() >= 4
	for p in board:
		if p == null or p.color != WHITE or p.type == KING:
			continue
		soldiers += 1
		if banner and p.type == PAWN and p.guilty:
			absolve(p)
	var bell := forgiven and boons.has("sino") and not boons.has("bell_used")
	var hope := soldiers <= 2 and boons.has("esperanca") and not boons.has("hope_used")
	if not bell and not hope:
		return
	if bell:
		boons.bell_used = true
		effects.append("bell_used")
	if hope:
		boons.hope_used = true
		effects.append("hope_used")
	for i in 64:
		var p = board[i]
		if p != null and p.color == WHITE and p.guilty:
			absolve(p)
			effect_at.append(["absolved", i])
			if not "absolved" in effects:
				effects.append("absolved")


## Lances legais (não deixam o próprio rei em xeque).
func legal_moves(from: int) -> Array:
	var p = board[from]
	if p == null or result != "":
		return []
	var out: Array = []
	for m in pseudo_moves(from):
		if _is_safe(m, p.color):
			out.append(m)
	return out


## Capturas que a peça faria se não estivesse culpada (para feedback visual).
func blocked_captures(from: int) -> Array:
	var p = board[from]
	if p == null or not p.guilty or _blood_capture(p):
		return []
	var out: Array = []
	for m in pseudo_moves(from, true):
		if m.capture >= 0:
			out.append(m.to)
	return out


func all_legal_moves(color: int) -> Array:
	var out: Array = []
	for s in 64:
		var p = board[s]
		if p != null and p.color == color:
			out.append_array(legal_moves(s))
	return out


func _is_safe(m: Dictionary, color: int) -> bool:
	var saved_board := board.duplicate()  # rasa: só mudamos referências
	var moving = board[m.from]
	board[m.from] = null
	if m.capture >= 0:
		board[m.capture] = null
	board[m.to] = moving
	if m.castle == "K":
		var r := rank_of(m.from)
		board[sq(5, r)] = board[sq(7, r)]
		board[sq(7, r)] = null
	elif m.castle == "Q":
		var r := rank_of(m.from)
		board[sq(3, r)] = board[sq(0, r)]
		board[sq(0, r)] = null
	var safe := not in_check(color)
	board = saved_board
	return safe


# ---------------------------------------------------------------- executar lance

## quick = true: usado pela IA na busca. Pula notação, log e detecção de fim de jogo.
func make_move(m: Dictionary, promo_type := QUEEN, quick := false) -> void:
	_history.append(_snapshot())
	events.clear()
	effects.clear()
	effect_at.clear()
	var p = board[m.from]
	var color: int = p.color
	var captured = board[m.capture] if m.capture >= 0 else null

	# move
	board[m.from] = null
	if m.capture >= 0:
		board[m.capture] = null
	board[m.to] = p
	p.moved = true
	p.last_moved_ply = ply
	if m.castle != "":
		var r := rank_of(m.from)
		var rf := 7 if m.castle == "K" else 0
		var rt := 5 if m.castle == "K" else 3
		board[sq(rt, r)] = board[sq(rf, r)]
		board[sq(rf, r)] = null
		board[sq(rt, r)].moved = true
		board[sq(rt, r)].last_moved_ply = ply
	if m.promo:
		p.type = promo_type
		effects.append("promote")
		events.append("%s promoveu a %s!" % [NAME_PT[PAWN], NAME_PT[promo_type]])

	ep_square = (m.from + m.to) / 2 if m.double else -1

	# culpa (o rei nunca fica culpado, capture quantas peças capturar)
	if captured != null:
		pending = pending.filter(func(a): return a.piece_id != captured.id and a.bishop_id != captured.id)
	var tempered: bool = captured != null and p.get("tempered", false)
	if tempered:
		p.tempered = false
	if captured != null and p.guilty and _blood_capture(p):
		boons.blood_used = true
		effects.append("blood_used")
	if captured != null and (tempered or protected_piece(p)):
		events.append("%s capturou %s sem sentir culpa." % [NAME_PT[p.type], NAME_PT[captured.type]])
	elif captured != null:
		p.guilty = true
		effects.append("guilt")
		effect_at.append(["guilt", m.to])
		events.append("%s capturou %s e ficou CULPADO(A)." % [NAME_PT[p.type], NAME_PT[captured.type]])
		if p.type == BISHOP and not no_absolve[color]:
			_schedule_self_cleanse(p, ply + 2)
			events.append("O Bispo vai limpar a própria consciência no próximo turno.")
		# remover absolvições que dependiam da peça capturada
		pending = pending.filter(func(a): return a.piece_id != captured.id and a.bishop_id != captured.id)

	# terror: quem viu a captura de perto também fica com culpa
	if captured != null and terror[color]:
		for s in 64:
			var q = board[s]
			if q != null and q.color != color and q.type != KING and not q.guilty and adjacent(s, m.to) \
					and not protected_piece(q):
				q.guilty = true
				effect_at.append(["guilt", s])
				if not "guilt" in effects:
					effects.append("guilt")

	# concluir absolvições cujo prazo é o fim deste lance
	_resolve_pending()
	if not boons.is_empty():
		var forgiven := effect_at.any(func(e): return e[0] == "absolved" and board[e[1]].color == WHITE)
		refresh_boons(forgiven)
	# culpada ao lado de um bispo aliado (não importa quem andou) começa a ser absolvida
	if not no_absolve[color]:
		_start_absolutions(color)

	effects.push_front("capture" if captured != null else ("castle" if m.castle != "" else "move"))

	ply += 1
	turn = 1 - turn
	last_move = {"from": m.from, "to": m.to}
	if quick:
		return

	# notação
	var note := _notation(m, p, captured, promo_type)

	# fim de jogo
	var opp_moves := all_legal_moves(turn)
	if in_check(turn):
		if opp_moves.is_empty():
			note += "#"
			effects.append("mate")
			result = "Xeque-mate! %s vencem." % COLOR_PT[color]
		else:
			note += "+"
			effects.append("check")
	elif opp_moves.is_empty():
		result = "Afogamento (stalemate). Empate."
		effects.append("draw")
	if result == "" and rout_wins and only_king(turn):
		result = "Debandada! %s vencem." % COLOR_PT[color]
		effects.append("mate")
	move_log.append(note)


## O primeiro lance do dono já é o próximo lance após a batalha anterior.
func resume_self_cleanse(bishop: Dictionary) -> void:
	if bishop.guilty and not no_absolve[bishop.color]:
		_schedule_self_cleanse(bishop, ply if bishop.color == turn else ply + 1)


func _schedule_self_cleanse(bishop: Dictionary, complete_ply: int) -> void:
	pending.append({"piece_id": bishop.id, "bishop_id": bishop.id, "created_ply": ply,
		"complete_ply": complete_ply, "self_cleanse": true})


func _resolve_pending() -> void:
	var keep: Array = []
	for a in pending:
		if a.complete_ply > ply:
			keep.append(a)
			continue
		if a.complete_ply < ply:
			continue
		var ps := find_piece_by_id(a.piece_id)
		var bs := find_piece_by_id(a.bishop_id)
		if ps < 0 or bs < 0 or not board[ps].guilty:
			continue
		var piece = board[ps]
		if a.self_cleanse:
			piece.guilty = false
			effects.append("absolved")
			effect_at.append(["absolved", ps])
			events.append("O Bispo em %s absolveu a si mesmo." % sq_name(ps))
			continue
		if _bishop_near(ps, piece.color, piece.id) < 0:
			effects.append("interrupted")
			effect_at.append(["interrupted", ps])
			events.append("Absolvição de %s interrompida (saiu de perto do bispo)." % NAME_PT[piece.type])
			continue
		piece.guilty = false
		effects.append("absolved")
		effect_at.append(["absolved", ps])
		events.append("%s em %s foi ABSOLVIDO(A) e pode capturar de novo." % [NAME_PT[piece.type], sq_name(ps)])
	pending = keep


## Casa de um bispo aliado vizinho a `s` (fora a própria peça), ou -1.
func _bishop_near(s: int, color: int, except_id: int) -> int:
	var f := file_of(s)
	var r := rank_of(s)
	for dr in [-1, 0, 1]:
		for df in [-1, 0, 1]:
			if (df == 0 and dr == 0) or f + df < 0 or f + df > 7 or r + dr < 0 or r + dr > 7:
				continue
			var t: int = s + dr * 8 + df
			var b = board[t]
			if b != null and b.color == color and b.type == BISHOP and b.id != except_id:
				return t
	return -1


## Toda peça culpada de `color` que está ao lado de um bispo aliado e ainda não está sendo
## absolvida começa agora; conclui no fim do próximo lance do dono se continuar perto de um bispo.
func _start_absolutions(color: int) -> void:
	var busy := absolving_ids()
	for s in 64:
		var q = board[s]
		if q == null or q.color != color or not q.guilty or busy.has(q.id):
			continue
		var bs := _bishop_near(s, color, q.id)
		if bs < 0:
			continue
		pending.append({"piece_id": q.id, "bishop_id": board[bs].id, "created_ply": ply,
			"complete_ply": ply + 2, "self_cleanse": false})
		effects.append("absolve_start")
		effect_at.append(["absolve_start", s])
		events.append("Bispo começou a absolver %s em %s." % [NAME_PT[q.type], sq_name(s)])


## Peças em processo de absolvição (para a UI): { piece_id: true }
func absolving_ids() -> Dictionary:
	var d := {}
	for a in pending:
		d[a.piece_id] = true
	return d


func _notation(m: Dictionary, p: Dictionary, captured, promo_type: int) -> String:
	if m.castle == "K":
		return "O-O"
	if m.castle == "Q":
		return "O-O-O"
	var s: String = LETTER[PAWN if m.promo else p.type]
	s += sq_name(m.from) + ("x" if captured != null else "-") + sq_name(m.to)
	if m.promo:
		s += "=" + LETTER[promo_type]
	if m.ep:
		s += " e.p."
	return s


# ---------------------------------------------------------------- desfazer

func only_king(color: int) -> bool:
	for p in board:
		if p != null and p.color == color and p.type != KING:
			return false
	return true


## Cópia independente do estado (para a IA pensar em outra thread).
func clone() -> RemorseGame:
	var g := RemorseGame.new()
	g.board = board.duplicate(true)
	g.turn = turn
	g.ply = ply
	g.ep_square = ep_square
	g.next_id = next_id
	g.boons = boons.duplicate()
	g.pending = pending.duplicate(true)
	g.result = result
	g.rout_wins = rout_wins
	g.guilt_immune = guilt_immune.duplicate()
	g.no_absolve = no_absolve.duplicate()
	g.terror = terror.duplicate()
	g.immune_types = immune_types.duplicate(true)
	g.last_move = last_move.duplicate()
	return g


func _snapshot() -> Dictionary:
	return {"board": board.duplicate(true), "boons": boons.duplicate(), "next_id": next_id, "turn": turn, "ply": ply, "ep": ep_square,
		"pending": pending.duplicate(true), "result": result,
		"log": move_log.duplicate(), "last": last_move.duplicate()}


func can_undo() -> bool:
	return not _history.is_empty()


func undo() -> void:
	if _history.is_empty():
		return
	var s: Dictionary = _history.pop_back()
	board = s.board
	boons = s.boons
	next_id = s.next_id
	turn = s.turn
	ply = s.ply
	ep_square = s.ep
	pending = s.pending
	result = s.result
	move_log = s.log
	last_move = s.last
	events = ["Lance desfeito."]
	effects = ["undo"]
	effect_at = []
