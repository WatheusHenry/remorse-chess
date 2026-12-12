extends SceneTree
## Exercita o guia com lances reais, sem gravar as preferências do jogador.

const G := preload("res://scripts/remorse_game.gd")
var fails := 0
var guide


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, msg: String) -> void:
	print("  ok   " if cond else "  FAIL ", msg)
	if not cond:
		fails += 1


func play(g: RemorseGame, from: int, to: int) -> void:
	for m in g.legal_moves(from):
		if m.to == to:
			g.make_move(m)
			guide.after_move(g, G.BLACK)
			guide.refresh(g, G.BLACK, -1, [], false)
			return
	check(false, "Lance ilegal de %s para %s" % [G.sq_name(from), G.sq_name(to)])


func _run() -> void:
	guide = load("res://scripts/tutorial.gd").MatchGuide.new()
	root.add_child(guide)
	var g := G.new()
	guide.refresh(g, G.BLACK, -1, [], false)
	check(guide.target == 12, "Sugere o peão de e2")
	guide.refresh(g, G.BLACK, 12, g.legal_moves(12), false)
	check(guide.target == 28 and g.ply == 0, "Sugere e4 sem jogar pelo usuário")
	play(g, 12, 20) # e3
	check(g.ply == 1 and guide.target == -1, "Aceita uma abertura diferente")
	guide.refresh(g, G.WHITE, -1, [], false)
	check(guide.target == 52, "Com as pretas sugere e7")
	guide.refresh(g, G.WHITE, 52, g.legal_moves(52), false)
	check(guide.target == 36, "Sugere e5 para as pretas")

	g = G.new()
	g.clear_board()
	g._spawn(4, G.KING, G.WHITE)
	g._spawn(60, G.KING, G.BLACK)
	g._spawn(2, G.BISHOP, G.WHITE)
	g._spawn(12, G.PAWN, G.WHITE)
	g._spawn(19, G.PAWN, G.BLACK)
	g._spawn(51, G.PAWN, G.BLACK)
	guide.refresh(g, G.BLACK, 12, g.legal_moves(12), false)
	check(guide._heading == "Captura", "Explica a captura disponível")
	play(g, 12, 19) # exd3
	play(g, 51, 43)
	check(guide._heading == "Culpa" and guide.target == 19, "A dica de culpa permanece após a resposta")
	play(g, 2, 11) # Bd2, junto ao peão em d3
	play(g, 43, 35)
	check(guide._heading == "Absolvição" and guide.target == 19, "Ensina a manter o bispo perto")
	play(g, 4, 5)
	check(guide._heading == "Sem culpa", "Confirma a absolvição")
	play(g, 35, 27)
	guide.refresh(g, G.BLACK, 5, g.legal_moves(5), false)
	check(not guide.visible, "Para de repetir as dicas básicas")
	guide.refresh(g, G.BLACK, 5, [], true)
	check(guide.visible and guide._heading == "Promoção", "Explica a promoção quando solicitada")
	g.result = "Empate"
	guide.refresh(g, G.BLACK, -1, [], false)
	check(not guide.visible and guide.target == -1, "Fim de jogo sem dicas")
	guide.free()
	print("RESULTADO: ", "TUDO OK" if fails == 0 else "%d falhas" % fails)
	quit(1 if fails else 0)
