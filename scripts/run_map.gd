extends Control
## Mapa da campanha: escolha o caminho, veja seu exército e receba recompensas.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TEX_PIECES := preload("res://assets/sprites/pieces.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const ARMY_BOX := Rect2(16, 272, 608, 80)
const NODE := 38

var anim_t := 0.0
var hovered := []          ## [camada, i] sob o mouse
var hovered_unit := -1
var layer_overlay: Control
var _node_box: PixelBox
var _node_hot: PixelBox
var _node_done: PixelBox
var _boss_box: PixelBox
var _panel: PixelBox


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

	var menu_btn := UI.button("Menu", func(): Run.save(); Fx.change_scene(MENU_SCENE))
	menu_btn.position = Vector2(14, 6)
	add_child(menu_btn)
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


func _story(title: String, text: String, button: String, on_close: Callable) -> void:
	var vb := UI.overlay(self, title, 420)
	layer_overlay = vb.get_meta("overlay")
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.custom_minimum_size = Vector2(400, 0)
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
	var vb := UI.overlay(self, "Vitória!", 400)
	layer_overlay = vb.get_meta("overlay")
	var l := UI.label(_fallen_text(), UI.FS_TEXT, UI.C_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 380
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

func _node_rect(layer: int, i: int) -> Rect2:
	var n: int = Run.data.map[layer].size()
	var x := 46.0 + layer * 76.0
	var y := 158.0 + (i - (n - 1) / 2.0) * 72.0
	var s := NODE + (18 if Run.data.map[layer][i].kind == "boss" else 0)
	return Rect2((Vector2(x, y) - Vector2(s, s) / 2.0).round(), Vector2(s, s))


func _unit_pos(i: int) -> Vector2:
	var n: int = Run.data.army.size()
	var step := minf(36.0, (ARMY_BOX.size.x - 40) / maxf(1, n))
	var x0 := ARMY_BOX.get_center().x - step * n / 2.0
	return Vector2(x0 + i * step + (step - 32) / 2.0, ARMY_BOX.position.y + 34).round()


func _process(delta: float) -> void:
	anim_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not Run.active() or layer_overlay != null:
		return
	if event is InputEventMouseMotion:
		var h := []
		for layer in Run.data.map.size():
			for i in Run.data.map[layer].size():
				if _node_rect(layer, i).grow(3).has_point(event.position):
					h = [layer, i]
		if h != hovered and not h.is_empty() and Run.reachable(h[0], h[1]):
			Sfx.play("hover")
		hovered = h
		hovered_unit = -1
		for i in Run.data.army.size():
			if Rect2(_unit_pos(i), Vector2(32, 32)).has_point(event.position):
				hovered_unit = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not hovered.is_empty() and Run.reachable(hovered[0], hovered[1]):
			Run.start_battle(hovered[0], hovered[1])
			Fx.change_scene(GAME_SCENE)
		elif not hovered.is_empty():
			Sfx.play("blocked")


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if not Run.active():
		return
	var ci := get_canvas_item()
	var f := UI.font()
	var d: Dictionary = Run.data
	var map: Array = d.map
	var pulse := 0.5 + 0.5 * sin(anim_t * 5.0)

	# título e contadores
	var plate := Rect2(220, 8, 200, 30)
	UI.plaque_box().draw(ci, plate)
	draw_string(f, plate.position + Vector2(0, 20), Run.ACT_TITLE, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x,
		UI.FS_TEXT, UI.INK)
	UI.outlined(self, Vector2(440, 28), "vitórias %d   caídos %d" % [d.wins, d.fallen.size()], UI.FS_TEXT,
		UI.CREAM, 186, HORIZONTAL_ALIGNMENT_RIGHT, 4)

	# trilhas (pontilhadas; a percorrida fica creme)
	for layer in map.size() - 1:
		for i in map[layer].size():
			for j in map[layer][i].links:
				var a := _node_rect(layer, i).get_center()
				var b := _node_rect(layer + 1, j).get_center()
				var walked: bool = map[layer][i].done and map[layer + 1][j].done
				var open: bool = d.pos[0] == layer and d.pos[1] == i
				var c := UI.CREAM if walked else (UI.ROSE_L if open else UI.WINE)
				var steps := int(a.distance_to(b) / 6.0)
				for k in steps:
					if k % 2 == 0:
						var p := a.lerp(b, float(k) / steps).round()
						draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), c)

	# nós
	for layer in map.size():
		for i in map[layer].size():
			var node: Dictionary = map[layer][i]
			var r := _node_rect(layer, i)
			var can := Run.reachable(layer, i)
			var here: bool = d.pos[0] == layer and d.pos[1] == i
			var hot := can and hovered == [layer, i]
			if can:
				r.position.y -= roundf(2.0 * absf(sin(anim_t * 3.0 + i)))
			if hot:
				r = r.grow(2)
			var box: PixelBox = _node_done if node.done else (_boss_box if node.kind == "boss" else (_node_hot if hot else _node_box))
			box.draw(ci, r)
			var icon: int = {"battle": RemorseGame.PAWN, "elite": RemorseGame.KNIGHT, "boss": RemorseGame.KING}[node.kind]
			var sc := 2.0 if node.kind == "boss" else 1.0
			var shade := Color(0.6, 0.5, 0.55) if node.done else Color.WHITE
			draw_set_transform(r.get_center() - Vector2(16, 18) * sc, 0.0, Vector2(sc, sc))
			draw_texture_rect_region(TEX_PIECES, Rect2(0, 0, 32, 32), Rect2((icon - 1) * 32, 32, 32, 32), shade)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			if can:
				UI.pixel_frame(self, r.grow(3), Color(UI.GOLD, 0.4 + 0.6 * pulse), 2)
			if here:
				UI.pixel_frame(self, r.grow(3), UI.CREAM, 2)

	# exército
	_panel.draw(ci, ARMY_BOX)
	var army_plate := Rect2(ARMY_BOX.position.x + 12, ARMY_BOX.position.y - 10, 150, 24)
	UI.plaque_box().draw(ci, army_plate)
	draw_string(f, army_plate.position + Vector2(0, 17), "Seu exército (%d)" % d.army.size(),
		HORIZONTAL_ALIGNMENT_CENTER, army_plate.size.x, UI.FS_TEXT, UI.INK)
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
	if hovered_unit >= 0 and hovered_unit < d.army.size():
		var u: Dictionary = d.army[hovered_unit]
		var label := "%s, %s%s" % [u.name, RemorseGame.NAME_PT[u.type], " (culpado)" if u.guilty else ""]
		if u.type == RemorseGame.KING:
			label = "O Rei. Nunca sente culpa."
		var p := _unit_pos(hovered_unit)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TEXT).x + 20
		var tp := Vector2(clampf(p.x + 16 - w / 2, 8, 632 - w), p.y - 34)
		UI.plaque_box().draw(ci, Rect2(tp, Vector2(w, 26)))
		draw_string(f, tp + Vector2(0, 18), label, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_TEXT, UI.INK)

	# dica do nó sob o mouse
	if not hovered.is_empty():
		var node: Dictionary = map[hovered[0]][hovered[1]]
		var title: String = {"battle": "Escaramuça", "elite": "Tropa de elite", "boss": Run.BOSS_NAME}[node.kind]
		var tip := "%s  -  %d peças inimigas" % [title, node.enemy.size()]
		if node.kind == "boss":
			tip = "%s  -  poder: %s" % [title, Run.boss_power()[0]]
		if node.done:
			tip = title + "  (vencida)"
		var r := _node_rect(hovered[0], hovered[1])
		var w := f.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TEXT).x + 24
		var tp := Vector2(clampf(r.get_center().x - w / 2, 8, 632 - w), r.end.y + 8)
		UI.plaque_box().draw(ci, Rect2(tp, Vector2(w, 26)))
		draw_string(f, tp + Vector2(0, 18), tip, HORIZONTAL_ALIGNMENT_CENTER, w, UI.FS_TEXT, UI.INK)
