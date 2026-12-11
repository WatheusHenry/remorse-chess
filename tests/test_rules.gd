extends SceneTree
## Rode com: godot --headless --path . -s tests/test_rules.gd

const G := preload("res://scripts/remorse_game.gd")
var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		print("  FAIL ", msg)
		fails += 1

func find(g, from: String, to: String) -> Dictionary:
	var f := _s(from)
	var t := _s(to)
	for m in g.legal_moves(f):
		if m.to == t:
			return m
	return {}

func _s(n: String) -> int:
	return G.sq("abcdefgh".find(n[0]), int(n[1]) - 1)

func play(g, from: String, to: String, promo := G.QUEEN) -> bool:
	var m := find(g, from, to)
	if m.is_empty():
		print("  !! lance ilegal: ", from, "-", to)
		fails += 1
		return false
	g.make_move(m, promo)
	return true

func _init() -> void:
	print("== inicio")
	var g = G.new()
	check(g.all_legal_moves(G.WHITE).size() == 20, "20 lances iniciais")

	print("== captura gera culpa / culpada nao captura")
	g = G.new()
	play(g, "e2", "e4"); play(g, "d7", "d5"); play(g, "e4", "d5")
	check(g.piece_at(_s("d5")).guilty, "peao que capturou ficou culpado")
	play(g, "c7", "c6"); # oferece captura em c6
	check(find(g, "d5", "c6").is_empty(), "peao culpado nao pode capturar em c6")
	check(not find(g, "d5", "d6").is_empty(), "peao culpado ainda anda")
	check(g.blocked_captures(_s("d5")).has(_s("c6")), "captura bloqueada aparece na UI")

	print("== rei nunca fica culpado")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("e2"), G.PAWN, G.BLACK)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "e1", "e2")
	check(not g.piece_at(_s("e2")).guilty, "rei que capturou continua sem culpa")
	check(not "guilt" in g.effects, "sem efeito de culpa para o rei")
	play(g, "a7", "a6")
	g._spawn(_s("d3"), G.KNIGHT, G.BLACK)
	check(not find(g, "e2", "d3").is_empty(), "rei ainda pode capturar de novo")

	print("== poderes de chefe")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.PAWN, G.WHITE)
	g._spawn(_s("d5"), G.ROOK, G.BLACK)
	g._spawn(_s("c4"), G.KNIGHT, G.WHITE)
	g.guilt_immune[G.BLACK] = true
	g.terror[G.BLACK] = true
	g.turn = G.BLACK
	play(g, "d5", "d4")
	check(not g.piece_at(_s("d4")).guilty, "sem remorso: torre do chefe nao fica culpada")
	check(g.piece_at(_s("c4")).guilty, "terror: vizinho da captura ficou culpado")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.ROOK, G.WHITE, true)
	g._spawn(_s("a1"), G.BISHOP, G.WHITE)
	g.no_absolve[G.WHITE] = true
	play(g, "a1", "c3")
	check(g.absolving_ids().is_empty(), "excomunhao: bispo nao comeca absolvicao")
	play(g, "h8", "g8")
	play(g, "e1", "f1")
	check(g.absolving_ids().is_empty() and g.piece_at(_s("d4")).guilty, "excomunhao: culpada ao lado do bispo continua culpada")

	print("== reliquia ferradura")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("e8"), G.KING, G.BLACK)
	g._spawn(_s("b1"), G.KNIGHT, G.WHITE)
	g._spawn(_s("b3"), G.BISHOP, G.WHITE)
	g._spawn(_s("c3"), G.PAWN, G.BLACK)
	g._spawn(_s("a4"), G.PAWN, G.BLACK)
	g.immune_types[G.WHITE] = [G.KNIGHT]
	play(g, "b1", "c3")
	check(not g.piece_at(_s("c3")).guilty, "ferradura: cavalo captura sem culpa")
	g.turn = G.WHITE
	play(g, "b3", "a4")
	check(g.piece_at(_s("a4")).guilty, "ferradura: bispo continua ficando culpado")
	check(g.clone().immune_types[G.WHITE] == [G.KNIGHT], "clone copia imunidade")

	print("== culpada da xeque (regra fixa)")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("e8"), G.KING, G.BLACK)
	g._spawn(_s("e5"), G.ROOK, G.WHITE, true)
	check(g.in_check(G.BLACK), "torre culpada na coluna da xeque")
	g.turn = G.BLACK
	check(find(g, "e8", "e7").is_empty(), "rei nao pode ir para casa atacada por culpada")
	check(not find(g, "e8", "d8").is_empty(), "rei pode sair da coluna")

	print("== absolvicao pelo bispo")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.KNIGHT, G.WHITE, true)
	g._spawn(_s("f1"), G.BISHOP, G.WHITE)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "f1", "e2")  # nao adjacente a d4
	check(g.pending.is_empty(), "bispo longe nao inicia absolvicao")
	play(g, "a7", "a6")
	play(g, "e2", "d3")  # adjacente a d4
	check(g.pending.size() == 1, "bispo adjacente inicia absolvicao")
	play(g, "a6", "a5")
	check(g.piece_at(_s("d4")).guilty, "ainda culpado durante o proximo turno")
	play(g, "e1", "f1")  # bispo fica parado
	check(not g.piece_at(_s("d4")).guilty, "absolvido no fim do proximo lance")

	print("== absolvicao interrompida se bispo se move")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.KNIGHT, G.WHITE, true)
	g._spawn(_s("f2"), G.BISHOP, G.WHITE)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "f2", "e3")
	play(g, "a7", "a6")
	play(g, "e3", "f2")
	check(g.piece_at(_s("d4")).guilty, "continua culpado")

	print("== culpada que chega perto de um bispo parado tambem e absolvida")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("b1"), G.KNIGHT, G.WHITE, true)
	g._spawn(_s("e3"), G.BISHOP, G.WHITE)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "b1", "d2")  # cavalo culpado para do lado do bispo, que nao se mexeu
	check(g.absolving_ids().size() == 1, "cavalo ao lado do bispo parado comeca a ser absolvido")
	check("absolve_start" in g.effects, "efeito de inicio da absolvicao")
	play(g, "a7", "a6")
	check(g.piece_at(_s("d2")).guilty, "ainda culpado no turno do adversario")
	play(g, "e1", "f1")
	check(not g.piece_at(_s("d2")).guilty, "absolvido no fim do proximo lance")

	print("== captura do lado do proprio bispo ja comeca a absolvicao")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d1"), G.ROOK, G.WHITE)
	g._spawn(_s("e4"), G.BISHOP, G.WHITE)
	g._spawn(_s("d5"), G.PAWN, G.BLACK)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "d1", "d5")
	check(g.piece_at(_s("d5")).guilty and g.absolving_ids().size() == 1, "torre culpada ja esta sendo absolvida")
	play(g, "a7", "a6")
	play(g, "e1", "f1")
	check(not g.piece_at(_s("d5")).guilty, "torre absolvida")

	print("== culpada pode andar se continuar do lado do bispo")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.KNIGHT, G.WHITE, true)
	g._spawn(_s("c3"), G.BISHOP, G.WHITE)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "e1", "f1")
	check(g.absolving_ids().size() == 1, "comeca com o bispo ja do lado")
	play(g, "a7", "a6")
	play(g, "d4", "b3")  # b3 tambem e vizinha do bispo em c3
	check(not g.piece_at(_s("b3")).guilty, "absolvido mesmo trocando de casa ao lado do bispo")

	print("== culpada que se afasta interrompe")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("d4"), G.KNIGHT, G.WHITE, true)
	g._spawn(_s("c3"), G.BISHOP, G.WHITE)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "e1", "f1")
	play(g, "a7", "a6")
	play(g, "d4", "f5")
	check(g.piece_at(_s("f5")).guilty and "interrupted" in g.effects, "afastou e a absolvicao parou")
	check(g.absolving_ids().is_empty(), "nada pendente longe do bispo")

	print("== bispo se autoabsolve")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h8"), G.KING, G.BLACK)
	g._spawn(_s("c1"), G.BISHOP, G.WHITE)
	g._spawn(_s("g5"), G.PAWN, G.BLACK)
	g._spawn(_s("a7"), G.PAWN, G.BLACK)
	play(g, "c1", "g5")
	check(g.piece_at(_s("g5")).guilty, "bispo que capturou ficou culpado")
	play(g, "a7", "a6")
	check(g.piece_at(_s("g5")).guilty, "ainda culpado no turno seguinte")
	play(g, "g5", "f6")
	check(not g.piece_at(_s("f6")).guilty, "autoabsolvido no fim do proximo lance")

	print("== promocao a bispo")
	g = G.new(); g.clear_board()
	g._spawn(_s("e1"), G.KING, G.WHITE)
	g._spawn(_s("h6"), G.KING, G.BLACK)
	g._spawn(_s("b7"), G.PAWN, G.WHITE)
	check(not g.has_bishop(G.WHITE), "sem bispos")
	play(g, "b7", "b8", G.BISHOP)
	check(g.has_bishop(G.WHITE) and g.piece_at(_s("b8")).type == G.BISHOP, "promoveu a bispo")

	print("== mate do pastor: dama culpada da mate")
	g = G.new()
	play(g, "e2", "e4"); play(g, "e7", "e5"); play(g, "f1", "c4"); play(g, "b8", "c6")
	play(g, "d1", "h5"); play(g, "g8", "f6"); play(g, "h5", "f7")
	check(g.result.begins_with("Xeque-mate"), "xeque-mate detectado: " + g.result)

	print("== dama culpada nao captura")
	g = G.new()
	play(g, "e2", "e4"); play(g, "e7", "e5"); play(g, "f1", "c4"); play(g, "b8", "c6")
	g.piece_at(_s("d1")).guilty = true
	play(g, "d1", "h5"); play(g, "g8", "f6")
	check(find(g, "h5", "f7").is_empty(), "dama culpada nao pode capturar f7")

	print("== roque e en passant")
	g = G.new()
	play(g, "e2", "e4"); play(g, "a7", "a6"); play(g, "e4", "e5"); play(g, "d7", "d5")
	check(not find(g, "e5", "d6").is_empty(), "en passant disponivel")
	play(g, "e5", "d6")
	check(g.piece_at(_s("d5")) == null and g.piece_at(_s("d6")).guilty, "en passant captura e gera culpa")
	play(g, "a6", "a5"); play(g, "g1", "f3"); play(g, "a5", "a4"); play(g, "f1", "e2"); play(g, "a4", "a3")
	check(not find(g, "e1", "g1").is_empty(), "roque pequeno disponivel")
	play(g, "e1", "g1")
	check(g.piece_at(_s("f1")).type == G.ROOK, "torre foi para f1")

	print("== desfazer")
	var n: int = g.move_log.size()
	g.undo()
	check(g.move_log.size() == n - 1 and g.piece_at(_s("e1")).type == G.KING, "undo restaura")

	print("\nRESULTADO: ", "TUDO OK" if fails == 0 else "%d falha(s)" % fails)
	quit(1 if fails > 0 else 0)
