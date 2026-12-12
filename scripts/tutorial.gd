class_name Tutorial
extends Control
## Guia da primeira partida e lições ilustradas para consultar em "Como jogar".

const P := RemorseGame.PAWN
const N := RemorseGame.KNIGHT
const B := RemorseGame.BISHOP
const R := RemorseGame.ROOK
const Q := RemorseGame.QUEEN
const K := RemorseGame.KING
const W := RemorseGame.WHITE
const BL := RemorseGame.BLACK

const SQ := 32
const COLS := 5
const ROWS := 3
const LIGHT := Color("#efd9b0")
const DARK := Color("#a9606c")
const TEX_ICONS := preload("res://assets/sprites/icons.png")

## Cada passo: título, texto e a cena. Peças: [tipo, cor, col, linha, culpada].
const STEPS := [
	{"title": "Bem-vindo!",
	 "text": "É xadrez normal, mas as peças sentem [color=#ffb0bf]culpa[/color]. Clique numa peça e depois no destino: pontos são lances, cantos vermelhos são capturas.",
	 "pieces": [[N, W, 1, 2, false], [P, BL, 3, 1, false]], "select": [1, 2],
	 "dots": [[0, 0], [2, 0]], "caps": [[3, 1]]},
	{"title": "Culpa",
	 "text": "Quem captura fica [color=#ffb0bf]culpado[/color]: ganha uma ficha vermelha e chora. Ainda anda, mas [color=#ffb0bf]se recusa a capturar[/color] (o X vermelho). Só o [color=#ffe48a]rei[/color] nunca sente culpa.",
	 "pieces": [[R, W, 1, 1, true], [P, BL, 3, 1, false]], "x": [[3, 1]], "tears": [1, 1]},
	{"title": "Absolvição",
	 "text": "Deixe a culpada numa casa vizinha de um [color=#ffe48a]bispo[/color] (tanto faz quem anda até quem). Se ela ainda estiver ao lado dele no fim do seu próximo lance, é [color=#ffe48a]absolvida[/color] e volta a capturar.",
	 "pieces": [[R, W, 1, 1, true], [B, W, 2, 0, false]], "gold": [1, 1], "tears": [1, 1]},
	{"title": "Bispos",
	 "text": "Um bispo que captura se absolve sozinho no fim do seu próximo lance. Perdeu os bispos? Ninguém é absolvido, até um peão promover a bispo.",
	 "pieces": [[B, W, 2, 1, true], [P, W, 0, 2, false], [P, W, 4, 2, false]], "gold": [2, 1]},
	{"title": "Xeque-mate",
	 "text": "Vence quem der [color=#ffb0bf]xeque-mate[/color]. Peças culpadas não capturam, mas [color=#ffb0bf]dão xeque[/color] e podem dar o mate. [color=#f0c9cf]Esc pausa o jogo.[/color] Boa partida!",
	 "pieces": [[K, BL, 2, 0, false], [Q, W, 2, 2, false], [R, W, 0, 0, false]], "check": [2, 0]},
]

var step := 0
var t := 0.0


## Abre o tutorial por cima de parent. on_done é chamado ao terminar ou pular.
static func open(parent: Control, on_done := Callable()) -> Control:
	var vb := UI.overlay(parent, "", 360)
	var layer: Control = vb.get_meta("overlay")
	var title_box := CenterContainer.new()
	vb.add_child(title_box)
	var title := UI.plaque("")
	title_box.add_child(title)
	var art := Tutorial.new()
	art.custom_minimum_size = Vector2(COLS * SQ + 24, ROWS * SQ + 16)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(art)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.custom_minimum_size = Vector2(340, 0)
	vb.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	var finish := func():
		layer.queue_free()
		if on_done.is_valid():
			on_done.call()
	var skip := UI.button("Pular", finish)
	var back := UI.button("Voltar", Callable())
	var next := UI.button("Próximo", Callable())
	for b in [skip, back, next]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)

	var show := func():
		var st: Dictionary = STEPS[art.step]
		(title.get_child(0) as Label).text = "%s  %d/%d" % [st.title, art.step + 1, STEPS.size()]
		text.text = st.text
		back.disabled = art.step == 0
		next.text = "Jogar!" if art.step == STEPS.size() - 1 else "Próximo"
		art.t = 0.0
	back.pressed.connect(func():
		art.step = maxi(0, art.step - 1)
		show.call())
	next.pressed.connect(func():
		if art.step == STEPS.size() - 1:
			finish.call()
		else:
			art.step += 1
			show.call())
	show.call()
	return layer


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var st: Dictionary = STEPS[step]
	var o := Vector2(12, 6)
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	# moldura e casas
	draw_rect(Rect2(o - Vector2(4, 4), Vector2(COLS * SQ + 8, ROWS * SQ + 8)), UI.INK)
	for r in ROWS:
		for c in COLS:
			draw_rect(Rect2(o + Vector2(c, r) * SQ, Vector2(SQ, SQ)), LIGHT if (r + c) % 2 == 0 else DARK)
	if st.has("check"):
		draw_rect(_sq(o, st.check), Color(1.0, 0.15, 0.25, 0.3 + 0.35 * pulse))
	if st.has("select"):
		draw_rect(_sq(o, st.select), Color(UI.GOLD, 0.25))
		UI.pixel_frame(self, _sq(o, st.select), UI.GOLD, 2)
	for d in st.get("dots", []):
		var k := 6 + int(round(pulse * 2.0))
		draw_rect(Rect2(_sq(o, d).position + Vector2((SQ - k) / 2, (SQ - k) / 2 + 2), Vector2(k, k)),
			Color(0.24, 0.07, 0.14, 0.55))
	for p in st.pieces:
		var pos := o + Vector2(p[2], p[3]) * SQ
		if p[4]:
			UI.draw_guilt_token(self, pos)
		var lift := 0.0
		if st.has("select") and p[2] == st.select[0] and p[3] == st.select[1]:
			lift = -2.0 - roundf(1.5 + 1.5 * sin(t * 8.0))
		UI.draw_piece(self, p[0], p[1], pos + Vector2(0, lift), true, UI.GUILT_TINT if p[4] else Color.WHITE)
		if p[4]:
			UI.draw_guilt_cloud(self, pos + Vector2(0, lift), t, p[2] * 0.3)
	for c in st.get("caps", []):
		_corners(_sq(o, c).grow(-1 + round(pulse)), Color(UI.RED, 0.85))
	for x in st.get("x", []):
		var r := _sq(o, x)
		if fmod(t, 1.0) < 0.7:
			draw_texture_rect_region(TEX_ICONS, Rect2(r.position + Vector2(11, 11), Vector2(11, 11)), Rect2(40, 0, 11, 11))
	if st.has("gold"):
		UI.pixel_frame(self, _sq(o, st.gold).grow(-1), Color(UI.GOLD, 0.45 + 0.55 * pulse), 2)
		# brilhos subindo
		for i in 3:
			var k := fmod(t * 0.8 + i / 3.0, 1.0)
			var sp := _sq(o, st.gold).position + Vector2(6 + i * 9, 26 - k * 30)
			draw_texture_rect_region(TEX_ICONS, Rect2(sp.round(), Vector2(7, 7)), Rect2(30, 16, 7, 7),
				Color(1, 1, 1, 1.0 - k))
	if st.has("tears"):
		var k := fmod(t, 0.9) / 0.9
		var tp := _sq(o, st.tears).position + Vector2(26, 11 + k * k * 16)
		draw_rect(Rect2(tp.round(), Vector2(2, 3)), Color("#9ad6ff", 1.0 - k))


func _sq(o: Vector2, cr: Array) -> Rect2:
	return Rect2(o + Vector2(cr[0], cr[1]) * SQ, Vector2(SQ, SQ))


func _corners(r: Rect2, c: Color) -> void:
	for x in [r.position.x, r.end.x - 8]:
		for y in [r.position.y, r.end.y - 3]:
			draw_rect(Rect2(x, y, 8, 3), c)
	for x in [r.position.x, r.end.x - 3]:
		for y in [r.position.y, r.end.y - 8]:
			draw_rect(Rect2(x, y, 3, 8), c)


## Dicas na mesa. Não pausa, não move peças e não restringe os lances legais.
class MatchGuide extends Control:
	signal dismissed

	var target := -1
	var _heading := ""
	var _body := UI.label("", UI.FS_UI, UI.CREAM_L)
	var _box := PixelBox.make(UI.PLUM, {"rim": UI.ROSE, "rim_width": 1, "shadow": 3, "corner": 4})
	var _affected_id := -1

	func _ready() -> void:
		position = Vector2(470, 104)
		size = Vector2(156, 108)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_body.position = Vector2(8, 17)
		_body.add_theme_constant_override("line_spacing", 0)
		_body.size = Vector2(140, 54)
		_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_body)
		var skip := UI.button("Sem dicas", dismissed.emit, 98)
		skip.position = Vector2(29, 73)
		add_child(skip)

	func _draw() -> void:
		_box.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		UI.draw_plaque(self, Rect2(12, -10, 132, 26), _heading, UI.FS_UI, UI.GOLD)

	func _hint(heading: String, body: String, square := -1) -> void:
		_heading = heading
		_body.text = body
		target = square
		show()
		queue_redraw()

	## Guarda a explicação do lance humano enquanto a IA responde.
	func after_move(g: RemorseGame, ai_color: int) -> void:
		if 1 - g.turn == ai_color:
			return
		_affected_id = -1
		for effect in g.effect_at:
			var piece = g.piece_at(effect[1])
			if piece != null and piece.color != ai_color:
				_affected_id = piece.id
				break

	func refresh(g: RemorseGame, ai_color: int, selected: int, moves: Array, promoting: bool) -> void:
		target = -1
		if g.result != "":
			hide()
			return
		if promoting:
			_hint("Promoção", "Escolha uma peça para substituir seu peão.")
			return
		if selected >= 0:
			_selection_hint(g, selected, moves)
			return
		if g.turn == ai_color and g.ply == 0:
			_hint("Peças pretas", "Você joga de pretas. As brancas começam.")
			return
		if g.turn != ai_color and g.in_check(g.turn):
			_hint("Xeque!", "Mova o rei, bloqueie o ataque ou capture o atacante.", g.find_king(g.turn))
			return
		# A IA pode ter capturado a peça ou o bispo durante a resposta.
		if _affected_id >= 0:
			var s := g.find_piece_by_id(_affected_id)
			if s >= 0:
				if g.piece_at(s).guilty:
					_guilt_hint(g, s)
				else:
					_hint("Sem culpa", "A peça absolvida já pode capturar de novo.", s)
				return
		if g.ply == 0 or (ai_color == W and g.ply == 1):
			var pawn := RemorseGame.sq(4, 1 if g.turn == W else 6)
			var p = g.piece_at(pawn)
			if p != null and p.color == g.turn and p.type == P and not g.legal_moves(pawn).is_empty():
				_hint("Sua vez", "Clique no peão de %s ou escolha outra peça." % RemorseGame.sq_name(pawn), pawn)
			else:
				_hint("Sua vez", "Clique em uma peça sua para ver os lances.")
			return
		if g.ply <= 5:
			if g.rout_wins:
				_hint("Seu objetivo", "Dê xeque-mate ou deixe o rival só com o rei.")
			else:
				_hint("Seu objetivo", "Dê xeque-mate. Ataque o rei sem deixar defesa possível.")
		else:
			hide()

	func _selection_hint(g: RemorseGame, s: int, moves: Array) -> void:
		var p = g.piece_at(s)
		if p.guilty:
			_guilt_hint(g, s)
		elif moves.is_empty():
			_hint("Sem saída", "Essa peça não pode se mover. Escolha outra.")
		elif moves.any(func(m): return m.capture >= 0):
			var rule := "O rei não sente culpa." if p.type == K else "Quem captura sente culpa."
			_hint("Captura", "Vermelho indica captura. " + rule)
		elif p.type == P and g.ply <= 1:
			var dest: int = moves.back().to
			_hint("Mova o peão", "Clique num ponto. Que tal avançar até %s?" % RemorseGame.sq_name(dest), dest)
		elif g.ply <= 5:
			_hint("Movimento", "Clique num ponto para mover ou escolha outra peça.")
		else:
			hide()

	func _guilt_hint(g: RemorseGame, s: int) -> void:
		var p = g.piece_at(s)
		if g.absolving_ids().has(p.id):
			if p.type == B:
				_hint("Bispo", "O bispo se absolve sozinho após mais um lance.", s)
			else:
				_hint("Absolvição", "Fique junto ao bispo por mais um lance.", s)
		elif not g.has_bishop(p.color) or g.no_absolve[p.color]:
			_hint("Culpa", "Esta peça não captura, mas ainda pode dar xeque.", s)
		else:
			_hint("Culpa", "Não pode capturar. Aproxime um bispo aliado.", s)
