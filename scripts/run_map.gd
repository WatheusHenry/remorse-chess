extends Control
## Mapa da campanha (vertical): começa no acampamento, embaixo, e sobe até a fortaleza
## do chefe. Role com a roda do mouse, arrastando ou com ↑/↓. À esquerda o exército;
## em cima o ouro e as relíquias. Cada ponto do mapa é uma construção (tenda, torre,
## capela, mercado, cemitério, taverna) e as paradas abrem uma cena ilustrada.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const TOP_H := 36.0                       ## faixa escura de cima (menu, ouro, título, relíquias)
const MENU_BTN := Rect2(10, 4, 64, 30)
const ARMY_BOX := Rect2(10, 54, 132, 296)
const VIEW := Rect2(152, 44, 478, 312)    ## janela do mapa (o resto fica cortado)
const ROW_H := 96.0                       ## distância vertical entre camadas
const BASE_Y := 36.0                      ## distância do acampamento até a borda de baixo
const GOLD_BOX := Rect2(82, 4, 60, 30)
const TITLE_Y := 4.0
const RELIC_SLOT := 24.0
const GROUND := Color("#4d2b3c")        ## chão do mapa (terra rosada, como a mesa)
const GROUND_BAND := Color("#56303f")
const TIP := {
	"chapel": "Capela  -  absolve todo o exército",
	"shop": "Mercado  -  gaste seu ouro",
	"grave": "Cemitério  -  traga um caído de volta",
	"tavern": "Taverna  -  recrute alguém (de graça, chega bêbado)",
}

var anim_t := 0.0
var hovered := []          ## [camada, i] sob o mouse
var hovered_unit := -1
var hovered_relic := -1
var layer_overlay: Control
var scroll := 0.0          ## deslocamento vertical do mapa (0 = base visível)
var scroll_target := 0.0
var dragging := false
var drag_moved := 0.0
var _panel: PixelBox
var _slot: PixelBox
var _view: Control
var _tips: Control
var _return_arrow: Button
var _decor: Array = []     ## [{pos (sem rolagem), i}] árvores, pedras...


func _ready() -> void:
	theme = UI.theme()
	var bg := HalftoneBg.new()
	add_child(bg)
	Music.play("map")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not Run.active() and not Run.load_save():
		Fx.change_scene(MENU_SCENE)
		return
	_panel = PixelBox.make(UI.PLUM, {"rim": UI.WINE, "rim_width": 2, "shadow": 4, "corner": 4,
		"depth": 5, "depth_color": UI.INK})
	_slot = PixelBox.make(UI.PLUM, {"rim": UI.WINE, "rim_width": 1, "depth": 2, "depth_color": UI.INK})

	# o mapa é desenhado num filho que corta o que passa da janela
	_view = Control.new()
	_view.position = VIEW.position
	_view.size = VIEW.size
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_map)
	add_child(_view)
	_tips = Control.new()
	_tips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tips.draw.connect(_draw_tips)
	add_child(_tips)

	var menu_btn := UI.button("Menu", func(): Run.save(); Fx.change_scene(MENU_SCENE))
	menu_btn.position = MENU_BTN.position
	menu_btn.custom_minimum_size = MENU_BTN.size
	add_child(menu_btn)
	var formation_btn := UI.button("Formação", _formation, 112)
	formation_btn.position = Vector2(20, 246)
	formation_btn.tooltip_text = "Organizar as peças (F)"
	add_child(formation_btn)
	_return_arrow = UI.button("", func(): scroll_target = _focus_scroll())
	_return_arrow.custom_minimum_size = Vector2(38, 30)
	_return_arrow.position = Vector2(VIEW.get_center().x - _return_arrow.custom_minimum_size.x * 0.5,
		VIEW.end.y - _return_arrow.custom_minimum_size.y - 6)
	_return_arrow.draw.connect(_draw_return_arrow)
	_return_arrow.hide()
	_return_arrow.tooltip_text = "Voltar à sua posição (Home)"
	add_child(_return_arrow)
	_build_decor()
	# começa mostrando a próxima camada a escolher
	scroll_target = _focus_scroll()
	scroll = scroll_target
	_check_overlays()


## Mostra o que estiver pendente: falas, fim da campanha, recompensa ou parada.
func _check_overlays() -> void:
	if layer_overlay != null:
		return
	var d: Dictionary = Run.data
	if d.outcome == "loss":
		_talk(Lore.GAME_OVER, _game_over)
	elif d.outcome == "act_won":
		_act_won()
	elif not d.reward.is_empty():
		_reward()
	elif not d.get("relic_offer", []).is_empty():
		_relic_offer()
	elif not Run.visit_node().is_empty():
		_visit()
	else:
		_aftermath()


## Uma conversa por retorno, mesmo quando há uma baixa e uma culpa juntas.
func _aftermath() -> void:
	var names := {}
	var guilty := Run.guilty_units()
	if not Run.seen("first_fallen") and not Run.data.fallen.is_empty():
		names.fallen = Run.data.fallen.front().name
		Run.mark_seen("first_fallen")
	if not Run.seen("first_guilt") and not guilty.is_empty():
		names.guilty = guilty.front().name
		Run.mark_seen("first_guilt")
	if names.is_empty():
		return
	for key in names:
		if names[key] == "Abade":
			names[key] = "o Abade"
	var lines: Array = Lore.FIRST_FALLEN if names.has("fallen") else Lore.FIRST_GUILT
	if names.size() == 2:
		lines = Lore.FIRST_FALLEN_AND_GUILT
	_talk(lines.map(func(line): return [line[0], line[1].format(names)]))


## Caixa de fala com retrato por cima do mapa.
func _talk(lines: Array, then := Callable()) -> void:
	hovered = []
	layer_overlay = Dialogue.open(self, lines, func():
		layer_overlay = null
		if then.is_valid():
			then.call())


func _close_overlay() -> void:
	if layer_overlay != null:
		layer_overlay.queue_free()
		layer_overlay = null


func _story(title: String, text: String, button: String, on_close: Callable) -> void:
	var vb := UI.overlay(self, title, 360)
	layer_overlay = vb.get_meta("overlay")
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.custom_minimum_size = Vector2(340, 0)
	rt.text = text
	vb.add_child(rt)
	vb.add_child(UI.button(button, func():
		_close_overlay()
		on_close.call()
		_check_overlays()))


# ---------------------------------------------------------------- peças de interface

func _piece_tex(t: int, color := RemorseGame.WHITE) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = UI.TEX_PIECES
	a.region = Rect2((t - 1) * 32, color * 32, 32, 32)
	return a


func _wrap_label(text: String, color := UI.CREAM, width := 280, size := UI.FS_UI) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = width
	return l


func _tex_rect(t: Texture2D, scale := 1) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.custom_minimum_size = t.get_size() * scale
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Moedinha + texto. Para botões, use color = UI.INK.
func _gold_row(text: String, color := UI.GOLD) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_tex_rect(MapArt.tex(MapArt.icon("gold"))))
	var l := UI.label(text, UI.FS_UI, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(l)
	return hb


func _ignore_mouse(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Cartão clicável: ícone grande, nome e preço (price < 0 = sem preço; 0 = "grátis").
func _card(icon: Texture2D, title: String, price: int, cb: Callable, disabled := false,
		sub := "", width := 82) -> Button:
	var b := UI.button("", cb)
	b.custom_minimum_size = Vector2(width, 80 if sub == "" else 92)
	b.disabled = disabled
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 2
	vb.offset_bottom = -6
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	vb.add_child(_tex_rect(icon, 2 if icon.get_size().x <= 20 else 1))
	var tl := UI.label(title, UI.FS_UI, UI.INK)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_ignore_mouse(tl))
	if sub != "":
		var sl := UI.label(sub, UI.FS_SMALL, UI.WINE)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(_ignore_mouse(sl))
	if price > 0:
		vb.add_child(_gold_row(str(price), UI.INK))
	elif price == 0:
		var fl := UI.label("grátis", UI.FS_UI, UI.ROSE_D)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(_ignore_mouse(fl))
	if disabled:
		vb.modulate = Color(1, 1, 1, 0.45)
	return b


## Botão largo de relíquia: ícone, nome, descrição e preço (price <= 0 = sem preço).
func _relic_button(key: String, price: int, cb: Callable, disabled := false) -> Button:
	var r: Array = Run.RELICS[key]
	var b := UI.button("", cb)
	b.custom_minimum_size = Vector2(290, 52)
	b.disabled = disabled
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -10
	hb.offset_bottom = -4
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	hb.add_child(_tex_rect(MapArt.tex(MapArt.relic(key)), 2))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	vb.add_child(_ignore_mouse(UI.label(r[0], UI.FS_UI, UI.INK)))
	var dl := UI.label(r[1], UI.FS_SMALL, UI.WINE)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(_ignore_mouse(dl))
	if price > 0:
		hb.add_child(_gold_row(str(price), UI.INK))
	if disabled:
		hb.modulate = Color(1, 1, 1, 0.45)
	return b


## Botão com preço em ouro no fim (moedinha + número).
func _gold_button(text: String, price: int, cb: Callable, disabled := false) -> Button:
	var b := UI.button("", cb)
	b.custom_minimum_size.y = 30
	b.disabled = disabled
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_bottom = -4
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	hb.add_child(_ignore_mouse(UI.label(text, UI.FS_UI, UI.INK)))
	hb.add_child(_gold_row(str(price), UI.INK))
	if disabled:
		hb.modulate = Color(1, 1, 1, 0.45)
	return b


## Painel de parada: cena ilustrada à esquerda e as ações à direita (retorna a coluna).
func _stop_panel(kind: String, title: String, flavor: String) -> VBoxContainer:
	var vb := UI.overlay(self, "", 456)
	layer_overlay = vb.get_meta("overlay")
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	var cc := CenterContainer.new()
	cc.add_child(UI.plaque(title))
	left.add_child(cc)
	var scene := SceneCard.new()
	scene.kind = kind
	left.add_child(scene)
	if flavor != "":
		left.add_child(_wrap_label(flavor, UI.C_DIM, 136, UI.FS_SMALL))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = 290
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(right)
	return right


# ---------------------------------------------------------------- recompensas

func _fallen_text() -> String:
	var fallen: Array = Run.data.last_report.get("fallen", [])
	if fallen.is_empty():
		return "Ninguém caiu nesta batalha."
	return "Caíram em batalha: " + ", ".join(fallen) + "."


func _reward() -> void:
	var col := _stop_panel("battle", "Vitória!", "")
	var gold: int = Run.data.last_report.get("gold", 0)
	var gr := _gold_row("+%d de ouro   (total %d)" % [gold, Run.data.gold])
	gr.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_child(gr)
	col.add_child(_wrap_label(_fallen_text(), UI.C_DIM))
	var full := Run.army_full()
	col.add_child(UI.label("Exército cheio." if full else "Um voluntário quer se juntar a vocês:"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var close := func(t: int):
		Run.take_reward(t)
		_close_overlay()
		if t > 0:
			Sfx.play("promote")
		_check_overlays()
	for t in Run.data.reward:
		var c := _card(_piece_tex(t), RemorseGame.NAME_PT[t], 0, close.bind(t), full)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
	col.add_child(UI.button("Seguir sem recrutar", close.bind(0)))


func _relic_offer() -> void:
	var col := _stop_panel("elite", "Relíquia", "A tropa de elite deixou algo para trás.")
	col.add_child(UI.label("Escolha uma relíquia:"))
	for key in Run.data.relic_offer:
		col.add_child(_relic_button(key, -1, func():
			Run.take_relic(key)
			Sfx.play("absolved")
			_close_overlay()
			_check_overlays()))
	col.add_child(UI.button("Deixar para trás", func(): Run.take_relic(""); _close_overlay(); _check_overlays()))


# ---------------------------------------------------------------- formação

## No mapa, edita a formação sem escolher destino. Antes de lutar, mostra a tropa.
func _formation(layer := -1, i := -1) -> void:
	if layer_overlay != null:
		return
	var vb := UI.overlay(self, "Formação", 330)
	layer_overlay = vb.get_meta("overlay")
	if layer >= 0:
		var node: Dictionary = Run.data.map[layer][i]
		var title := _battle_title(node)
		var detail := "Inimigo %d  /  Você %d  -  %s" % [Run.material(node.enemy), Run.army_strength(), Run.strength_word(node)]
		if node.kind == "boss":
			title = "%s  -  %s" % [Run.BOSS_NAME, Run.boss_power()[0]]
		var il := UI.label(title, UI.FS_UI, UI.GOLD)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(il)
		var tl := _wrap_label(detail, UI.CREAM, 300, UI.FS_UI)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(tl)
		if Run.TROOPS.has(node.get("troop", "")):
			var desc := _wrap_label(Run.TROOPS[node.troop][1], UI.CREAM_D, 300, UI.FS_SMALL)
			desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(desc)
	var hint := "Arraste ou clique na peça e no destino."
	if layer < 0:
		hint += " As trocas são salvas na hora."
	var help := _wrap_label(hint, UI.C_DIM, 300, UI.FS_UI)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(help)
	var board := FormationBoard.new()
	var cc := CenterContainer.new()
	cc.add_child(board)
	vb.add_child(cc)
	var name_l := UI.label(" ", UI.FS_UI, UI.CREAM)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_l)
	board.info = name_l
	board.update_info()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	row.add_child(UI.button("Padrão", board.reset, 80))
	if layer < 0:
		var undo := UI.button("Desfazer", board.undo, 80)
		undo.disabled = true
		board.history_changed.connect(func(empty): undo.disabled = empty)
		row.add_child(undo)
	row.add_child(UI.button("Voltar" if layer >= 0 else "Concluir", _close_overlay, 80))
	if layer >= 0:
		row.add_child(UI.button("Lutar!", func():
			Run.start_battle(layer, i)
			Fx.change_scene(GAME_SCENE), 80))


# ---------------------------------------------------------------- paradas

## Parada no caminho. Reabre a si mesma depois de cada ação, com msg de resultado.
func _visit(msg := "") -> void:
	_close_overlay()
	var node := Run.visit_node()
	var kind: String = node.kind
	var col := _stop_panel(kind, _kind_name(kind), Lore.STOP_TEXT[kind])
	var again := func(m: String): _visit(m)
	if kind in ["shop", "tavern"]:
		var gr := _gold_row("Seu ouro: %d" % Run.data.gold)
		gr.alignment = BoxContainer.ALIGNMENT_BEGIN
		col.add_child(gr)
	match kind:
		"chapel":
			var g := Run.guilty_units()
			if not node.get("used", false):
				if g.is_empty():
					col.add_child(_wrap_label("Ninguém está culpado agora."))
				else:
					col.add_child(_wrap_label("%d peças carregam culpa:" % g.size()))
					col.add_child(_unit_strip(g))
				col.add_child(UI.button("Rezar (absolver todos)", func():
					var n := Run.pray()
					node.used = true
					Run.save()
					Sfx.play("absolved")
					again.call("Vocês rezaram juntos. %d peças foram absolvidas." % n if n > 0 else "Vocês acendem uma vela e seguem em paz.")))
		"shop":
			col.add_child(UI.label("À venda:", UI.FS_UI, UI.C_DIM))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			col.add_child(row)
			for k in node.stock.size():
				var t: int = node.stock[k]
				var c := _card(_piece_tex(t), RemorseGame.NAME_PT[t], Run.PRICE[t], func():
					if Run.buy(k):
						Sfx.play("promote")
						again.call("Um novo %s se juntou ao exército." % RemorseGame.NAME_PT[t].to_lower()),
					Run.data.gold < Run.PRICE[t] or Run.army_full())
				c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(c)
			if node.stock.is_empty():
				col.add_child(UI.label("Banca vazia.", UI.FS_UI, UI.C_DIM))
			var rk: String = node.get("relic", "")
			if rk != "" and not Run.has_relic(rk):
				col.add_child(_relic_button(rk, Run.RELIC_PRICE, func():
					if Run.buy_relic():
						Sfx.play("absolved")
						again.call("Você guardou a relíquia %s." % Run.RELICS[rk][0]),
					Run.data.gold < Run.RELIC_PRICE))
			col.add_child(_gold_button("Indulgência: absolve 1 peça", Run.INDULGENCE, func():
				var nm := Run.buy_indulgence()
				if nm != "":
					Sfx.play("absolved")
					again.call("%s comprou o perdão e está leve de novo." % nm),
				Run.data.gold < Run.INDULGENCE or Run.guilty_units().is_empty()))
		"tavern":
			if not node.get("used", false):
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				col.add_child(row)
				for k in node.recruits.size():
					var t: int = node.recruits[k]
					var cv := VBoxContainer.new()
					cv.add_theme_constant_override("separation", 4)
					cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					row.add_child(cv)
					cv.add_child(_card(_piece_tex(t), RemorseGame.NAME_PT[t], 0, func():
						var nm := Run.hire(k, false)
						if nm != "":
							Sfx.play("guilt")
							again.call("%s entrou no exército cambaleando. Chega culpado." % nm),
						Run.army_full(), "chega bêbado (culpado)"))
					cv.add_child(_gold_button("Pagar café", Run.SOBER_PRICE, func():
						var nm := Run.hire(k, true)
						if nm != "":
							Sfx.play("promote")
							again.call("%s tomou um café forte e entrou sóbrio." % nm),
						Run.army_full() or Run.data.gold < Run.SOBER_PRICE))
				col.add_child(UI.label("Só dá para levar um.", UI.FS_UI, UI.C_DIM))
		"grave":
			var fallen: Array = Run.data.fallen
			if node.get("used", false):
				pass
			elif fallen.is_empty():
				col.add_child(_wrap_label("Nenhum dos seus está enterrado aqui. Ainda."))
			else:
				var back := "Ele volta sem culpa (Mortalha)." if Run.has_relic("mortalha") else "Ele volta culpado: viu demais do outro lado."
				col.add_child(_wrap_label("Escolha um caído para trazer de volta. " + back))
				var grid := GridContainer.new()
				grid.columns = 4
				grid.add_theme_constant_override("h_separation", 6)
				grid.add_theme_constant_override("v_separation", 6)
				col.add_child(grid)
				var start := maxi(0, fallen.size() - 8)   # os 8 mais recentes
				for k in range(fallen.size() - 1, start - 1, -1):
					var u: Dictionary = fallen[k]
					grid.add_child(_card(_piece_tex(u.type), u.name, -1, func():
						var nm := Run.resurrect(k)
						if nm != "":
							node.used = true
							Run.save()
							Sfx.play("guilt")
							again.call("%s se levanta da terra. Está de volta." % nm),
						Run.army_full(), "", 64))
				if Run.army_full():
					col.add_child(UI.label("Exército cheio.", UI.FS_UI, UI.C_DIM))
	if msg != "":
		col.add_child(_wrap_label(msg, UI.GOLD))
	col.add_child(UI.button("Seguir viagem", func():
		Run.leave_visit()
		_close_overlay()
		scroll_target = _focus_scroll()
		_check_overlays()))


## Fileira de miniaturas das peças (ex.: os culpados na capela).
func _unit_strip(units: Array) -> HFlowContainer:
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 2)
	for u in units:
		var tr := _tex_rect(_piece_tex(u.type))
		tr.tooltip_text = u.name
		tr.mouse_filter = Control.MOUSE_FILTER_PASS
		fl.add_child(tr)
	return fl


func _game_over() -> void:
	var d: Dictionary = Run.data
	var text := "%s caiu, e Alvor continua amaldiçoado.\n\n%d vitórias. %d soldados não voltaram para casa." \
		% [Lore.KING, d.wins, d.fallen.size()]
	_story("Fim da campanha", text, "Voltar ao menu", func(): Run.clear(); Fx.change_scene(MENU_SCENE))


## Venceu o chefe: epílogo do Ato I (cena de história) e a campanha termina.
func _act_won() -> void:
	var d: Dictionary = Run.data
	var names: Array = []
	for u in d.army:
		if u.type != RemorseGame.KING:
			names.append(u.name)
	var pages: Array = Lore.EPILOGUE.duplicate(true)
	pages[-1].text = Lore.EPILOGUE_SUMMARY % [", ".join(names) if not names.is_empty() else "ninguém", d.fallen.size()]
	var block := Control.new()   # trava o mapa enquanto a cena troca
	block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	block.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(block)
	layer_overlay = block
	Story.play(pages, MENU_SCENE, true)


# ---------------------------------------------------------------- layout

func _rows() -> int:
	return Run.data.map.size()


func _max_scroll() -> float:
	return maxf(0.0, _rows() * ROW_H + BASE_Y + 78.0 - VIEW.size.y)


## Rolagem que deixa a posição atual perto da parte de baixo da janela.
func _focus_scroll() -> float:
	return clampf((Run.data.pos[0] + 1) * ROW_H, 0.0, _max_scroll())


## Altura (na janela do mapa) da camada; -1 é o acampamento.
func _layer_y(layer: int, scr: float) -> float:
	return VIEW.size.y - BASE_Y - (layer + 1) * ROW_H + scr


## Pé da construção (onde ela "pisa"), em coordenadas da janela do mapa.
func _node_center(layer: int, i: int, scr := INF) -> Vector2:
	if scr == INF:
		scr = scroll
	if layer < 0:
		return Vector2(VIEW.size.x / 2.0, _layer_y(-1, scr)).round()
	var node: Dictionary = Run.data.map[layer][i]
	var x: float = 36.0 + node.x * (VIEW.size.x - 72.0)
	if node.kind == "boss":
		x = VIEW.size.x / 2.0 - 60.0
	var y: float = _layer_y(layer, scr) + node.get("dy", 0.0)
	return Vector2(x, y).round()


## Retângulo do desenho do ponto (o pé fica em _node_center). Batalhas mostram as
## peças inimigas; o resto mostra a construção.
func _node_rect(layer: int, i: int, scr := INF) -> Rect2:
	var kind: String = Run.data.map[layer][i].kind
	var sz := MapArt.building(kind).size
	if kind == "battle":
		sz = Vector2(60, 44)
	elif kind == "elite":
		sz = Vector2(68, 50)
	var c := _node_center(layer, i, scr)
	return Rect2(c - Vector2(sz.x / 2.0, sz.y - 6.0), sz)


## As peças inimigas que aparecem no mapa (as mais fortes, até 3; elite até 4).
func _squad(node: Dictionary) -> Array:
	var e: Array = node.enemy.duplicate()
	e.sort_custom(func(a, b): return Run.VALUE[a] > Run.VALUE[b])
	return e.slice(0, 4 if node.kind == "elite" else 3)


## Grupo de peças inimigas paradas no ponto de batalha, com selo da quantidade.
func _draw_squad(v: Control, node: Dictionary, c: Vector2, lift: float, shade: Color) -> void:
	var sq := _squad(node)
	var spots: Array = [Vector2(0, -8), Vector2(-14, 1), Vector2(14, 1)]
	if sq.size() == 4:
		spots = [Vector2(-9, -9), Vector2(9, -9), Vector2(-18, 1), Vector2(18, 1)]
	elif sq.size() == 2:
		spots = [Vector2(-8, -4), Vector2(8, 0)]
	elif sq.size() == 1:
		spots = [Vector2(0, 0)]
	var base := c + Vector2(0, lift)
	if node.done:
		_draw_fallen_squad(v, node, sq, base)
		return
	if node.kind == "elite":
		# estandarte vermelho fincado atrás da tropa
		var pole := base + Vector2(-27, -44)
		v.draw_rect(Rect2(pole - Vector2(1, 1), Vector2(4, 40)), UI.INK)
		v.draw_rect(Rect2(pole, Vector2(2, 38)), Color("#8a5a3c") * shade)
		var flag := PackedVector2Array([pole + Vector2(2, 1), pole + Vector2(16, 5), pole + Vector2(2, 10)])
		v.draw_colored_polygon(flag, UI.RED * shade)
		v.draw_polyline(PackedVector2Array([flag[0], flag[1], flag[2]]), UI.INK, 1.0)
		v.draw_rect(Rect2(pole + Vector2(5, 4), Vector2(2, 2)), UI.GOLD * shade)
	for k in sq.size():   # de trás para a frente
		var p: Vector2 = (base + spots[k]).round()
		v.draw_texture_rect_region(UI.TEX_PIECES, Rect2(p - Vector2(16, 29), Vector2(32, 32)),
			Rect2((sq[k] - 1) * 32, 32, 32, 32), shade)
	# selo com o total de inimigos
	var n: int = node.enemy.size() + 1   # + o rei deles
	var bp := (base + Vector2(25 if sq.size() < 4 else 31, -6)).round()
	v.draw_circle(bp, 8, UI.INK)
	v.draw_circle(bp, 6, (UI.RED if node.kind == "elite" else UI.WINE) * shade)
	var f := UI.font()
	v.draw_string(f, bp + Vector2(-8, 4), str(n), HORIZONTAL_ALIGNMENT_CENTER, 16, UI.FS_SMALL, UI.CREAM_L * shade)


## Tropa vencida: as peças tombadas no chão, apagadas, sem selo; a elite deixa o
## estandarte caído.
func _draw_fallen_squad(v: Control, node: Dictionary, sq: Array, base: Vector2) -> void:
	var shade := Color(0.82, 0.72, 0.78)
	if node.kind == "elite":
		var pole := (base + Vector2(-34, 6)).round()
		v.draw_rect(Rect2(pole - Vector2(1, 1), Vector2(38, 4)), UI.INK)
		v.draw_rect(Rect2(pole, Vector2(36, 2)), Color("#8a5a3c") * shade)
		var flag := PackedVector2Array([pole + Vector2(1, -1), pole + Vector2(5, -13), pole + Vector2(9, -1)])
		v.draw_colored_polygon(flag, UI.RED * shade)
	# uma pilha à esquerda (o rei do jogador fica à direita do ponto), de trás para a frente
	var pile: Array = [[Vector2(-12, -4)], [Vector2(-26, -4), Vector2(-4, -4)],
		[Vector2(-18, -11), Vector2(-30, -1), Vector2(-6, -1)],
		[Vector2(-18, -11), Vector2(4, -11), Vector2(-30, -1), Vector2(-6, -1)]][sq.size() - 1]
	for k in sq.size():
		var p: Vector2 = (base + pile[k]).round()
		var side := 1.0 if k % 2 == 0 else -1.0
		# deitada: gira 90° em volta do centro do sprite, com a base para um lado
		v.draw_set_transform(p + Vector2(0, -6), side * PI / 2.0, Vector2.ONE)
		v.draw_texture_rect_region(UI.TEX_PIECES, Rect2(Vector2(-16, -16), Vector2(32, 32)),
			Rect2((sq[k] - 1) * 32, 32, 32, 32), shade)
		v.draw_set_transform_matrix(Transform2D.IDENTITY)


func _unit_pos(i: int) -> Vector2:
	return ARMY_BOX.position + Vector2(5 + (i % 4) * 30, 47 + (i / 4) * 36)


func _relic_rect(i: int) -> Rect2:
	var n: int = Run.data.get("relics", []).size()
	return Rect2(Vector2(630 - (n - i) * RELIC_SLOT, 7), Vector2(22, 22))


## Área do nome/poder do chefe, ao lado da fortaleza (coordenadas da janela do mapa).
func _boss_info_rect(scr := INF) -> Rect2:
	var c := _node_center(_rows() - 1, 0, scr)
	return Rect2(c + Vector2(46, -64), Vector2(170, 98))


func _stat_rect(k: int) -> Rect2:
	return Rect2(ARMY_BOX.position.x + 10 + k * 40, ARMY_BOX.end.y - 28, 38, 20)


## Árvores, pedras e capim espalhados longe dos pontos e das trilhas (fixos por campanha).
func _build_decor() -> void:
	_decor.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = Run.data.seed + 7
	var map: Array = Run.data.map
	var pts: Array = [_node_center(-1, 0, 0.0)]
	var segs: Array = []
	for layer in map.size():
		for i in map[layer].size():
			pts.append(_node_center(layer, i, 0.0))
			if layer == 0:
				segs.append([_node_center(-1, 0, 0.0), _node_center(0, i, 0.0)])
			if layer < map.size() - 1:
				for j in map[layer][i].links:
					segs.append([_node_center(layer, i, 0.0), _node_center(layer + 1, j, 0.0)])
	var boss_info := _boss_info_rect(0.0).grow(10)
	for layer in range(-1, map.size()):
		var y0 := _layer_y(layer, 0.0)
		for k in 10:
			var p := Vector2(rng.randf_range(10, VIEW.size.x - 10), y0 + rng.randf_range(-ROW_H * 0.5, ROW_H * 0.5)).round()
			var ok := not boss_info.has_point(p)
			for q in pts:
				if p.distance_to(q) < 40:
					ok = false
			for sg in segs:
				if ok and Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1]).distance_to(p) < 14:
					ok = false
			var w := rng.randi_range(0, 99)
			if ok:
				var idx := 7
				for cut in [[22, 0], [40, 1], [52, 2], [62, 3], [78, 4], [88, 5], [95, 6]]:
					if w < cut[0]:
						idx = cut[1]
						break
				_decor.append({"pos": p, "i": idx})
	_decor.sort_custom(func(a, b): return a.pos.y < b.pos.y)


func _process(delta: float) -> void:
	anim_t += delta
	var scrolling := scroll != scroll_target
	scroll = lerpf(scroll, scroll_target, minf(1.0, delta * 12.0))
	if absf(scroll_target - scroll) < 0.01:
		scroll = scroll_target
	if not Run.active():
		return
	_return_arrow.visible = absf(scroll - _focus_scroll()) > 8.0
	if _return_arrow.visible and scrolling:
		_return_arrow.queue_redraw()
	if scrolling and layer_overlay == null and not dragging:
		hovered = _node_at(get_local_mouse_position())
	queue_redraw()
	_view.queue_redraw()
	_tips.queue_redraw()


## Recalcula também na rolagem e no toque, mesmo sem movimento do mouse.
func _node_at(point: Vector2) -> Array:
	if not VIEW.has_point(point) or (_return_arrow.visible and _return_arrow.get_rect().has_point(point)):
		return []
	var local := point - VIEW.position
	for layer in _rows():
		for i in Run.data.map[layer].size():
			if _node_rect(layer, i).grow(2).has_point(local):
				return [layer, i]
			if Run.reachable(layer, i) and _caption_rect(layer, i).has_point(local):
				return [layer, i]
	return []


func _gui_input(event: InputEvent) -> void:
	if not Run.active() or layer_overlay != null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var dir := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		scroll_target = clampf(scroll_target + dir * ROW_H * 0.75, 0.0, _max_scroll())
		return
	if event is InputEventMouseMotion:
		if dragging:
			drag_moved += event.relative.length()
			scroll_target = clampf(scroll_target + event.relative.y, 0.0, _max_scroll())
			scroll = scroll_target
		var h := [] if dragging else _node_at(event.position)
		if h != hovered and not h.is_empty() and Run.reachable(h[0], h[1]):
			Sfx.play("hover")
		hovered = h
		hovered_relic = -1
		for i in Run.data.get("relics", []).size():
			if _relic_rect(i).has_point(event.position):
				hovered_relic = i
		hovered_unit = -1
		for i in Run.data.army.size():
			if Rect2(_unit_pos(i), Vector2(32, 32)).has_point(event.position):
				hovered_unit = i
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = VIEW.has_point(event.position)
			drag_moved = 0.0
			return
		if not dragging:
			return
		dragging = false
		hovered = _node_at(event.position)
		if drag_moved > 6.0:
			return   # foi arrasto, não clique
		if not hovered.is_empty() and Run.reachable(hovered[0], hovered[1]):
			if Run.is_stop(hovered[0], hovered[1]):
				Run.visit(hovered[0], hovered[1])
				hovered = []
				_visit()
			else:
				var h: Array = hovered
				hovered = []
				_formation(h[0], h[1])
		elif not hovered.is_empty():
			Sfx.play("blocked")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and layer_overlay == null:
		if event.keycode == KEY_F and not event.echo:
			_formation()
		elif event.keycode == KEY_HOME:
			scroll_target = _focus_scroll()
		elif event.keycode in [KEY_UP, KEY_W]:
			scroll_target = clampf(scroll_target + ROW_H, 0.0, _max_scroll())
		elif event.keycode in [KEY_DOWN, KEY_S]:
			scroll_target = clampf(scroll_target - ROW_H, 0.0, _max_scroll())


# ---------------------------------------------------------------- desenho

## "Escaramuça: Cavalaria", "Tropa de elite: Guarda Cinzenta" (saves antigos: só o tipo).
func _battle_title(node: Dictionary) -> String:
	var tn := Run.troop_name(node)
	return _kind_name(node.kind) if tn == "" else "%s: %s" % [_kind_name(node.kind), tn]


func _kind_name(kind: String) -> String:
	return {"battle": "Escaramuça", "elite": "Tropa de elite", "boss": Run.BOSS_NAME, "chapel": "Capela",
		"shop": "Mercado", "grave": "Cemitério", "tavern": "Taverna"}[kind]


## Sombra oval no chão.
static func _shadow(ci: CanvasItem, c: Vector2, w: float, col := Color(0.04, 0.01, 0.03, 0.45)) -> void:
	ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
	ci.draw_circle(Vector2.ZERO, w / 2.0, col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _ring(ci: CanvasItem, c: Vector2, w: float, col: Color) -> void:
	ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
	ci.draw_arc(Vector2.ZERO, w / 2.0, 0, TAU, 28, col, 5.0)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Fumaça da chaminé / brasas: bolinhas que sobem e somem.
static func _puffs(ci: CanvasItem, at: Vector2, t: float, col: Color, rise := 14.0, n := 3) -> void:
	for k in n:
		var f := fmod(t * 0.5 + float(k) / n, 1.0)
		var p := at + Vector2(sin(f * 6.0 + k) * 2.0, -f * rise)
		ci.draw_circle(p.round(), 1.5 + f * 2.0, Color(col, (1.0 - f) * 0.7))


## Desenho da trilha, dentro da janela recortada (_view).
func _draw_map() -> void:
	if not Run.active():
		return
	var v := _view
	var d: Dictionary = Run.data
	var map: Array = d.map
	var pulse := 0.5 + 0.5 * sin(anim_t * 5.0)

	# chão: faixas sutis por camada e pedrinhas fixas (semente da campanha)
	v.draw_rect(Rect2(Vector2.ZERO, VIEW.size), GROUND)
	var rng := RandomNumberGenerator.new()
	rng.seed = d.seed
	for layer in range(-1, _rows()):
		var y := _layer_y(layer, scroll)
		if layer % 2 == 0:
			v.draw_rect(Rect2(0, y - ROW_H / 2, VIEW.size.x, ROW_H), GROUND_BAND)
		for k in 8:
			var px := Vector2(rng.randf_range(6, VIEW.size.x - 6), y + rng.randf_range(-ROW_H / 2, ROW_H / 2)).round()
			v.draw_rect(Rect2(px, Vector2(2, 1) if k % 2 else Vector2(1, 1)), Color(UI.ROSE, 0.45))

	# Trilhas percorridas em rosa, abertas em ouro e prévia em creme.
	var trails: Array = []
	for i in map[0].size():
		trails.append([-1, 0, 0, i])
	for layer in map.size() - 1:
		for i in map[layer].size():
			for j in map[layer][i].links:
				trails.append([layer, i, layer + 1, j])
	for tr in trails:
		var a := _node_center(tr[0], tr[1]) + Vector2(0, -4)
		var b := _node_center(tr[2], tr[3]) + Vector2(0, -4)
		var from_done: bool = tr[0] < 0 or map[tr[0]][tr[1]].done
		var walked: bool = from_done and map[tr[2]][tr[3]].done
		var open: bool = d.pos == [tr[0], tr[1]] and Run.reachable(tr[2], tr[3])
		var preview: bool = hovered == [tr[0], tr[1]] and tr[0] > d.pos[0]
		var c := Color("#29131e", 0.65)
		if open:
			c = Color(UI.GOLD, 0.72 + 0.28 * pulse)
		elif preview or walked:
			c = UI.CREAM_L if preview else UI.ROSE_L
		var mid := (a + b) / 2.0 + Vector2((b.x - a.x) * 0.15, 0)
		var steps := int(a.distance_to(b) / 5.0)
		for k in range(2, steps - 1):
			if k % 2 == 0:
				var t := float(k) / steps
				var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t).round()
				v.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), c)

	# cenário + construções, ordenados por altura para um ficar "na frente" do outro
	var items: Array = []
	for dc in _decor:
		var p: Vector2 = dc.pos + Vector2(0, scroll)
		if p.y > -24 and p.y < VIEW.size.y + 24:
			items.append([p.y, 0, dc.i, p])
	items.append([_layer_y(-1, scroll), 2, 0, _node_center(-1, 0)])
	for layer in map.size():
		for i in map[layer].size():
			var c := _node_center(layer, i)
			if c.y > -80 and c.y < VIEW.size.y + 70:
				items.append([c.y, 1, [layer, i], c])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		match it[1]:
			0:
				var r := MapArt.deco(it[2])
				v.draw_texture_rect_region(MapArt.TEX, Rect2(it[3] - Vector2(10, 18), r.size), r)
			1:
				_draw_node(v, it[2][0], it[2][1], pulse)
			2:
				_draw_camp(v, it[3])

	# o rei marca onde o exército está
	var kp: Vector2
	if d.pos[0] < 0:
		kp = _node_center(-1, 0) + Vector2(26, 2)
	else:
		kp = _node_center(d.pos[0], d.pos[1]) + Vector2(26, 4)
	var bob := roundf(absf(sin(anim_t * 3.0)) * 2.0)
	_shadow(v, kp, 20)
	UI.draw_piece(v, RemorseGame.KING, RemorseGame.WHITE, kp - Vector2(16, 29 + bob), false)

	_draw_boss_info(v)
	var next: int = d.pos[0] + 1
	if next < _rows():
		for i in map[next].size():
			if Run.reachable(next, i):
				_draw_caption(v, next, i)

	# Indica que ainda há etapas acima.
	if scroll < _max_scroll() - 2:
		_arrow(v, Vector2(VIEW.size.x / 2, 6), -1)


## Seta de retorno fixa na borda inferior. Aponta para o lado da posição atual.
func _draw_return_arrow() -> void:
	var dir := 1 if scroll > _focus_scroll() else -1
	var center := (_return_arrow.size * 0.5).round() + Vector2(0, 1 if _return_arrow.button_pressed else -2)
	var color := UI.WINE if _return_arrow.is_hovered() else UI.INK
	_return_arrow.draw_rect(Rect2(center + Vector2(-2, -7 if dir == 1 else 0), Vector2(4, 8)), color)
	for k in 5:
		var y := 2 * k - 2
		_return_arrow.draw_rect(Rect2(center + Vector2(-9 + k * 2, dir * y - 1), Vector2(18 - k * 4, 2)), color)


func _caption_rect(layer: int, i: int) -> Rect2:
	var c := _node_center(layer, i)
	return Rect2(c + Vector2(-45, 10), Vector2(90, 18))


func _draw_caption(v: Control, layer: int, i: int) -> void:
	var node: Dictionary = Run.data.map[layer][i]
	var r := _caption_rect(layer, i)
	var label := _kind_name(node.kind)
	var ink := UI.CREAM_L
	if node.kind not in Run.STOPS:
		label = "Elite" if node.kind == "elite" else "Chefe"
		if node.kind == "battle":
			label = Run.troop_name(node)
		if label.is_empty():
			label = "Batalha"
		ink = UI.GOLD if node.kind == "battle" else UI.ROSE_L
	var hot := hovered == [layer, i]
	v.draw_rect(r.grow(-1), UI.GOLD if hot else UI.INK)
	UI.pixel_frame(v, r, UI.INK if hot else UI.WINE, 1)
	var title_width := r.size.x
	if node.kind not in Run.STOPS:
		title_width -= 22
		var badge := Rect2(r.position + Vector2(title_width, 1), Vector2(21, 16))
		v.draw_rect(badge, UI.WINE if hot else ink)
		v.draw_string(UI.font(), badge.position + Vector2(0, 12), str(Run.material(node.enemy)),
			HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, UI.FS_UI, UI.CREAM_L if hot else UI.INK)
	v.draw_string(UI.font(), r.position + Vector2(0, 13), label, HORIZONTAL_ALIGNMENT_CENTER, title_width,
		UI.FS_UI, UI.INK if hot else ink)


func _draw_camp(v: Control, c: Vector2) -> void:
	_shadow(v, c, 34)
	v.draw_texture_rect_region(MapArt.TEX, Rect2(c - Vector2(18, 32), MapArt.R_CAMP.size), MapArt.R_CAMP)
	_puffs(v, c + Vector2(0, -24), anim_t * 1.6, UI.GOLD, 12, 4)


func _draw_node(v: Control, layer: int, i: int, pulse: float) -> void:
	var node: Dictionary = Run.data.map[layer][i]
	var kind: String = node.kind
	var c := _node_center(layer, i)
	var r := _node_rect(layer, i)
	var can := Run.reachable(layer, i)
	var blocking: bool = Run.data.get("blocked", []) == [layer, i]
	var hot := hovered == [layer, i]
	var w := r.size.x
	if kind in ["battle", "elite"]:
		_shadow(v, c, w * 1.05, Color("#7a4658", 0.7))   # chão batido sob a tropa
	_shadow(v, c, w * 0.9)
	if can:
		_ring(v, c, w * 0.95 + 6.0 * pulse, Color(UI.RED if blocking else UI.GOLD, 0.35 + 0.5 * pulse))
		r.position.y -= roundf(2.0 * absf(sin(anim_t * 3.0 + i)))
	if hot:
		r.position.y -= 3
	var shade := Color.WHITE
	if node.done:
		shade = Color(0.55, 0.45, 0.52)
	elif not can and kind != "boss":
		shade = Color(0.86, 0.8, 0.84)
	if hot and can:
		shade = Color(1.15, 1.12, 1.1)
	if kind in ["battle", "elite"]:
		_draw_squad(v, node, c, r.position.y - _node_rect(layer, i).position.y, shade)
	else:
		v.draw_texture_rect_region(MapArt.TEX, r, MapArt.building(kind), shade)
	if kind == "tavern" and not node.done:
		_puffs(v, r.position + Vector2(35, 8), anim_t + i, UI.CREAM_D, 16)
	if can:
		# setinha dourada pulando em cima
		var top := Vector2(r.get_center().x, r.position.y - 4 - roundf(absf(sin(anim_t * 4.0)) * 3.0)).round()
		v.draw_rect(Rect2(top + Vector2(-6, -2), Vector2(13, 2)), UI.INK)
		for k in 5:
			v.draw_rect(Rect2(top + Vector2(-5 + k, k), Vector2(11 - 2 * k, 1)), UI.GOLD)
		v.draw_rect(Rect2(top + Vector2(-1, 5), Vector2(3, 1)), UI.INK)
	if node.done:
		# bandeirinha creme: lugar já visitado
		var fp := c + Vector2(-w / 2.0 + 6, -4)
		v.draw_rect(Rect2(fp + Vector2(0, -12), Vector2(1, 12)), UI.INK)
		v.draw_rect(Rect2(fp + Vector2(1, -12), Vector2(6, 4)), UI.CREAM)


## Nome e poder do chefe ao lado da fortaleza.
func _draw_boss_info(v: Control) -> void:
	var r := _boss_info_rect()
	if r.end.y < 0 or r.position.y > VIEW.size.y:
		return
	var ci := v.get_canvas_item()
	var f := UI.font()
	var pw: Array = Run.boss_power()
	var np := Rect2(r.position, Vector2(r.size.x, 26))
	UI.draw_plaque(v, np, Run.BOSS_NAME, UI.FS_UI, UI.RED, UI.CREAM_L)
	var gw := maxf(r.size.x - 20, UI.plaque_width(pw[0]))
	var gp := Rect2(r.position + Vector2(roundf((r.size.x - gw) / 2.0), 32), Vector2(gw, 26))
	UI.draw_plaque(v, gp, pw[0], UI.FS_UI, UI.GOLD)
	v.draw_multiline_string(f, r.position + Vector2(4, 74), pw[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8,
		UI.FS_SMALL, -1, UI.CREAM)


func _arrow(v: Control, at: Vector2, dir: int) -> void:
	var bob := roundf(sin(anim_t * 4.0) * 2.0) * -dir
	for k in 4:
		v.draw_rect(Rect2(at + Vector2(-k - 1, (k * dir) + bob), Vector2(k * 2 + 3, 1)), UI.CREAM)


func _draw() -> void:
	if not Run.active():
		return
	var ci := get_canvas_item()
	var f := UI.font()
	var d: Dictionary = Run.data

	# moldura da janela do mapa
	var frame := VIEW.grow(4)
	draw_rect(frame, UI.INK)
	UI.pixel_frame(self, frame, UI.WINE, 2)

	# faixa de cima: menu e ouro em cima do exército, o título do ato numa faixa e as relíquias
	draw_rect(Rect2(0, 0, 640, TOP_H), Color(UI.INK, 0.9))
	draw_rect(Rect2(0, TOP_H, 640, 2), UI.WINE)
	draw_rect(Rect2(0, TOP_H + 2, 640, 1), Color(UI.INK, 0.6))
	UI.plaque_box().draw(ci, GOLD_BOX)
	MapArt.draw_icon(self, "gold", GOLD_BOX.position + Vector2(7, 5))
	draw_string(f, Vector2(GOLD_BOX.position.x + 28, UI.plaque_baseline(GOLD_BOX, UI.FS_TEXT)), str(d.gold),
		HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TEXT, UI.INK)
	_draw_banner(Vector2(_title_x(), TITLE_Y), Run.ACT_TITLE)
	var relics: Array = d.get("relics", [])
	for i in relics.size():
		var rr := _relic_rect(i)
		if i == hovered_relic:
			rr.position.y -= 2
		_slot.draw(ci, rr)
		draw_texture_rect_region(MapArt.TEX, Rect2(rr.position + Vector2(1, 0), Vector2(20, 20)), MapArt.relic(relics[i]))

	# exército (coluna da esquerda)
	_panel.draw(ci, ARMY_BOX)
	var ap := Rect2(ARMY_BOX.position.x + 8, ARMY_BOX.position.y - 10, ARMY_BOX.size.x - 16, 26)
	UI.draw_plaque(self, ap, "Exército (%d)" % d.army.size())
	draw_string(f, Vector2(46, 87), "Força", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI, UI.GOLD)
	draw_rect(Rect2(82, 75, 23, 16), UI.GOLD)
	draw_string(f, Vector2(82, 87), str(Run.army_strength()), HORIZONTAL_ALIGNMENT_CENTER, 23, UI.FS_UI, UI.INK)
	for i in 16:
		var cell := Rect2(_unit_pos(i) + Vector2(1, 0), Vector2(30, 36))
		draw_rect(cell, Color(UI.WINE if (i + i / 4) % 2 else UI.INK, 0.44))
	for i in d.army.size():
		var u: Dictionary = d.army[i]
		var p := _unit_pos(i)
		if i == hovered_unit:
			p.y -= 3
		if u.guilty:
			UI.draw_guilt_token(self, p)
		UI.draw_piece(self, u.type, RemorseGame.WHITE, p, true, UI.GUILT_TINT if u.guilty else Color.WHITE)
	for i in d.army.size():   # nuvens depois, por cima da fileira de cima
		if d.army[i].guilty:
			UI.draw_guilt_cloud(self, _unit_pos(i) - Vector2(0, 3 if i == hovered_unit else 0), anim_t, i * 0.23)
	var step: int = mini(d.pos[0] + 2, _rows())
	draw_string(f, Vector2(10, 295), "Etapa %d / %d" % [step, _rows()], HORIZONTAL_ALIGNMENT_CENTER, 132, UI.FS_UI, UI.CREAM)
	for k in _rows():
		var color := UI.GOLD if k == step - 1 else (UI.ROSE_L if k < step else UI.WINE)
		draw_rect(Rect2(22 + k * 11, 302, 9, 4), color)
	# rodapé do exército: vitórias, caídos, culpados
	draw_rect(Rect2(ARMY_BOX.position.x + 8, ARMY_BOX.end.y - 34, ARMY_BOX.size.x - 16, 1), UI.WINE)
	var stats := [["sword", d.wins], ["skull", d.fallen.size()], ["guilt", Run.guilty_units().size()]]
	for k in stats.size():
		var sp := _stat_rect(k).position
		MapArt.draw_icon(self, stats[k][0], sp)
		UI.outlined(self, sp + Vector2(18, 14), str(stats[k][1]), UI.FS_UI, UI.CREAM, -1, HORIZONTAL_ALIGNMENT_LEFT, 4)


## Centro do título: em cima do mapa, mas sem encostar nas relíquias.
func _title_x() -> float:
	var w := UI.plaque_width(Run.ACT_TITLE, UI.FS_TEXT, 44) + 36
	var right: float = 630.0 - Run.data.get("relics", []).size() * RELIC_SLOT - 8
	return minf(VIEW.get_center().x, right - w / 2)


## Faixa de pano com pontas recortadas atrás de uma placa (título do ato).
func _draw_banner(top_center: Vector2, text: String) -> void:
	var w := UI.plaque_width(text, UI.FS_TEXT, 44)
	var r := Rect2(roundf(top_center.x - w / 2), top_center.y, w, 30)
	for side in [-1, 1]:
		var x0: float = r.position.x + 6 if side < 0 else r.end.x - 6
		var xo: float = x0 + side * 24
		var y0 := r.position.y + 8
		var tail := PackedVector2Array([Vector2(x0, y0), Vector2(xo, y0), Vector2(xo - side * 7, y0 + 9),
			Vector2(xo, y0 + 18), Vector2(x0, y0 + 18)])
		for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			var ring := PackedVector2Array()
			for q in tail:
				ring.append(q + o)
			draw_colored_polygon(ring, UI.INK)
		draw_colored_polygon(tail, UI.ROSE_D)
		draw_rect(Rect2(minf(x0, xo) + 2, y0 + 14, absf(xo - x0) - 4, 2), UI.WINE)   # dobra de baixo
		draw_rect(Rect2(minf(x0, xo) + 2, y0, absf(xo - x0) - 4, 2), UI.ROSE)        # luz de cima
	UI.draw_plaque(self, r, text, UI.FS_TEXT)
	for x in [r.position.x + 10, r.end.x - 14]:   # losangos nos cantos da placa
		var c := Vector2(x + 2, r.position.y + 12)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3),
			c + Vector2(-3, 0)]), UI.ROSE)


## Dicas (ponto, soldado, relíquia ou estatística sob o mouse), por cima do mapa.
func _draw_tips() -> void:
	if not Run.active() or layer_overlay != null:
		return
	var d: Dictionary = Run.data
	var mouse := get_local_mouse_position()
	if not hovered.is_empty():
		var node: Dictionary = d.map[hovered[0]][hovered[1]]
		var title := _kind_name(node.kind)
		var tip := "%s  -  %d peças, força %d  -  %s" % [
			_battle_title(node), node.enemy.size() + 1, Run.material(node.enemy), Run.strength_word(node)]
		var sub := ""
		if Run.TROOPS.has(node.get("troop", "")):
			sub = Run.TROOPS[node.troop][1]
		if node.kind == "elite":
			var bonus := 2 if Run.has_relic("moeda") else 0
			sub = "Vitória: %d a %d de ouro e recruta de elite." % [8 + bonus, 10 + bonus]
			if d.get("relics", []).size() < Run.RELICS.size():
				sub += " Também oferece uma relíquia."
		if node.kind == "boss":
			tip = "%s  -  poder: %s" % [title, Run.boss_power()[0]]
		elif node.kind in Run.STOPS:
			tip = TIP[node.kind]
		if node.done:
			tip = (_battle_title(node) if node.kind in ["battle", "elite"] else title) \
				+ ("  -  derrotada" if node.kind in ["battle", "elite"] else "  (já passou por aqui)")
			sub = ""
		elif d.get("blocked", []) == hovered:
			tip = _battle_title(node) + "  -  o inimigo barra o caminho"
		if node.kind == "boss" or node.kind in Run.STOPS:
			sub = ""
		var r := _node_rect(hovered[0], hovered[1])
		r.position += VIEW.position
		var th := 26.0 if sub == "" else 40.0
		# Deixe as saídas acima do destino à vista durante a prévia.
		var below := r.end.y + (26 if Run.reachable(hovered[0], hovered[1]) else 6)
		var y := below if below + th < VIEW.end.y else r.position.y - th - 6
		_tip(tip, Vector2(r.get_center().x, y), Vector2.ZERO, sub)
	var relics: Array = d.get("relics", [])
	if hovered_relic >= 0 and hovered_relic < relics.size():
		var rel: Array = Run.RELICS[relics[hovered_relic]]
		var rr := _relic_rect(hovered_relic)
		_tip("%s: %s" % [rel[0], rel[1]], Vector2(rr.get_center().x, rr.end.y + 6), Vector2.ZERO)
	if hovered_unit >= 0 and hovered_unit < d.army.size():
		var u: Dictionary = d.army[hovered_unit]
		var label := "%s, %s%s" % [u.name, RemorseGame.NAME_PT[u.type], " (culpado)" if u.guilty else ""]
		if u.type == RemorseGame.KING:
			label = "%s, o Invicto. Não sente culpa: o povo sente por ele." % u.name
		var p := _unit_pos(hovered_unit)
		_tip(label, Vector2(p.x + 16, p.y - 30), Vector2.ZERO)
	for k in 3:
		var sr := _stat_rect(k)
		if sr.has_point(mouse):
			_tip(["vitórias", "caídos em batalha", "peças culpadas"][k], Vector2(sr.get_center().x, sr.position.y - 32), Vector2.ZERO)
	if Rect2(14, 71, 124, 25).has_point(mouse):
		_tip("Força das peças sem o rei. Compare com o número sob a tropa.", Vector2(180, 96), Vector2.ZERO)
	if GOLD_BOX.has_point(mouse):
		_tip("Ouro: ganho nas vitórias, gasto no mercado e na taverna", Vector2(GOLD_BOX.get_center().x + 80, GOLD_BOX.end.y + 6), Vector2.ZERO)


## Plaquinha de dica centrada em x; usa `alt` se não couber em cima. `sub` é uma segunda
## linha menor (a descrição da tropa).
func _tip(text: String, at: Vector2, alt: Vector2, sub := "") -> void:
	var c := _tips
	var f := UI.font()
	var w := UI.plaque_width(text, UI.FS_UI, 24)
	if sub != "":
		w = maxf(w, UI.plaque_width(sub, UI.FS_SMALL, 24))
	var tp := Vector2(clampf(at.x - w / 2, 8, 632 - w), at.y)
	if tp.y < 40 and alt != Vector2.ZERO:
		tp.y = alt.y
	if sub == "":
		UI.draw_plaque(c, Rect2(tp.round(), Vector2(w, 26)), text)
		return
	var r := Rect2(tp.round(), Vector2(w, 40))
	UI.plaque_box().draw(c.get_canvas_item(), r)
	c.draw_string(f, r.position + Vector2(0, 15), text, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_UI, UI.INK)
	c.draw_string(f, r.position + Vector2(0, 29), sub, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_SMALL, UI.WINE)


## Cena ilustrada das paradas: a construção em 2x num cantinho com árvores e chão.
class SceneCard extends Control:
	var kind := "chapel"
	var t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(136, 128)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("#24121c"))
		draw_rect(Rect2(0, size.y - 34, size.x, 34), UI.PLUM)
		for k in 9:   # estrelinhas
			var sp := Vector2(fmod(k * 37.0 + 11.0, size.x - 8) + 4, fmod(k * 23.0 + 5.0, 40) + 4)
			draw_rect(Rect2(sp.round(), Vector2(1, 1)), Color(UI.CREAM, 0.4 + 0.4 * sin(t * 2.0 + k)))
		var foot := Vector2(size.x / 2.0, size.y - 12)
		var deco := [[0, Vector2(13, size.y - 20)], [1, Vector2(size.x - 13, size.y - 22)], [4, Vector2(28, size.y - 4)],
			[5, Vector2(size.x - 30, size.y - 3)]]
		for dc in deco:
			var dr := MapArt.deco(dc[0])
			draw_texture_rect_region(MapArt.TEX, Rect2(dc[1] - Vector2(10, 18), dr.size), dr)
		draw_set_transform(foot, 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 46, Color(0.04, 0.01, 0.03, 0.5))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var reg := MapArt.building(kind)
		var scale := 2.0 if reg.size.x <= 52 else 1.5
		var sz := reg.size * scale
		var pos := (foot - Vector2(sz.x / 2.0, sz.y - 10.0)).round()
		draw_texture_rect_region(MapArt.TEX, Rect2(pos, sz), reg)
		if kind == "tavern":
			for k in 3:
				var f := fmod(t * 0.5 + k / 3.0, 1.0)
				var pp := pos + Vector2(70, 14) + Vector2(sin(f * 6.0 + k) * 3.0, -f * 22.0)
				draw_circle(pp.round(), 2.0 + f * 3.0, Color(UI.CREAM_D, (1.0 - f) * 0.7))
		elif kind == "chapel":
			draw_circle(pos + Vector2(48, 40), 9, Color(UI.GOLD, 0.12 + 0.1 * sin(t * 2.0)))
		elif kind == "grave":
			draw_circle(pos + Vector2(52, 78), 3, Color(UI.GOLD, 0.2 + 0.15 * sin(t * 13.0)))
		UI.pixel_frame(self, r, UI.WINE, 2)


## Tabuleirinho da formação: as 2 primeiras fileiras, com as peças do exército.
## Clique numa peça e depois noutra casa (ou arraste) para trocar; salva na hora.
class FormationBoard extends Control:
	signal history_changed(empty: bool)

	const SQ := 32
	const ORIGIN := Vector2(14, 16)
	const LIGHT := Color("#efd9b0")
	const DARK := Color("#a9606c")

	var history: Array[Dictionary] = []
	var place := {}      ## uid -> casa (0..15)
	var units := {}      ## uid -> soldado
	var selected := -1
	var hovered := -1
	var drag_from := -1
	var drag_moved := 0.0
	var mouse := Vector2.ZERO
	var squash := {}     ## casa -> tempo restante do "amassadinho"
	var t := 0.0
	var info: Label

	func _init() -> void:
		custom_minimum_size = Vector2(ORIGIN.x + SQ * 8 + 4, ORIGIN.y + SQ * 2 + 14)
		mouse_filter = Control.MOUSE_FILTER_STOP
		for u in Run.data.army:
			units[u.uid] = u
		place = Run.placement()

	func _sq_at(p: Vector2) -> int:
		var q := (p - ORIGIN) / SQ
		if q.x < 0 or q.y < 0 or q.x >= 8 or q.y >= 2:
			return -1
		return (1 - int(q.y)) * 8 + int(q.x)

	func _sq_rect(s: int) -> Rect2:
		return Rect2(ORIGIN + Vector2(s % 8, 1 - s / 8) * SQ, Vector2(SQ, SQ))

	func _uid_at(s: int) -> int:
		for uid in place:
			if place[uid] == s:
				return uid
		return -1

	func _swap(a: int, b: int) -> void:
		_remember()
		var ua := _uid_at(a)
		var ub := _uid_at(b)
		if ua >= 0:
			place[ua] = b
		if ub >= 0:
			place[ub] = a
		squash[a] = 0.18
		squash[b] = 0.18
		Sfx.play("move")
		Run.set_placement(place)
		update_info()

	func _remember() -> void:
		history.append(place.duplicate())
		history_changed.emit(false)

	func undo() -> void:
		if history.is_empty():
			return
		place = history.pop_back()
		history_changed.emit(history.is_empty())
		selected = -1
		Run.set_placement(place)
		update_info()

	func reset() -> void:
		var initial := Run.default_placement()
		if place == initial:
			selected = -1
			update_info()
			return
		_remember()
		place = initial
		Run.set_placement(place)
		selected = -1
		for uid in place:
			squash[place[uid]] = 0.18
		Sfx.play("castle")
		update_info()

	func update_info() -> void:
		if info == null:
			return
		var s := hovered if hovered >= 0 else selected
		var uid := _uid_at(s) if s >= 0 else -1
		if uid < 0:
			info.text = "Seu exército: %d peças" % units.size()
			return
		var u: Dictionary = units[uid]
		info.text = "%s, %s%s" % [u.name, RemorseGame.NAME_PT[u.type], "  (culpado)" if u.guilty else ""]

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			mouse = event.position
			if drag_from >= 0:
				drag_moved += event.relative.length()
			var h := _sq_at(event.position)
			if h != hovered:
				hovered = h
				update_info()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var s := _sq_at(event.position)
			if event.pressed:
				if selected >= 0 and s >= 0 and s != selected:
					_swap(selected, s)
					selected = -1
					drag_from = -1
					return
				if s >= 0 and _uid_at(s) >= 0 and s != selected:
					selected = s
					drag_from = s
					drag_moved = 0.0
					Sfx.play("select")
				else:
					selected = -1
					drag_from = -1
				update_info()
			else:
				if drag_from >= 0 and drag_moved > 4.0:
					if s >= 0 and s != drag_from:
						_swap(drag_from, s)
					selected = -1
				drag_from = -1

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			hovered = -1
			update_info()

	func _process(delta: float) -> void:
		t += delta
		for k in squash.keys():
			squash[k] -= delta
			if squash[k] <= 0.0:
				squash.erase(k)
		queue_redraw()

	func _draw() -> void:
		var f := UI.font()
		var br := Rect2(ORIGIN, Vector2(SQ * 8, SQ * 2))
		draw_rect(br.grow(3), UI.INK)
		for s in 16:
			var r := _sq_rect(s)
			draw_rect(r, LIGHT if (s % 8 + s / 8) % 2 == 1 else DARK)
			if s == selected:
				draw_rect(r, Color(UI.GOLD, 0.3))
				UI.pixel_frame(self, r, UI.GOLD, 2)
			elif s == hovered:
				UI.pixel_frame(self, r, Color(1, 1, 1, 0.6))
		for k in 8:
			draw_string(f, ORIGIN + Vector2(k * SQ + 14, SQ * 2 + 13), "abcdefgh"[k], HORIZONTAL_ALIGNMENT_LEFT, -1,
				UI.FS_SMALL, UI.ROSE_L)
		for k in 2:
			draw_string(f, ORIGIN + Vector2(-11, (1 - k) * SQ + 19), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1,
				UI.FS_SMALL, UI.ROSE_L)
		var dragging := drag_from >= 0 and drag_moved > 4.0
		var clouds: Array = []
		for uid in place:
			var s: int = place[uid]
			var u: Dictionary = units[uid]
			var p := _sq_rect(s).position
			if dragging and s == drag_from:
				draw_rect(Rect2(p, Vector2(SQ, SQ)), Color(UI.INK, 0.25))
				continue
			if s == selected:
				p.y -= 2.0 + roundf(absf(sin(t * 8.0)) * 2.0)
			var sc := Vector2.ONE
			if squash.has(s):
				var k: float = squash[s] / 0.18
				sc = Vector2(1.0 + 0.2 * k, 1.0 - 0.18 * k)
			if u.guilty:
				UI.draw_guilt_token(self, p)
			draw_set_transform(p + Vector2(16, 32), 0.0, sc)
			UI.draw_piece(self, u.type, RemorseGame.WHITE, Vector2(-16, -32), false, UI.GUILT_TINT if u.guilty else Color.WHITE)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			if u.guilty:
				clouds.append([p, s * 0.31])
		for cl in clouds:
			UI.draw_guilt_cloud(self, cl[0], t, cl[1])
		if dragging:
			var uid := _uid_at(drag_from)
			if uid >= 0:
				var u: Dictionary = units[uid]
				UI.draw_piece(self, u.type, RemorseGame.WHITE, (mouse - Vector2(16, 24)).round(), true,
					UI.GUILT_TINT if u.guilty else Color.WHITE)
