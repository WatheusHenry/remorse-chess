extends SceneTree
## Rode com: godot --headless --path . -s tests/test_ai.gd

const G := preload("res://scripts/remorse_game.gd")
const AI := preload("res://scripts/remorse_ai.gd")
var fails := 0

func check(cond: bool, msg: String) -> void:
	print("  ", "ok   " if cond else "FAIL ", msg)
	if not cond: fails += 1

func _s(n: String) -> int:
	return G.sq("abcdefgh".find(n[0]), int(n[1]) - 1)

func timed(lvl: int, g) -> Dictionary:
	var ai = AI.new(lvl)
	var t0 := Time.get_ticks_msec()
	var r: Dictionary = ai.choose(g.clone())
	print("    nivel %d: %d ms, %d nos, lance %s-%s" % [lvl, Time.get_ticks_msec() - t0, ai.nodes,
		G.sq_name(r.move.from), G.sq_name(r.move.to)])
	return r

func _init() -> void:
	print("== tempo na abertura")
	var g = G.new()
	for l in 3: timed(l, g)

	print("== captura uma dama de graça (nivel medio)")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE); g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d1"), G.ROOK, G.WHITE); g._spawn(_s("d6"), G.QUEEN, G.BLACK)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	var r := timed(1, g)
	check(r.move.to == _s("d6"), "Txd6")

	print("== da mate em 1 (nivel medio)")
	g = G.new(); g.clear_board()
	g._spawn(_s("g1"), G.KING, G.WHITE); g._spawn(_s("g8"), G.KING, G.BLACK)
	g._spawn(_s("a1"), G.ROOK, G.WHITE)
	g._spawn(_s("f7"), G.PAWN, G.BLACK); g._spawn(_s("g7"), G.PAWN, G.BLACK); g._spawn(_s("h7"), G.PAWN, G.BLACK)
	r = timed(1, g)
	check(r.move.from == _s("a1") and r.move.to == _s("a8"), "Ta8#")

	print("== nao entrega a dama (nivel dificil)")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE); g._spawn(_s("e8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.QUEEN, G.WHITE)
	g._spawn(_s("c6"), G.PAWN, G.BLACK); g._spawn(_s("e6"), G.PAWN, G.BLACK); g._spawn(_s("b7"), G.PAWN, G.BLACK)
	r = timed(2, g)
	var dest: int = r.move.to
	g.make_move(r.move, r.promo)
	var safe := true
	for m in g.all_legal_moves(G.BLACK):
		if m.capture == dest: safe = false
	check(safe, "dama nao fica en prise")

	print("== partida IA x IA (facil x medio), 40 lances")
	g = G.new()
	var t0 := Time.get_ticks_msec()
	var n := 0
	while g.result == "" and n < 40:
		var res: Dictionary = AI.new(n % 2).choose(g.clone())
		if res.is_empty(): break
		g.make_move(res.move, res.promo)
		n += 1
	print("    ", n, " lances em ", Time.get_ticks_msec() - t0, " ms; ", " ".join(g.move_log))
	check(n > 0, "jogou")

	print("\nRESULTADO: ", "TUDO OK" if fails == 0 else "%d falha(s)" % fails)
	quit(1 if fails > 0 else 0)
