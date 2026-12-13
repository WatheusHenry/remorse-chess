extends Control
## Mapa da campanha (vertical): começa no acampamento, embaixo, e sobe até a fortaleza
## do chefe. Role com a roda do mouse, arrastando ou com ↑/↓. À esquerda o exército;
## em cima o ouro e as relíquias. O mapa mostra as tropas e as construções.
## Cada parada tem uma moldura própria e ações no centro.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const TOP_H := 36.0                       ## faixa escura de cima (menu, ouro, título, relíquias)
const MENU_BTN := Rect2(10, 4, 64, 30)
const ARMY_BOX := Rect2(10, 54, 132, 296)
const VIEW := Rect2(Vector2(152, 44), MapLayout.SIZE)
const SCROLL_STEP := 104.0
const GOLD_BOX := Rect2(82, 4, 60, 30)
const TITLE_Y := 4.0
const RELIC_SLOT := 24.0
const GROUND := Color("#4d2b3c")        ## chão do mapa (terra rosada, como a mesa)
const GROUND_BAND := Color("#56303f")
const STOP_ACTION := {
	"chapel": "Absolver o exército",
	"shop": "Comprar",
	"grave": "Reviver uma peça",
	"tavern": "Recrutar",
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
var _trails: Array = []
var _ground: Array[Rect2] = []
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
	_build_trails()
	_build_decor()
	# começa mostrando a próxima camada a escolher
	scroll_target = _focus_scroll()
	scroll = scroll_target
	var hold := HoldReset.new("Reiniciar run")
	hold.allowed = func(): return layer_overlay == null and Run.data.get("outcome", "") == ""
	hold.triggered.connect(func(): Run.restart_pending = true; Fx.change_scene(MENU_SCENE))
	add_child(hold)
	_check_overlays()


## Mostra o que estiver pendente: falas, fim da campanha, recompensa ou parada.
func _check_overlays() -> void:
	if layer_overlay != null:
		return
	var d: Dictionary = Run.data
	if d.outcome == "act_won":
		_act_won()
	elif Run.reward_pending():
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
	hovered = []
	var dialogue := lines.map(func(line): return [line[0], line[1].format(names)])
	layer_overlay = Dialogue.open(self, dialogue, func(): layer_overlay = null)


func _close_overlay() -> void:
	if layer_overlay != null:
		layer_overlay.queue_free()
		layer_overlay = null


func _relic_details(title: String, text: String) -> void:
	var vb := UI.overlay(self, title, 360)
	layer_overlay = vb.get_meta("overlay")
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.custom_minimum_size = Vector2(340, 0)
	rt.text = text
	vb.add_child(rt)
	vb.add_child(UI.button("Voltar", _close_overlay))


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
	b.custom_minimum_size = Vector2(width, 80 if sub == "" else 104)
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
		var sl := UI.label(sub, UI.FS_UI, UI.WINE)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(_ignore_mouse(sl))
	if price > 0:
		vb.add_child(_gold_row(str(price), UI.INK))
	elif price == 0:
		var fl := UI.label("grátis", UI.FS_UI, UI.ROSE_D)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(_ignore_mouse(fl))
	if disabled:
		vb.modulate = Color(1, 1, 1, 0.7)
	return b


## Botão largo de relíquia: ícone, nome, descrição e preço (price <= 0 = sem preço).
func _relic_button(key: String, price: int, cb: Callable, disabled := false, wide := false) -> Button:
	var r: Array = Run.RELICS[key]
	var b := UI.button("", cb)
	wide = wide or price > 0
	b.custom_minimum_size = Vector2(290, 62 if wide else 52)
	b.disabled = disabled
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -10
	hb.offset_bottom = -4
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	hb.add_child(_tex_rect(MapArt.relic_texture(key), 2))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	vb.add_child(_ignore_mouse(UI.label(r[0], UI.FS_UI, UI.INK)))
	var dl := UI.label(r[1], UI.FS_UI if wide else UI.FS_SMALL, UI.WINE)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD
	if wide:
		dl.add_theme_constant_override("line_spacing", -2)
	vb.add_child(_ignore_mouse(dl))
	if price > 0:
		hb.add_child(_gold_row(str(price), UI.INK))
	if disabled:
		hb.modulate = Color(1, 1, 1, 0.7)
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
		hb.modulate = Color(1, 1, 1, 0.7)
	return b


## Vitória e relíquias de elite mantêm a ilustração da batalha.
func _reward_panel(kind: String, title: String, flavor: String) -> VBoxContainer:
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
	var col := _reward_panel("battle", "Vitória!", "")
	var gold: int = Run.data.last_report.get("gold", 0)
	var gr := _gold_row("+%d de ouro   (total %d)" % [gold, Run.data.gold])
	gr.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_child(gr)
	if Run.data.last_report.has("relic"):
		col.add_child(UI.label("Oráculo  ·  " + Run.RELICS[Run.data.last_report.relic][0], UI.FS_UI, UI.GOLD))
	col.add_child(_wrap_label(_fallen_text(), UI.C_DIM))
	var close := func(t: int):
		Run.take_reward(t)
		_close_overlay()
		if t > 0:
			Sfx.play("promote")
		_check_overlays()
	if Run.data.reward.is_empty() or Run.army_full():
		col.add_child(UI.button("Seguir viagem", close.bind(0)))
		return
	var recruit: int = Run.data.reward.front()
	col.add_child(_card(_piece_tex(recruit), "Recrutar " + RemorseGame.NAME_PT[recruit], 0, close.bind(recruit)))
	col.add_child(UI.button("Seguir sem recrutar", close.bind(0)))


func _relic_offer() -> void:
	var col := _reward_panel("elite", "Relíquia", "Os vencidos deixaram algo para trás.")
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
	var hint := "Arraste ou clique na peça e no destino."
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
		if node.kind in Run.RECRUIT_CHANCE:
			var gold := Run.victory_gold(node.kind, 0)
			hint = "%d a %d de ouro" % [gold, Run.victory_gold(node.kind, 2)]
			if not Run.army_full() and Run.RECRUIT_CHANCE[node.kind] > 0:
				hint += "  /  Recruta %d%%" % Run.RECRUIT_CHANCE[node.kind]
			if node.kind in ["elite", "arena"] and Run.data.relics.size() < Run.available_relics().size():
				hint += "  /  Relíquia"
	else:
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

## A moldura permanece no lugar ao comprar ou recrutar.
func _visit() -> void:
	var node := Run.visit_node()
	var panel := StopPanel.new(node.kind, _kind_name(node.kind))
	var col := UI.overlay(self, "", StopPanel.WIDTH, panel)
	layer_overlay = col.get_meta("overlay")
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	_fill_visit(col, node)


func _notice(col: VBoxContainer, text: String, color := UI.CREAM_L) -> void:
	var label := _wrap_label(text, color, 398)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(label)


func _fill_visit(col: VBoxContainer, node: Dictionary, msg := "") -> void:
	for child in col.get_children():
		col.remove_child(child)
		child.queue_free()
	var panel: StopPanel = col.get_parent()
	if node.kind in ["shop", "tavern", "forge", "dice", "event", "camp"]:
		panel.gold = Run.data.gold
		panel.queue_redraw()
	var again := func(text: String): _fill_visit(col, node, text)
	if node.get("used", false):
		var finished := {"chapel": "A oração terminou.", "tavern": "O novo recruta já está no exército.",
			"grave": "Você já trouxe uma peça de volta."}
		_notice(col, msg if msg != "" else node.get("result", finished.get(node.kind, "")), UI.GOLD)
	else:
		match node.kind:
			"shop": _market(col, node, again, msg)
			"tavern": _tavern(col, node, again)
			"chapel": _chapel(col, node, again)
			"grave": _cemetery(col, node, again)
			_: _special_stop(col, node, again)
	var exit_row := CenterContainer.new()
	col.add_child(exit_row)
	exit_row.add_child(UI.button("Seguir viagem", func():
		Run.leave_visit()
		_close_overlay()
		scroll_target = _focus_scroll()
		_check_overlays(), 168))


func _confirm_stop(title: String, message: String, action: String, accept: Callable) -> void:
	var col := UI.overlay(layer_overlay, title, 324)
	var prompt: Control = col.get_meta("overlay")
	if message != "":
		col.add_child(_wrap_label(message))
	col.add_child(UI.button(action, func():
		prompt.queue_free()
		accept.call()))
	col.add_child(UI.button("Cancelar", prompt.queue_free))


func _special_stop(col: VBoxContainer, node: Dictionary, again: Callable) -> void:
	var options := Roadside.choices(Run)
	var key: String = node.get("event", node.kind)
	var hint: String = Roadside.INTRO.get(key, "")
	if key == "altar" and not node.offer.is_empty():
		var relic: Array = Run.RELICS[node.offer[0]]
		hint = "Sacrifique um soldado por %s. %s" % [relic[0], relic[1]]
	if options.is_empty():
		match key:
			"forge": hint = "Ouro insuficiente. A têmpera custa 4." if Run.data.gold < 4 else "Todos já receberam a têmpera."
			"altar", "oracle": hint = "Não há relíquias disponíveis." if node.offer.is_empty() else "Poupe seu último soldado."
			"dice": hint = "A aposta mínima é de 2 de ouro."
			_: hint += " Hoje você só pode seguir viagem."
	_notice(col, hint)
	var apply := func(id):
		var result := Roadside.act(Run, id)
		if result != "":
			Sfx.play("pop")
			again.call(result)
	var grid := GridContainer.new()
	grid.columns = 4 if key in ["forge", "altar"] else 1
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	col.add_child(grid)
	for opt in options:
		var id = opt[0]
		var btn: Button
		if key in ["forge", "altar"]:
			var unit := Run.unit_by_uid(id)
			var verb := "Sacrificar" if key == "altar" else "Forjar por 4 de ouro"
			btn = UI.button(unit.name, _confirm_stop.bind(unit.name, hint, verb, apply.bind(id)))
			btn.icon = _piece_tex(unit.type)
			btn.add_theme_constant_override("icon_max_width", 18)
			btn.add_theme_font_size_override("font_size", UI.FS_UI)
		elif key == "oracle":
			btn = _relic_button(id, -1, apply.bind(id), false, true)
		elif id is String and id == "guard":
			var info := "O peão deixa o exército em definitivo. %s" % Run.RELICS[node.offer[0]][1]
			btn = UI.button(opt[1], _confirm_stop.bind("Proteger a aldeia?", info, "Deixar o peão", apply.bind(id)))
		elif key == "library":
			btn = UI.button(opt[1], _confirm_stop.bind(opt[1], MemoryBook.POWERS[id][1], "Aprender", apply.bind(id)))
			btn.tooltip_text = MemoryBook.POWERS[id][1]
		else:
			btn = UI.button(opt[1], apply.bind(id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(btn)


func _market(col: VBoxContainer, node: Dictionary, again: Callable, msg: String) -> void:
	var full := Run.army_full()
	var hint := "Escolha uma peça para recrutar."
	if node.stock.is_empty():
		hint = "O mascate já vendeu todas as peças."
	elif full:
		hint = "Exército cheio."
	elif not node.stock.any(func(t): return Run.PRICE[t] <= Run.data.gold):
		hint = "Ouro insuficiente para recrutar."
	_notice(col, msg if msg != "" else hint, UI.GOLD if msg != "" else UI.CREAM_L)
	if not node.stock.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		col.add_child(row)
		for k in node.stock.size():
			var t: int = node.stock[k]
			var card := _card(_piece_tex(t), RemorseGame.NAME_PT[t], Run.PRICE[t], func():
				if Run.buy(k):
					Sfx.play("promote")
					again.call("%s entrou no exército." % Run.data.army.back().name),
				Run.data.gold < Run.PRICE[t] or full)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(card)
	var rk: String = node.get("relic", "")
	if rk != "" and rk != Run.data.get("promised") and not Run.has_relic(rk):
		col.add_child(_relic_button(rk, Run.RELIC_PRICE, func():
			if Run.buy_relic():
				Sfx.play("absolved")
				again.call("Você guardou a relíquia %s." % Run.RELICS[rk][0]),
			Run.data.gold < Run.RELIC_PRICE))
	col.add_child(_gold_button("Indulgência · Absolve a peça mais forte com culpa", Run.INDULGENCE, func():
		var nm := Run.buy_indulgence()
		if nm != "":
			Sfx.play("absolved")
			again.call("%s recebeu o perdão." % nm),
		Run.data.gold < Run.INDULGENCE or Run.guilty_units().is_empty()))


func _tavern(col: VBoxContainer, node: Dictionary, again: Callable) -> void:
	var full := Run.army_full()
	_notice(col, "Exército cheio." if full else "Escolha um recruta. Um café evita a culpa.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for k in node.recruits.size():
		var t: int = node.recruits[k]
		var immune := t == RemorseGame.KNIGHT and Run.has_relic("ferradura")
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cv)
		cv.add_child(_card(_piece_tex(t), RemorseGame.NAME_PT[t], 0, func():
			var nm := Run.hire(k, false)
			if nm != "":
				Sfx.play("promote" if immune else "guilt")
				again.call("%s entrou sem culpa graças à Ferradura." % nm if immune else "%s entrou no exército com culpa." % nm),
			full, "Sem culpa com a Ferradura" if immune else "Chega bêbado e com culpa"))
		cv.add_child(_gold_button("Pagar café", Run.SOBER_PRICE, func():
			var nm := Run.hire(k, true)
			if nm != "":
				Sfx.play("promote")
				again.call("%s tomou um café e entrou sem culpa." % nm),
			full or Run.data.gold < Run.SOBER_PRICE))


func _chapel(col: VBoxContainer, node: Dictionary, again: Callable) -> void:
	var guilty := Run.guilty_units()
	if guilty.is_empty():
		_notice(col, "Nenhuma peça carrega culpa.")
	else:
		_notice(col, "Uma peça carrega culpa." if guilty.size() == 1 else "%d peças carregam culpa." % guilty.size())
		col.add_child(_unit_strip(guilty))
	var action := "Acender uma vela" if guilty.is_empty() else "Rezar e absolver todos"
	col.add_child(UI.button(action, func():
		var n := Run.pray()
		node.used = true
		Run.save()
		Sfx.play("absolved")
		again.call("Todos estão livres da culpa." if n > 0 else "Vocês acendem uma vela e seguem em paz.")))


func _cemetery(col: VBoxContainer, node: Dictionary, again: Callable) -> void:
	var fallen: Array = Run.data.fallen
	if fallen.is_empty():
		_notice(col, "Nenhum dos seus está enterrado aqui. Ainda.")
		return
	var status := "Volta sem culpa pela Mortalha." if Run.has_relic("mortalha") else "Volta com culpa."
	_notice(col, "Exército cheio." if Run.army_full() else "Escolha quem reviver. " + status)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	var start := maxi(0, fallen.size() - 8)
	for k in range(fallen.size() - 1, start - 1, -1):
		var u: Dictionary = fallen[k]
		var card := _card(_piece_tex(u.type), u.name, -1, func():
			var nm := Run.resurrect(k)
			if nm != "":
				node.used = true
				Run.save()
				Sfx.play("guilt" if Run.data.army.back().guilty else "absolved")
				again.call("%s voltou com culpa." % nm if Run.data.army.back().guilty else "%s voltou sem culpa graças à Mortalha." % nm),
			Run.army_full(), "", 94)
		card.custom_minimum_size.y = 66
		grid.add_child(card)


## Fileira de miniaturas das peças (ex.: os culpados na capela).
func _unit_strip(units: Array) -> HFlowContainer:
	var fl := HFlowContainer.new()
	fl.alignment = FlowContainer.ALIGNMENT_CENTER
	fl.add_theme_constant_override("h_separation", 2)
	for u in units:
		var tr := _tex_rect(_piece_tex(u.type))
		tr.tooltip_text = u.name
		tr.mouse_filter = Control.MOUSE_FILTER_PASS
		fl.add_child(tr)
	return fl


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
	return maxf(0.0, MapLayout.TOP - _node_center(_rows() - 1, 0, 0.0).y)


## Mantém o rei perto da base da janela e mostra os próximos destinos.
func _focus_scroll() -> float:
	var pos: Array = Run.data.pos
	var here := _node_center(pos[0], pos[1], 0.0)
	return clampf(MapLayout.CAMP.y - here.y, 0.0, _max_scroll())


## O desenho, as placas e o clique usam a mesma posição arredondada.
func _node_center(layer: int, i: int, scr := INF) -> Vector2:
	if scr == INF:
		scr = scroll
	var point := MapLayout.CAMP if layer < 0 else Vector2(Run.data.map[layer][i].point)
	return point + Vector2(0, roundf(scr))


## Retângulo do desenho do ponto (o pé fica em _node_center). Batalhas mostram as
## peças inimigas; o resto mostra a construção.
func _node_rect(layer: int, i: int, scr := INF) -> Rect2:
	var kind: String = Run.data.map[layer][i].kind
	var sz := Vector2(52, 52) if kind in Roadside.NAMES else MapArt.building(kind).size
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


## Calcula as curvas uma só vez. A mesma trilha delimita o espaço livre para as árvores.
func _build_trails() -> void:
	_trails.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = Run.data.seed + 13
	for layer in range(-1, _rows() - 1):
		var targets: Array = Run.data.map[layer + 1]
		var row: Array = Run.data.map[layer] if layer >= 0 else [{"links": range(targets.size()), "point": MapLayout.CAMP}]
		# As curvas passam entre o prédio mais alto da origem e a placa mais baixa do destino.
		var high: float = row[0].point.y
		var low: float = targets[0].point.y
		var buildings: Array[Rect2] = []
		var captions: Array[Rect2] = []
		for i in row.size():
			high = minf(high, row[i].point.y)
			if layer >= 0:
				buildings.append(_node_rect(layer, i, 0.0).grow(6))
		for j in targets.size():
			low = maxf(low, targets[j].point.y)
			captions.append(_caption_rect(layer + 1, j, 0.0).grow(5))
		for i in row.size():
			var links: Array = row[i].links
			for branch in links.size():
				var j: int = links[branch]
				var a := _node_center(layer, i, 0.0) - Vector2(0, 4)
				var b := _node_center(layer + 1, j, 0.0)
				var fan := branch - (links.size() - 1) * 0.5
				var turn := rng.randf_range(-32, 32)
				var start := (b.x - a.x) * 0.12 + fan * 34 + turn * 0.3
				var path := Curve2D.new()
				path.add_point(a, Vector2.ZERO, Vector2(start, high - 56 - a.y))
				path.add_point(b, Vector2(turn, low + 46 - b.y))
				var dots := _trail_dots(path)
				if _overlaps(dots, buildings, i) or _overlaps(dots, captions, j):
					dots = _detour(a, b, high, low)
				_trails.append({"from": [layer, i], "to": [layer + 1, j], "dots": dots})


func _trail_dots(path: Curve2D) -> PackedVector2Array:
	var dots := PackedVector2Array()
	for k in range(12, int(path.get_baked_length()) - 6, 9):
		dots.append(path.sample_baked(k).round())
	return dots


func _overlaps(dots: PackedVector2Array, boxes: Array[Rect2], skip: int) -> bool:
	for i in boxes.size():
		if i == skip:
			continue
		for dot in dots:
			if boxes[i].has_point(dot):
				return true
	return false


## Usa o espaço livre entre as etapas para contornar um prédio ou placa vizinha.
func _detour(a: Vector2, b: Vector2, high: float, low: float) -> PackedVector2Array:
	var path := Curve2D.new()
	var bend := clampf((b.x - a.x) * 0.34, -54, 54)
	var tangent := Vector2(bend * 0.52, 0)
	path.add_point(a, Vector2.ZERO, Vector2(bend * 0.4, (high - 55 - a.y) * 0.8))
	path.add_point(Vector2(a.x + bend, high - 55), -tangent, tangent)
	path.add_point(Vector2(b.x - bend, low + 36), -tangent, tangent)
	path.add_point(b, Vector2(0, (low + 36 - b.y) * 0.8))
	return _trail_dots(path)


func _build_decor() -> void:
	_decor.clear()
	_ground.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = Run.data.seed + 7
	var reserved := [_boss_info_rect(0.0).grow(12), Rect2(MapLayout.CAMP - Vector2(32, 46), Vector2(88, 60))]
	for layer in _rows():
		for i in Run.data.map[layer].size():
			var foot := _node_center(layer, i, 0.0)
			var above := MapLayout.TOP if Run.data.map[layer][i].kind == "boss" else 68
			reserved.append(Rect2(foot - Vector2(54, above), Vector2(108, above + 46)))
	var top := -_max_scroll()
	# Pequenas manchas de terra e grupos de vegetação sem faixas horizontais.
	for k in int((VIEW.size.y - top) / 5):
		var pos := Vector2(rng.randi_range(0, int(VIEW.size.x)), rng.randi_range(int(top), int(VIEW.size.y)))
		var radius := rng.randi_range(12, 46)
		if k % 3 == 0:
			for band in range(-2, 3):
				var w := radius * (1.0 - absf(band * 0.24)) + rng.randi_range(-4, 4)
				_ground.append(Rect2(pos + Vector2(-w, band * 6), Vector2(2 * w, 6)))
		if k % 2 == 0:
			_ground.append(Rect2(pos, Vector2(2, 1)))
		if pos.x < 11 or pos.x > VIEW.size.x - 11:
			continue
		if reserved.any(func(r): return r.has_point(pos)):
			continue
		if _near_trail(pos - Vector2(0, 7)):
			continue
		var idx: int = [0, 0, 1, 1, 2, 3, 4, 4, 5, 6, 7][rng.randi_range(0, 10)]
		_decor.append({"pos": pos, "i": idx})
		reserved.append(Rect2(pos - Vector2(14, 14), Vector2(28, 28)))


func _near_trail(pos: Vector2) -> bool:
	for trail in _trails:
		for dot in trail.dots:
			if pos.distance_squared_to(dot) < 16 * 16:
				return true
	return false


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
		scroll_target = clampf(scroll_target + dir * SCROLL_STEP * 0.75, 0.0, _max_scroll())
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
			for i in Run.data.relics.size():
				if _relic_rect(i).has_point(event.position):
					var relic: Array = Run.RELICS[Run.data.relics[i]]
					hovered_relic = -1
					_relic_details(relic[0], relic[1])
					return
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
			scroll_target = clampf(scroll_target + SCROLL_STEP, 0.0, _max_scroll())
		elif event.keycode in [KEY_DOWN, KEY_S]:
			scroll_target = clampf(scroll_target - SCROLL_STEP, 0.0, _max_scroll())


# ---------------------------------------------------------------- desenho

## "Escaramuça: Cavalaria", "Tropa de elite: Guarda Cinzenta" (saves antigos: só o tipo).
func _battle_title(node: Dictionary) -> String:
	var tn := Run.troop_name(node)
	return _kind_name(node.kind) if tn == "" else "%s: %s" % [_kind_name(node.kind), tn]


func _kind_name(kind: String) -> String:
	if Roadside.NAMES.has(kind):
		return Roadside.NAMES[kind]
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


## Desenho da trilha, dentro da janela recortada (_view).
func _draw_map() -> void:
	if not Run.active():
		return
	var v := _view
	var d: Dictionary = Run.data
	var map: Array = d.map
	var pulse := 0.5 + 0.5 * sin(anim_t * 5.0)

	v.draw_rect(Rect2(Vector2.ZERO, VIEW.size), GROUND)
	var shift := Vector2(0, roundf(scroll))
	for patch in _ground:
		var rect: Rect2 = patch
		rect.position += shift
		if rect.end.y >= 0 and rect.position.y <= VIEW.size.y:
			v.draw_rect(rect, GROUND_BAND if rect.size.y > 1 else Color(UI.ROSE, 0.45))

	# Desenha por último os caminhos que podem ser escolhidos, mesmo nos cruzamentos.
	for active in [false, true]:
		for trail in _trails:
			var src: Array = trail.from
			var dst: Array = trail.to
			var walked: bool = (src[0] < 0 or map[src[0]][src[1]].done) and map[dst[0]][dst[1]].done
			var open: bool = d.pos == src and Run.reachable(dst[0], dst[1])
			var preview: bool = hovered == src and src[0] > d.pos[0]
			if active != (open or preview or walked):
				continue
			var color := Color("#2d1522", 0.85)
			if open:
				color = Color(UI.GOLD, 0.76 + 0.24 * pulse)
			elif preview or walked:
				color = UI.CREAM_L if preview else UI.ROSE_L
			for dot in trail.dots:
				var p: Vector2 = dot + shift
				if p.y < -3 or p.y > VIEW.size.y + 3:
					continue
				if active:
					v.draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), UI.INK)
				v.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), color)

	# cenário + construções, ordenados por altura para um ficar "na frente" do outro
	var items: Array = []
	for dc in _decor:
		var p: Vector2 = dc.pos + shift
		if p.y > -24 and p.y < VIEW.size.y + 24:
			items.append([p.y, 0, dc.i, p])
	items.append([MapLayout.CAMP.y + shift.y, 2, 0, _node_center(-1, 0)])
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


func _caption_rect(layer: int, i: int, scr := INF) -> Rect2:
	var c := _node_center(layer, i, scr)
	return Rect2(c + Vector2(-45, 10), Vector2(90, 18))


func _draw_caption(v: Control, layer: int, i: int) -> void:
	var node: Dictionary = Run.data.map[layer][i]
	var r := _caption_rect(layer, i)
	var label := _kind_name(node.kind)
	if node.kind == "dice":
		label = "Apostas"
	var ink := UI.CREAM_L
	if node.kind not in Run.STOPS:
		label = "Elite" if node.kind == "elite" else "Chefe"
		if node.kind == "battle":
			label = Run.troop_name(node)
		if node.kind == "arena":
			label = "Arena"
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
		if kind in Roadside.NAMES:
			v.draw_texture_rect(RoadArt.texture(kind), r, false, shade)
		else:
			v.draw_texture_rect_region(MapArt.TEX, r, MapArt.building(kind), shade)
		if kind == "tavern" and not node.done:
			MapArt.draw_smoke(v, r.position, anim_t + i)
	if can:
		# setinha dourada pulando em cima
		var gap := 7 if kind in ["chapel", "boss"] else 4
		var top := Vector2(r.get_center().x, r.position.y - gap - roundf(absf(sin(anim_t * 4.0)) * 3.0)).round()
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
		draw_texture(MapArt.relic_texture(relics[i]), rr.position + Vector2(1, 0))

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
		UI.draw_piece(self, u.type, RemorseGame.WHITE, p, true, UI.GUILT_TINT if u.guilty else Run.army_tint())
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
		var reachable := Run.reachable(hovered[0], hovered[1])
		var tip := _kind_name(node.kind)
		if node.kind == "battle" and not Run.troop_name(node).is_empty():
			tip = Run.troop_name(node)
		elif node.kind == "elite":
			tip = "Elite"
		if node.done:
			tip += "  -  Visita feita" if node.kind in Run.STOPS else "  -  Vitória"
		elif d.get("blocked", []) == hovered:
			tip += "  -  Caminho bloqueado"
		elif reachable:
			if node.kind in Run.STOPS:
				tip = STOP_ACTION.get(node.kind, Roadside.HINTS.get(node.kind, ""))
			else:
				tip = "Tropa " + Run.strength_word(node)
		elif node.kind in ["battle", "elite"]:
			tip += "  -  Força %d" % Run.material(node.enemy)
		var r := _node_rect(hovered[0], hovered[1])
		r.position += VIEW.position
		var below := r.end.y + (26 if reachable else 6)
		var y := below if below + 26 < VIEW.end.y else r.position.y - 32
		_tip(tip, Vector2(r.get_center().x, y))
	var relics: Array = d.get("relics", [])
	if hovered_relic >= 0 and hovered_relic < relics.size():
		var rel: Array = Run.RELICS[relics[hovered_relic]]
		var rr := _relic_rect(hovered_relic)
		_tip(rel[0], Vector2(rr.get_center().x, rr.end.y + 6))
	if hovered_unit >= 0 and hovered_unit < d.army.size():
		var u: Dictionary = d.army[hovered_unit]
		var label := "%s  -  %s" % [u.name, RemorseGame.NAME_PT[u.type]]
		if u.get("tempered", false):
			label += "  ·  Têmpera"
		var p := _unit_pos(hovered_unit)
		_tip(label, Vector2(p.x + 16, p.y - 30))
	for k in 3:
		var sr := _stat_rect(k)
		if sr.has_point(mouse):
			_tip(["vitórias", "caídos em batalha", "peças culpadas"][k], Vector2(sr.get_center().x, sr.position.y - 32))
	if Rect2(14, 71, 124, 25).has_point(mouse):
		_tip("Força sem o rei", Vector2(76, 96))
	if GOLD_BOX.has_point(mouse):
		_tip("Ouro", Vector2(GOLD_BOX.get_center().x, GOLD_BOX.end.y + 6))


func _tip(text: String, at: Vector2) -> void:
	var w := UI.plaque_width(text, UI.FS_UI, 24)
	var tp := Vector2(clampf(at.x - w / 2, 8, 632 - w), at.y)
	UI.draw_plaque(_tips, Rect2(tp.round(), Vector2(w, 26)), text)


## Ilustração da recompensa: a construção em 2x num cantinho com árvores e chão.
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
			UI.draw_piece(self, u.type, RemorseGame.WHITE, Vector2(-16, -32), false, UI.GUILT_TINT if u.guilty else Run.army_tint())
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
					UI.GUILT_TINT if u.guilty else Run.army_tint())
