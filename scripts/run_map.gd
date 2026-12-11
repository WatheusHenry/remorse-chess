extends Control
## Mapa da campanha (vertical): começa embaixo e sobe até o chefe. Role com a roda do
## mouse ou arrastando. À esquerda o exército; à direita o resumo da campanha.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TEX_PIECES := preload("res://assets/sprites/pieces.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const ARMY_BOX := Rect2(10, 46, 132, 304)
const INFO_BOX := Rect2(498, 46, 132, 304)
const VIEW := Rect2(150, 44, 340, 312)    ## janela do mapa (o resto fica cortado)
const ROW_H := 84.0                       ## distância vertical entre camadas
const NODE := 36

## Ícones das paradas, em pixel art (2x). # contorno, y ouro, c creme, d creme escuro,
## g pedra, k vinho, r rosa.
const STOP_ICON := {
	"chapel": ["....####....", "....#yy#....", "..###yy###..", "..#yyyyyy#..", "..###yy###..",
		"....#yy#....", "...##yy##...", "..#cccccc#..", ".#cccccccc#.", "#cccccccccc#",
		"#ccc####ccc#", "#ccc#kk#ccc#", "#ccc#kk#ccc#", "############"],
	"shop": ["..##....##..", "..#c#..#c#..", "...#c##c#...", "....#cc#....", "...######...",
		"..#cccccc#..", ".#cccyyccc#.", "#cccyyyyccc#", "#cccyyyyccc#", ".#cccyyccc#.",
		".#cccccccc#.", "..########.."],
	"grave": ["...######...", "..#gggggg#..", ".#gggkkggg#.", ".#ggkkkkgg#.", ".#gggkkggg#.",
		".#gggkkggg#.", ".#gggggggg#.", ".#gggggggg#.", ".#gggggggg#.", "############",
		"#rrrrrrrrrr#", "############"],
	"tavern": ["..######....", ".#cccccc#...", ".#cccccc###.", ".#yyyyyy#.#.", ".#yyyyyy#.#.",
		".#yykyyy#.#.", ".#yyyyyy#.#.", ".#yyykyy###.", ".#yyyyyy#...", ".#yyyyyy#...",
		"..######...."],
}
const ICON_COLORS := {"#": UI.INK, "y": UI.GOLD, "c": UI.CREAM, "d": UI.CREAM_D,
	"g": Color("#b9a6ae"), "k": UI.WINE, "r": UI.ROSE_D, "b": Color("#7fb6e0")}
const RELIC_BAR := Vector2(440, 12)   ## onde ficam os ícones das relíquias (topo à direita)
const STOP_TEXT := {
	"chapel": "Uma capela de pedra à beira da estrada. O padre não pergunta o que vocês fizeram.",
	"shop": "Um mascate montou banca no meio da trilha. Aceita ouro e não faz perguntas.",
	"grave": "Um cemitério de campanha. A terra ainda está fofa. O Abade conhece as palavras certas...",
	"tavern": "Uma taverna cheia de fumaça. Tem gente querendo lutar... e gente que bebeu demais.",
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
var _node_box: PixelBox
var _node_hot: PixelBox
var _node_done: PixelBox
var _boss_box: PixelBox
var _panel: PixelBox
var _view: Control
var _tips: Control


func _ready() -> void:
	theme = UI.theme()
	var bg := HalftoneBg.new()
	add_child(bg)
	Music.play("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not Run.active() and not Run.load_save():
		Run.new_run()
	_node_box = UI.key_box("normal")
	_node_hot = UI.key_box("hover")
	_node_done = PixelBox.make(UI.WINE, {"depth": 2, "depth_color": UI.INK})
	_boss_box = PixelBox.make(UI.RED, {"depth": 4, "depth_color": UI.WINE, "highlight": Color(1, 1, 1, 0.35), "shadow": 2})
	_panel = PixelBox.make(UI.PLUM, {"rim": UI.WINE, "rim_width": 2, "shadow": 4, "corner": 4,
		"depth": 5, "depth_color": UI.INK})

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
	menu_btn.position = Vector2(12, 6)
	add_child(menu_btn)
	# começa mostrando a próxima camada a escolher
	scroll_target = _focus_scroll()
	scroll = scroll_target
	_check_overlays()


## Mostra o que estiver pendente: introdução, fim da campanha ou recompensa.
func _check_overlays() -> void:
	if layer_overlay != null:
		return
	var d: Dictionary = Run.data
	if d.intro:
		_story(Run.ACT_TITLE, Run.INTRO, "Marchar", func(): d.intro = false; Run.save())
	elif d.outcome == "loss":
		_game_over()
	elif d.outcome == "act_won":
		_act_won()
	elif not d.reward.is_empty():
		_reward()
	elif not d.get("relic_offer", []).is_empty():
		_relic_offer()
	elif not Run.visit_node().is_empty():
		_visit()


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
		layer_overlay.queue_free()
		layer_overlay = null
		on_close.call()
		_check_overlays()))


func _fallen_text() -> String:
	var fallen: Array = Run.data.last_report.get("fallen", [])
	if fallen.is_empty():
		return "Ninguém caiu nesta batalha."
	return "Caíram em batalha: " + ", ".join(fallen) + "."


func _reward() -> void:
	var vb := UI.overlay(self, "Vitória!", 330)
	layer_overlay = vb.get_meta("overlay")
	var gold: int = Run.data.last_report.get("gold", 0)
	var gl := UI.label("+%d de ouro (total %d)" % [gold, Run.data.gold], UI.FS_UI, UI.GOLD)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(gl)
	var l := UI.label(_fallen_text(), UI.FS_UI, UI.C_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 310
	vb.add_child(l)
	var full: bool = Run.data.army.size() - 1 >= Run.MAX_ARMY
	vb.add_child(UI.label("Exército cheio." if full else "Um voluntário quer se juntar a vocês:"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var close := func(t: int):
		Run.take_reward(t)
		layer_overlay.queue_free()
		layer_overlay = null
		Sfx.play("promote")
	for t in Run.data.reward:
		var b := UI.button(RemorseGame.NAME_PT[t], close.bind(t))
		var icon := AtlasTexture.new()
		icon.atlas = TEX_PIECES
		icon.region = Rect2((t - 1) * 32, 0, 32, 32)
		b.icon = icon
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = full
		row.add_child(b)
	vb.add_child(UI.button("Seguir sem recrutar", close.bind(0)))


func _relic_offer() -> void:
	var vb := UI.overlay(self, "Relíquia", 330)
	layer_overlay = vb.get_meta("overlay")
	vb.add_child(_wrap_label("A tropa de elite deixou algo para trás. Escolha uma relíquia:", UI.C_DIM, 310))
	for key in Run.data.relic_offer:
		var r: Array = Run.RELICS[key]
		var b := UI.button("%s: %s" % [r[0], r[1]], func():
			Run.take_relic(key)
			Sfx.play("absolved")
			_close_overlay()
			_check_overlays())
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.custom_minimum_size.x = 310
		vb.add_child(b)
	vb.add_child(UI.button("Deixar para trás", func(): Run.take_relic(""); _close_overlay(); _check_overlays()))


func _close_overlay() -> void:
	if layer_overlay != null:
		layer_overlay.queue_free()
		layer_overlay = null


func _icon_for(t: int) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = TEX_PIECES
	icon.region = Rect2((t - 1) * 32, 0, 32, 32)
	return icon


func _wrap_label(text: String, color := UI.CREAM, width := 300) -> Label:
	var l := UI.label(text, UI.FS_UI, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = width
	return l


## Parada no caminho. Reabre a si mesma depois de cada ação, com msg de resultado.
func _visit(msg := "") -> void:
	_close_overlay()
	var node := Run.visit_node()
	var kind: String = node.kind
	var vb := UI.overlay(self, _kind_info(kind)[1], 330)
	layer_overlay = vb.get_meta("overlay")
	vb.add_child(_wrap_label(STOP_TEXT[kind], UI.C_DIM, 310))
	var again := func(m: String): _visit(m)
	match kind:
		"chapel":
			var g := Run.guilty_units().size()
			if not node.get("used", false):
				vb.add_child(_wrap_label("%d peças carregam culpa." % g if g > 0 else "Ninguém está culpado agora."))
				var b := UI.button("Rezar (absolver todos)", func():
					var n := Run.pray()
					node.used = true
					Run.save()
					Sfx.play("absolved")
					again.call("Vocês rezaram juntos. %d peças foram absolvidas." % n if n > 0 else "Vocês acendem uma vela e seguem em paz."))
				vb.add_child(b)
		"shop":
			var gl := UI.label("Seu ouro: %d" % Run.data.gold, UI.FS_UI, UI.GOLD)
			vb.add_child(gl)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			vb.add_child(row)
			for k in node.stock.size():
				var t: int = node.stock[k]
				var b := UI.button("%s\n%d ouro" % [RemorseGame.NAME_PT[t], Run.PRICE[t]], func():
					if Run.buy(k):
						Sfx.play("promote")
						again.call("Um novo %s se juntou ao exército." % RemorseGame.NAME_PT[t].to_lower()))
				b.icon = _icon_for(t)
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.disabled = Run.data.gold < Run.PRICE[t] or Run.army_full()
				row.add_child(b)
			if node.stock.is_empty():
				vb.add_child(UI.label("Banca vazia.", UI.FS_UI, UI.C_DIM))
			var rk: String = node.get("relic", "")
			if rk != "" and not Run.has_relic(rk):
				var rel: Array = Run.RELICS[rk]
				var rb := UI.button("Relíquia %s (%d ouro): %s" % [rel[0], Run.RELIC_PRICE, rel[1]], func():
					if Run.buy_relic():
						Sfx.play("absolved")
						again.call("Você guardou a relíquia %s." % rel[0]))
				rb.autowrap_mode = TextServer.AUTOWRAP_WORD
				rb.custom_minimum_size.x = 310
				rb.disabled = Run.data.gold < Run.RELIC_PRICE
				vb.add_child(rb)
			var ind := UI.button("Indulgência: absolve 1 peça (%d ouro)" % Run.INDULGENCE, func():
				var nm := Run.buy_indulgence()
				if nm != "":
					Sfx.play("absolved")
					again.call("%s comprou o perdão e está leve de novo." % nm))
			ind.disabled = Run.data.gold < Run.INDULGENCE or Run.guilty_units().is_empty()
			vb.add_child(ind)
		"tavern":
			if not node.get("used", false):
				vb.add_child(UI.label("Seu ouro: %d" % Run.data.gold, UI.FS_UI, UI.GOLD))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 8)
				vb.add_child(row)
				for k in node.recruits.size():
					var t: int = node.recruits[k]
					var col := VBoxContainer.new()
					col.add_theme_constant_override("separation", 4)
					col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					row.add_child(col)
					var b := UI.button("%s\nde graça (bêbado)" % RemorseGame.NAME_PT[t], func():
						var nm := Run.hire(k, false)
						if nm != "":
							Sfx.play("guilt")
							again.call("%s entrou no exército cambaleando. Chega culpado." % nm))
					b.icon = _icon_for(t)
					b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
					b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
					b.disabled = Run.army_full()
					col.add_child(b)
					var sb := UI.button("Pagar café: %d ouro" % Run.SOBER_PRICE, func():
						var nm := Run.hire(k, true)
						if nm != "":
							Sfx.play("promote")
							again.call("%s tomou um café forte e entrou no exército sóbrio." % nm))
					sb.disabled = Run.army_full() or Run.data.gold < Run.SOBER_PRICE
					col.add_child(sb)
				vb.add_child(UI.label("Só dá para levar um.", UI.FS_UI, UI.C_DIM))
		"grave":
			var fallen: Array = Run.data.fallen
			if node.get("used", false):
				pass
			elif fallen.is_empty():
				vb.add_child(_wrap_label("Nenhum dos seus está enterrado aqui. Ainda."))
			else:
				vb.add_child(_wrap_label("Escolha um caído para trazer de volta. Ele volta culpado: viu demais do outro lado."))
				var grid := GridContainer.new()
				grid.columns = 4
				grid.add_theme_constant_override("h_separation", 6)
				grid.add_theme_constant_override("v_separation", 6)
				vb.add_child(grid)
				var start := maxi(0, fallen.size() - 8)   # os 8 mais recentes
				for k in range(fallen.size() - 1, start - 1, -1):
					var u: Dictionary = fallen[k]
					var b := UI.button(u.name, func():
						var nm := Run.resurrect(k)
						if nm != "":
							node.used = true
							Run.save()
							Sfx.play("guilt")
							again.call("%s se levanta da terra. Está culpado, mas está aqui." % nm))
					b.icon = _icon_for(u.type)
					b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
					b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
					b.custom_minimum_size.x = 70
					b.disabled = Run.army_full()
					grid.add_child(b)
				if Run.army_full():
					vb.add_child(UI.label("Exército cheio.", UI.FS_UI, UI.C_DIM))
	if msg != "":
		vb.add_child(_wrap_label(msg, UI.GOLD))
	vb.add_child(UI.button("Seguir viagem", func():
		Run.leave_visit()
		_close_overlay()
		scroll_target = _focus_scroll()
		_check_overlays()))


func _game_over() -> void:
	var d: Dictionary = Run.data
	var text := "O Rei caiu. A fronteira fica para outra geração.\n\n%d vitórias. %d soldados não voltaram para casa." \
		% [d.wins, d.fallen.size()]
	_story("Fim da campanha", text, "Voltar ao menu", func(): Run.clear(); Fx.change_scene(MENU_SCENE))


func _act_won() -> void:
	var d: Dictionary = Run.data
	var names: Array = []
	for u in d.army:
		if u.type != RemorseGame.KING:
			names.append(u.name)
	var text := "O %s se rendeu. A fronteira é de vocês.\n\n" % Run.BOSS_NAME \
		+ "Voltaram: %s.\n" % (", ".join(names) if not names.is_empty() else "só o Rei") \
		+ "Ficaram pelo caminho: %d.\n\n[color=#f0c9cf]O Rei sorri. Ele nunca sente culpa.\n(continua no Ato II...)[/color]" % d.fallen.size()
	_story("Ato I concluído!", text, "Voltar ao menu", func(): Run.clear(); Fx.change_scene(MENU_SCENE))


# ---------------------------------------------------------------- layout

func _rows() -> int:
	return Run.data.map.size()


func _max_scroll() -> float:
	return maxf(0.0, (_rows() - 1) * ROW_H + 70.0 - VIEW.size.y)


## Rolagem que deixa a camada da próxima escolha perto da parte de baixo da janela.
func _focus_scroll() -> float:
	var layer: int = Run.data.pos[0] + 1
	return clampf((layer - 1) * ROW_H, 0.0, _max_scroll())


## Centro do nó em coordenadas da janela do mapa (camada 0 embaixo).
func _node_center(layer: int, i: int) -> Vector2:
	var node: Dictionary = Run.data.map[layer][i]
	var x: float = 24.0 + node.x * (VIEW.size.x - 48.0)
	var y: float = VIEW.size.y - 34.0 - layer * ROW_H + scroll + node.get("dy", 0.0)
	return Vector2(x, y).round()


func _node_rect(layer: int, i: int) -> Rect2:
	var s := NODE + (20 if Run.data.map[layer][i].kind == "boss" else 0)
	return Rect2(_node_center(layer, i) - Vector2(s, s) / 2.0, Vector2(s, s))


func _unit_pos(i: int) -> Vector2:
	var col := i % 3
	var row := i / 3
	return ARMY_BOX.position + Vector2(10 + col * 40, 30 + row * 44)


func _process(delta: float) -> void:
	anim_t += delta
	scroll = lerpf(scroll, scroll_target, minf(1.0, delta * 12.0))
	queue_redraw()
	_view.queue_redraw()
	_tips.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not Run.active() or layer_overlay != null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var dir := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		scroll_target = clampf(scroll_target + dir * ROW_H * 0.75, 0.0, _max_scroll())
		return
	if event is InputEventMouseMotion:
		if dragging:
			drag_moved += absf(event.relative.y)
			scroll_target = clampf(scroll_target + event.relative.y, 0.0, _max_scroll())
			scroll = scroll_target
		var local: Vector2 = event.position - VIEW.position
		var h := []
		if VIEW.has_point(event.position):
			for layer in _rows():
				for i in Run.data.map[layer].size():
					if _node_rect(layer, i).grow(3).has_point(local):
						h = [layer, i]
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
		dragging = false
		if drag_moved > 6.0:
			return   # foi arrasto, não clique
		if not hovered.is_empty() and Run.reachable(hovered[0], hovered[1]):
			if Run.is_stop(hovered[0], hovered[1]):
				Run.visit(hovered[0], hovered[1])
				hovered = []
				_visit()
			else:
				Run.start_battle(hovered[0], hovered[1])
				Fx.change_scene(GAME_SCENE)
		elif not hovered.is_empty():
			Sfx.play("blocked")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and layer_overlay == null:
		if event.keycode in [KEY_UP, KEY_W]:
			scroll_target = clampf(scroll_target + ROW_H, 0.0, _max_scroll())
		elif event.keycode in [KEY_DOWN, KEY_S]:
			scroll_target = clampf(scroll_target - ROW_H, 0.0, _max_scroll())


# ---------------------------------------------------------------- desenho

func _kind_info(kind: String) -> Array:
	return {"battle": [RemorseGame.PAWN, "Escaramuça"], "elite": [RemorseGame.KNIGHT, "Tropa de elite"],
		"boss": [RemorseGame.KING, Run.BOSS_NAME], "chapel": [0, "Capela"], "shop": [0, "Mercado"],
		"grave": [0, "Cemitério"], "tavern": [0, "Taverna"]}[kind]


## Desenha o ícone de uma parada centrado em c, com pixels de tamanho px.
func _draw_stop_icon(ci: CanvasItem, kind: String, c: Vector2, px: float, shade := Color.WHITE) -> void:
	var rows: Array = STOP_ICON[kind]
	var w: float = rows[0].length() * px
	var h: float = rows.size() * px
	var o := (c - Vector2(w, h) / 2.0).round()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), ICON_COLORS[ch] * shade)


## Desenho da trilha, dentro da janela recortada (_view).
func _draw_map() -> void:
	if not Run.active():
		return
	var v := _view
	var ci := v.get_canvas_item()
	var d: Dictionary = Run.data
	var map: Array = d.map
	var pulse := 0.5 + 0.5 * sin(anim_t * 5.0)

	# chão: faixas sutis por camada e pedrinhas fixas (semente da campanha)
	var rng := RandomNumberGenerator.new()
	rng.seed = d.seed
	for layer in _rows():
		var y := VIEW.size.y - 34.0 - layer * ROW_H + scroll
		if layer % 2 == 0:
			v.draw_rect(Rect2(0, y - ROW_H / 2, VIEW.size.x, ROW_H), Color(UI.PLUM, 0.35))
		for k in 5:
			var px := Vector2(rng.randf_range(6, VIEW.size.x - 6), y + rng.randf_range(-ROW_H / 2, ROW_H / 2)).round()
			v.draw_rect(Rect2(px, Vector2(2, 1) if k % 2 else Vector2(1, 1)), Color(UI.ROSE_D, 0.6))

	# trilhas pontilhadas (percorrida = creme; abertas = rosa)
	for layer in map.size() - 1:
		for i in map[layer].size():
			for j in map[layer][i].links:
				var a := _node_center(layer, i)
				var b := _node_center(layer + 1, j)
				var walked: bool = map[layer][i].done and map[layer + 1][j].done
				var open: bool = d.pos[0] == layer and d.pos[1] == i or (d.pos[0] < 0 and layer == -1)
				var c := UI.CREAM if walked else (UI.ROSE_L if open else UI.ROSE_D)
				# curva suave: ponto de controle desviado para o lado
				var mid := (a + b) / 2.0 + Vector2((b.x - a.x) * 0.15, 0)
				var steps := int(a.distance_to(b) / 5.0)
				for k in steps:
					if k % 2 == 0:
						var t := float(k) / steps
						var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t).round()
						v.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), c)

	# nós
	for layer in map.size():
		for i in map[layer].size():
			var node: Dictionary = map[layer][i]
			var r := _node_rect(layer, i)
			if r.end.y < -10 or r.position.y > VIEW.size.y + 10:
				continue
			var can := Run.reachable(layer, i)
			var here: bool = d.pos[0] == layer and d.pos[1] == i
			var hot := can and hovered == [layer, i]
			if can:
				r.position.y -= roundf(2.0 * absf(sin(anim_t * 3.0 + i)))
			if hot:
				r = r.grow(2)
			var box: PixelBox = _node_done if node.done else (_boss_box if node.kind == "boss" else (_node_hot if hot else _node_box))
			box.draw(ci, r)
			var info := _kind_info(node.kind)
			var sc := 2.0 if node.kind == "boss" else 1.0
			var shade := Color(0.6, 0.5, 0.55) if node.done else Color.WHITE
			if node.kind in Run.STOPS:
				_draw_stop_icon(v, node.kind, r.get_center() - Vector2(0, 2), 2.0, shade)
			else:
				v.draw_set_transform(r.get_center() - Vector2(16, 18) * sc, 0.0, Vector2(sc, sc))
				v.draw_texture_rect_region(TEX_PIECES, Rect2(0, 0, 32, 32), Rect2((info[0] - 1) * 32, 32, 32, 32), shade)
				v.draw_set_transform_matrix(Transform2D.IDENTITY)
			if can:
				UI.pixel_frame(v, r.grow(3), Color(UI.GOLD, 0.4 + 0.6 * pulse), 2)
			if here:
				UI.pixel_frame(v, r.grow(3), UI.CREAM, 2)

	# setas quando há mais mapa para cima ou para baixo
	if scroll < _max_scroll() - 2:
		_arrow(v, Vector2(VIEW.size.x / 2, 6), -1)
	if scroll > 2:
		_arrow(v, Vector2(VIEW.size.x / 2, VIEW.size.y - 6), 1)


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

	# título
	var plate := Rect2(220, 8, 200, 30)
	UI.plaque_box().draw(ci, plate)
	draw_string(f, plate.position + Vector2(0, 20), Run.ACT_TITLE, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x,
		UI.FS_TEXT, UI.INK)

	_draw_relics()

	# exército (coluna da esquerda)
	_panel.draw(ci, ARMY_BOX)
	var ap := Rect2(ARMY_BOX.position.x + 8, ARMY_BOX.position.y - 8, ARMY_BOX.size.x - 16, 22)
	UI.plaque_box().draw(ci, ap)
	draw_string(f, ap.position + Vector2(0, 16), "Exército (%d)" % d.army.size(), HORIZONTAL_ALIGNMENT_CENTER,
		ap.size.x, UI.FS_UI, UI.INK)
	for i in d.army.size():
		var u: Dictionary = d.army[i]
		var p := _unit_pos(i)
		if i == hovered_unit:
			p.y -= 3
		if u.guilty:
			draw_texture_rect_region(TEX_ICONS, Rect2(p + Vector2(2, 25), Vector2(28, 9)), Rect2(0, 0, 28, 9))
		UI.draw_piece(self, u.type, RemorseGame.WHITE, p)
		if u.guilty:
			draw_texture_rect_region(TEX_ICONS, Rect2(p + Vector2(23, 1), Vector2(7, 10)), Rect2(30, 0, 7, 10))

	# resumo (coluna da direita)
	_panel.draw(ci, INFO_BOX)
	var ip := Rect2(INFO_BOX.position.x + 8, INFO_BOX.position.y - 8, INFO_BOX.size.x - 16, 22)
	UI.plaque_box().draw(ci, ip)
	draw_string(f, ip.position + Vector2(0, 16), "Campanha", HORIZONTAL_ALIGNMENT_CENTER, ip.size.x, UI.FS_UI, UI.INK)
	var x0 := INFO_BOX.position.x + 10
	var y := INFO_BOX.position.y + 34
	var guilty := 0
	for u in d.army:
		if u.guilty:
			guilty += 1
	for line in [["ouro", str(d.gold)], ["vitórias", str(d.wins)], ["caídos", str(d.fallen.size())], ["culpados", str(guilty)]]:
		draw_string(f, Vector2(x0, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI, UI.ROSE_L)
		UI.outlined(self, Vector2(x0, y), line[1], UI.FS_UI, UI.CREAM, INFO_BOX.size.x - 20, HORIZONTAL_ALIGNMENT_RIGHT, 4)
		y += 18
	# chefe e poder
	y += 8
	draw_rect(Rect2(x0, y - 12, INFO_BOX.size.x - 20, 1), UI.WINE)
	y += 6
	draw_string(f, Vector2(x0, y), "chefe", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI, UI.ROSE_L)
	y += 18
	UI.outlined(self, Vector2(x0, y), Run.BOSS_NAME, UI.FS_UI, UI.CREAM, -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
	y += 20
	var pw: Array = Run.boss_power()
	var gp := Rect2(x0 - 2, y - 14, INFO_BOX.size.x - 16, 22)
	UI.plaque_box(UI.GOLD).draw(ci, gp)
	draw_string(f, gp.position + Vector2(0, 15), pw[0], HORIZONTAL_ALIGNMENT_CENTER, gp.size.x, UI.FS_UI, UI.INK)
	y += 24
	draw_multiline_string(f, Vector2(x0, y), pw[1], HORIZONTAL_ALIGNMENT_LEFT, INFO_BOX.size.x - 20, UI.FS_SMALL,
		-1, UI.CREAM)
	# legenda em duas colunas
	var ly0 := INFO_BOX.end.y - 86
	draw_rect(Rect2(x0, ly0 - 6, INFO_BOX.size.x - 20, 1), UI.WINE)
	var names := {"battle": "Luta", "elite": "Elite", "boss": "Chefe"}
	var keys := ["battle", "elite", "boss", "tavern", "chapel", "shop", "grave"]
	for n in keys.size():
		var k: String = keys[n]
		var lp := Vector2(x0 + (n / 4) * 58, ly0 + (n % 4) * 17)
		if k in Run.STOPS:
			_draw_stop_icon(self, k, lp + Vector2(8, 8), 1.0)
		else:
			draw_set_transform(lp - Vector2(0, 2), 0.0, Vector2(0.5, 0.5))
			draw_texture_rect_region(TEX_PIECES, Rect2(0, 0, 32, 32), Rect2((_kind_info(k)[0] - 1) * 32, 32, 32, 32))
			draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_string(f, lp + Vector2(18, 13), names.get(k, _kind_info(k)[1]), HORIZONTAL_ALIGNMENT_LEFT,
			-1, UI.FS_UI, UI.CREAM)



func _relic_rect(i: int) -> Rect2:
	return Rect2(RELIC_BAR + Vector2(i * 28, 0), Vector2(24, 24))


func _draw_relics() -> void:
	var relics: Array = Run.data.get("relics", [])
	var ci := get_canvas_item()
	if relics.is_empty():
		draw_string(UI.font(), RELIC_BAR + Vector2(0, 17), "sem relíquias", HORIZONTAL_ALIGNMENT_LEFT, -1,
			UI.FS_UI, Color(UI.ROSE_L, 0.6))
		return
	for i in relics.size():
		var r := _relic_rect(i)
		if i == hovered_relic:
			r.position.y -= 2
		PixelBox.make(UI.PLUM, {"rim": UI.WINE, "rim_width": 1, "depth": 2, "depth_color": UI.INK}).draw(ci, r)
		var rows: Array = Run.RELICS[relics[i]][2]
		var o := (r.get_center() - Vector2(rows[0].length(), rows.size())).round()
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] != ".":
					draw_rect(Rect2(o + Vector2(x, y) * 2, Vector2(2, 2)), ICON_COLORS[row[x]])


## Dicas (nó e soldado sob o mouse), num filho desenhado por cima do mapa.
func _draw_tips() -> void:
	if not Run.active() or layer_overlay != null:
		return
	var c := _tips
	var ci := c.get_canvas_item()
	var f := UI.font()
	var d: Dictionary = Run.data
	if not hovered.is_empty():
		var node: Dictionary = d.map[hovered[0]][hovered[1]]
		var title: String = _kind_info(node.kind)[1]
		var tip := "%s  -  %d peças inimigas" % [title, node.enemy.size()]
		if node.kind == "boss":
			tip = "%s  -  poder: %s" % [title, Run.boss_power()[0]]
		elif node.kind in Run.STOPS:
			tip = {"chapel": "Capela  -  absolve todo o exército", "shop": "Mercado  -  gaste seu ouro",
				"grave": "Cemitério  -  traga um caído de volta",
				"tavern": "Taverna  -  recrute alguém (de graça, chega bêbado)"}[node.kind]
		if node.done:
			tip = title + "  (vencida)"
		var r := _node_rect(hovered[0], hovered[1])
		r.position += VIEW.position
		var w := f.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI).x + 20
		var tp := Vector2(clampf(r.get_center().x - w / 2, 8, 632 - w), r.position.y - 32)
		if tp.y < 40:
			tp.y = r.end.y + 6
		UI.plaque_box().draw(ci, Rect2(tp, Vector2(w, 26)))
		c.draw_string(f, tp + Vector2(0, 17), tip, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_UI, UI.INK)
	var relics: Array = d.get("relics", [])
	if hovered_relic >= 0 and hovered_relic < relics.size():
		var rel: Array = Run.RELICS[relics[hovered_relic]]
		var label := "%s: %s" % [rel[0], rel[1]]
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI).x + 18
		var rr := _relic_rect(hovered_relic)
		var tp := Vector2(clampf(rr.get_center().x - w / 2, 8, 632 - w), rr.end.y + 6)
		UI.plaque_box().draw(ci, Rect2(tp, Vector2(w, 26)))
		c.draw_string(f, tp + Vector2(0, 17), label, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_UI, UI.INK)
	if hovered_unit >= 0 and hovered_unit < d.army.size():
		var u: Dictionary = d.army[hovered_unit]
		var label := "%s, %s%s" % [u.name, RemorseGame.NAME_PT[u.type], " (culpado)" if u.guilty else ""]
		if u.type == RemorseGame.KING:
			label = "O Rei. Nunca sente culpa."
		var p := _unit_pos(hovered_unit)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI).x + 18
		var tp := Vector2(clampf(p.x + 16 - w / 2, 8, 632 - w), p.y - 30)
		UI.plaque_box().draw(ci, Rect2(tp, Vector2(w, 26)))
		c.draw_string(f, tp + Vector2(0, 17), label, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_UI, UI.INK)
