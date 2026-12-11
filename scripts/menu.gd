extends Control
## Menu principal.

const GAME_SCENE := "res://scenes/game.tscn"
const TEX_ICONS := preload("res://assets/sprites/icons.png")

var anim_t := 0.0


func _ready() -> void:
	theme = UI.theme()
	add_child(HalftoneBg.new())
	Music.play("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vb := VBoxContainer.new()
	vb.position = Vector2(220, 150)
	vb.size = Vector2(200, 0)
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)
	vb.add_child(UI.button("Jogar", _on_play, 200))
	vb.add_child(UI.button("Como jogar", func(): Panels.open_rules(self), 200))
	vb.add_child(UI.button("Configurações", func(): Panels.open_settings(self), 200))
	vb.add_child(UI.button("Sair", func(): get_tree().quit(), 200))


func _on_play() -> void:
	var vb := UI.overlay(self, "Novo jogo", 330)
	var layer: Control = vb.get_meta("overlay")
	vb.add_child(UI.label("Adversário", UI.FS_TEXT, UI.C_DIM))
	var ai_box := VBoxContainer.new()
	ai_box.add_theme_constant_override("separation", 6)
	vb.add_child(UI.choice_row(["Computador", "2 jogadores"], 0 if Settings.vs_ai else 1,
		func(i): Settings.set_value("vs_ai", i == 0); ai_box.visible = i == 0))
	ai_box.visible = Settings.vs_ai
	vb.add_child(ai_box)
	ai_box.add_child(UI.label("Dificuldade", UI.FS_TEXT, UI.C_DIM))
	ai_box.add_child(UI.choice_row(["Fácil", "Médio", "Difícil"], Settings.ai_level,
		func(i): Settings.set_value("ai_level", i)))
	ai_box.add_child(UI.label("Suas peças", UI.FS_TEXT, UI.C_DIM))
	ai_box.add_child(UI.choice_row(["Brancas", "Pretas", "Sorteio"], Settings.human_color,
		func(i): Settings.set_value("human_color", i)))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	vb.add_child(spacer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)
	var back := UI.button("Voltar", func(): layer.queue_free())
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(back)
	var start := UI.button("Começar", func(): get_tree().change_scene_to_file(GAME_SCENE))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(start)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and get_child_count() == 2:  # fundo + botões, sem painel aberto
		_on_play()


func _process(delta: float) -> void:
	anim_t += delta
	queue_redraw()


func _draw() -> void:
	var f := UI.font()
	# título
	draw_string(f, Vector2(0, 86), "REMORSE CHESS", HORIZONTAL_ALIGNMENT_CENTER, 640, UI.FS_BIG,
		Color("#3a0a16"))
	draw_string(f, Vector2(0, 82), "REMORSE CHESS", HORIZONTAL_ALIGNMENT_CENTER, 640, UI.FS_BIG, UI.C_ACCENT)
	draw_string(f, Vector2(0, 112), "xadrez com peso na consciência", HORIZONTAL_ALIGNMENT_CENTER, 640,
		UI.FS_TEXT, UI.C_DIM)
	# peças decorativas: um peão culpado chorando e um bispo
	var bob := 0 if fmod(anim_t, 1.2) < 0.6 else 1
	_deco(Vector2(128, 190), RemorseGame.PAWN, RemorseGame.WHITE, true, bob)
	_deco(Vector2(448, 190), RemorseGame.BISHOP, RemorseGame.BLACK, false, 1 - bob)
	draw_string(f, Vector2(0, 350), "v0.4  -  Esc pausa  |  M som  |  F11 tela cheia",
		HORIZONTAL_ALIGNMENT_CENTER, 640, UI.FS_SMALL, UI.C_DIM)


func _deco(pos: Vector2, type: int, color: int, guilty: bool, bob: int) -> void:
	# desenhado em 2x para destaque
	draw_set_transform(pos, 0, Vector2(2, 2))
	if guilty:
		draw_texture_rect_region(TEX_ICONS, Rect2(Vector2(2, 25), Vector2(28, 9)), Rect2(0, 0, 28, 9))
	UI.draw_piece(self, type, color, Vector2(0, -bob))
	if guilty:
		draw_texture_rect_region(TEX_ICONS, Rect2(Vector2(23, 1 + bob), Vector2(7, 10)), Rect2(30, 0, 7, 10))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
