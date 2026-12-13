class_name MemoryPanel
extends RefCounted
## Componentes compartilhados pelo menu e pela estreia no tabuleiro.

static func _text(col: VBoxContainer, text: String, color := UI.CREAM) -> Label:
	var l := UI.label(text, UI.FS_UI, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	return l


static func _grid(col: VBoxContainer) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 5)
	col.add_child(grid)
	return grid


static func open(parent: Control, source: Button, selected := "sacrifice") -> void:
	var col := UI.overlay(parent, "Memórias de Aurélio", 432)
	var layer: Control = col.get_meta("overlay")
	var book := Run.memory
	_text(col, "%d fragmentos   /   Ganhe mais ao terminar uma campanha." % book.shards, UI.GOLD)
	var grid := _grid(col)
	var description := _text(col, "")
	description.custom_minimum_size.y = 44
	var action := UI.button("", Callable())
	col.add_child(action)
	var state := {"key": selected}
	var group := ButtonGroup.new()
	var select := func(key: String):
		state.key = key
		var entry: Array = MemoryBook.UNLOCKS[key]
		var owned := key in book.owned
		description.text = entry[2]
		action.text = "Desbloquear %s por %d" % [entry[1], entry[0]]
		action.disabled = book.shards < entry[0]
		if owned:
			action.text = "Desbloqueado"
			action.disabled = true
			if key == "jade":
				action.text = "Usar marfim" if book.jade else "Usar jade"
				action.disabled = false
			elif key == "letter":
				description.text = MemoryBook.LETTER
	for key in MemoryBook.UNLOCKS:
		var entry: Array = MemoryBook.UNLOCKS[key]
		var label := "%s  ·  %s" % [entry[1], "aberto" if key in book.owned else str(entry[0])]
		var b := UI.button(label, select.bind(key))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = key == selected
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	select.call(selected)
	action.pressed.connect(func():
		var key: String = state.key
		if key == "jade" and key in book.owned:
			book.jade = not book.jade
			if not book.save():
				book.jade = not book.jade
		elif not book.unlock(key):
			description.text = "Não foi possível salvar as memórias."
			return
		Sfx.play("absolved")
		layer.queue_free()
		source.text = "Memórias  ·  %d" % book.shards
		open(parent, source, key))
	col.add_child(UI.button("Voltar", layer.queue_free))


static func prepare(parent: Control, launch: Callable) -> void:
	var col := UI.overlay(parent, "Nova campanha", 432)
	col.add_theme_constant_override("separation", 5)
	var layer: Control = col.get_meta("overlay")
	var state := {"legion": false}
	if "legion" in Run.memory.owned:
		col.add_child(UI.choice_row(["Guarda real", "Legião de peões"], 0, func(i): state.legion = i == 1))
	var options := Run.memory.powers()
	options.shuffle()
	picker(col, options.slice(0, 3), func(key): launch.call(key, state.legion))
	col.add_child(UI.button("Voltar", func(): layer.queue_free()))


static func picker(col: VBoxContainer, options: Array, choose: Callable) -> void:
	_text(col, "Escolha um poder para usar uma vez por batalha.", UI.GOLD)
	for key in options:
		var entry: Array = MemoryBook.POWERS[key]
		## Botão e descrição colados, como um dropdown sempre aberto.
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 0)
		col.add_child(group)
		group.add_child(UI.button(entry[0], choose.bind(key)))
		_boxed_text(group, entry[1])


## Descrição sobre fundo escuro, para ler bem por cima do vinho do painel.
static func _boxed_text(col: VBoxContainer, text: String) -> Label:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UI.INK, 0.75)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", style)
	col.add_child(box)
	var l := UI.label(text, UI.FS_UI, UI.CREAM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l
