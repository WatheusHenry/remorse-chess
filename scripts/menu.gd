extends Control
## Menu principal: título ondulando, redemoinho de peças em volta e botões-tecla.

const GAME_SCENE := "res://scenes/game.tscn"
const RUN_SCENE := "res://scenes/run_map.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TEX_PIECES := preload("res://assets/sprites/pieces.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const TITLE := "REMORSE"

var anim_t := 0.0
var orbit: Array = []      ## peças girando: {type, color, ang, rx, ry, speed, guilty}
var drops: Array = []      ## lágrimas caindo do peão do menu
var drop_timer := 0.0
var buttons: VBoxContainer


func _ready() -> void:
	theme = UI.theme()
	var bg := HalftoneBg.new()
	bg.swirl = 1.0
	add_child(bg)
	Music.play("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for i in 16:
		orbit.append({"type": [1, 1, 1, 2, 3, 4, 5, 6][i % 8], "color": i % 2,
			"ang": TAU * i / 16.0 + randf_range(-0.1, 0.1), "rx": randf_range(250, 330),
			"ry": randf_range(130, 175), "speed": randf_range(0.10, 0.16), "guilty": i % 5 == 0,
			"spin": randf_range(-0.6, 0.6)})

	buttons = VBoxContainer.new()
	buttons.position = Vector2(236, 162)
	buttons.size = Vector2(168, 0)
	buttons.add_theme_constant_override("separation", 7)
	add_child(buttons)
	var list := [["Campanha", _on_campaign], ["Partida livre", _on_play], ["Como jogar", func(): Tutorial.open(self)],
		["Configurações", func(): Panels.open_settings(self)], ["Sair", func(): get_tree().quit()]]
	for i in list.size():
		var b := UI.button(list[i][0], list[i][1], 168)
		buttons.add_child(b)
		# entrada em cascata
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(0.15 + i * 0.07)
		tw.tween_property(b, "modulate:a", 1.0, 0.15)


func _on_campaign() -> void:
	if not Run.has_save() and not Settings.seen_prologue:
		_new_campaign()   # primeira vez: direto para o prólogo
		return
	var vb := UI.overlay(self, "Campanha", 250)
	var layer: Control = vb.get_meta("overlay")
	if Run.has_save():
		vb.add_child(UI.button("Continuar", func():
			if Run.load_save():
				Fx.change_scene(RUN_SCENE)))
		vb.add_child(UI.button("Nova campanha", func():
			layer.queue_free()
			var cv := UI.overlay(self, "Começar de novo?", 270)
			var cl: Control = cv.get_meta("overlay")
			var warn := UI.label("A campanha salva será perdida.", UI.FS_UI, UI.C_DIM)
			warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(warn)
			cv.add_child(UI.button("Sim, nova campanha", _new_campaign))
			cv.add_child(UI.button("Voltar", func(): cl.queue_free()))))
	else:
		vb.add_child(UI.button("Nova campanha", _new_campaign))
	vb.add_child(UI.button("Prólogo", func(): Story.play(Lore.PROLOGUE, MENU_SCENE)))
	vb.add_child(UI.button("Voltar", func(): layer.queue_free()))


## Nova campanha; na primeira vez passa pelo prólogo antes do mapa.
func _new_campaign() -> void:
	Run.new_run()
	if Settings.seen_prologue:
		Fx.change_scene(RUN_SCENE)
	else:
		Settings.set_value("seen_prologue", true)
		Story.play(Lore.PROLOGUE, RUN_SCENE)


func _on_play() -> void:
	Run.data = {}   # partida livre: nada da campanha (o save continua no disco)
	var vb := UI.overlay(self, "Partida livre", 310)
	var layer: Control = vb.get_meta("overlay")
	vb.add_child(UI.label("Adversário", UI.FS_UI, UI.C_DIM))
	var ai_box := VBoxContainer.new()
	ai_box.add_theme_constant_override("separation", 8)
	vb.add_child(UI.choice_row(["Computador", "2 jogadores"], 0 if Settings.vs_ai else 1,
		func(i): Settings.set_value("vs_ai", i == 0); ai_box.visible = i == 0))
	ai_box.visible = Settings.vs_ai
	vb.add_child(ai_box)
	ai_box.add_child(UI.label("Dificuldade", UI.FS_UI, UI.C_DIM))
	ai_box.add_child(UI.choice_row(["Fácil", "Médio", "Difícil"], Settings.ai_level,
		func(i): Settings.set_value("ai_level", i)))
	ai_box.add_child(UI.label("Suas peças", UI.FS_UI, UI.C_DIM))
	ai_box.add_child(UI.choice_row(["Brancas", "Pretas", "Sorteio"], Settings.human_color,
		func(i): Settings.set_value("human_color", i)))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	vb.add_child(spacer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var back := UI.button("Voltar", func(): layer.queue_free())
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(back)
	var start := UI.button("Começar!", func(): Fx.change_scene(GAME_SCENE))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(start)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and get_child_count() == 2:  # fundo + botões, sem painel aberto
		_on_play()


func _process(delta: float) -> void:
	anim_t += delta
	for o in orbit:
		o.ang = fmod(o.ang + o.speed * delta, TAU)
	drop_timer -= delta
	if drop_timer <= 0.0:
		drop_timer = randf_range(0.5, 1.1)
		drops.append({"pos": Vector2(167, 224), "vel": Vector2(randf_range(-8, 8), 0), "t": 0.0})
	for d in drops:
		d.t += delta
		d.vel.y += 240.0 * delta
		d.pos += d.vel * delta
	drops = drops.filter(func(d): return d.t < 0.6)
	queue_redraw()


func _draw() -> void:
	var f := UI.font()
	var center := Vector2(320, 190)

	# redemoinho: as de trás (sen < 0) escuras e pequenas, as da frente claras e grandes
	var sorted := orbit.duplicate()
	sorted.sort_custom(func(a, b): return sin(a.ang) < sin(b.ang))
	for o in sorted:
		var depth := (sin(o.ang) + 1.0) / 2.0
		var pos: Vector2 = center + Vector2(cos(o.ang) * o.rx, sin(o.ang) * o.ry)
		var sc := 1.0 if depth < 0.55 else 2.0
		var shade := lerpf(0.35, 1.0, depth)
		var rot: float = sin(anim_t * 1.3 + o.ang * 3.0) * 0.25 * o.spin
		draw_set_transform(pos.round(), rot, Vector2(sc, sc))
		draw_texture_rect_region(TEX_PIECES, Rect2(-16, -16, 32, 32),
			Rect2((o.type - 1) * 32, o.color * 32, 32, 32), Color(shade, shade * 0.85, shade * 0.9, 1))
		if o.guilty:
			UI.draw_guilt_cloud(self, Vector2(-16, -16), anim_t, o.ang, shade)
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# título: letras ondulando com contorno grosso e sombra dura
	var size := UI.FS_BIG
	var widths: Array = []
	var total := 0.0
	for ch in TITLE:
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 2
		widths.append(w)
		total += w
	var x := 320.0 - total / 2.0
	for i in TITLE.length():
		var y := 80.0 + roundf(sin(anim_t * 3.0 + i * 0.55) * 4.0)
		var col := UI.RED.lerp(UI.ROSE_L, 0.5 + 0.5 * sin(anim_t * 2.0 + i * 0.8))
		var pos := Vector2(roundf(x), y)
		draw_string_outline(f, pos + Vector2(3, 5), TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, UI.INK)
		draw_string(f, pos + Vector2(3, 5), TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, UI.INK)
		draw_string_outline(f, pos, TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, UI.INK)
		draw_string(f, pos, TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += widths[i]

	# "CHESS" numa placa creme, balançando
	var plate := Rect2(278, 92, 84, 26)
	var tilt := sin(anim_t * 1.7) * 0.04
	draw_set_transform(plate.get_center(), tilt, Vector2.ONE)
	UI.plaque_box().draw(get_canvas_item(), Rect2(-plate.size / 2.0, plate.size))
	draw_string(f, Vector2(-plate.size.x / 2.0, 5), "CHESS", HORIZONTAL_ALIGNMENT_CENTER, plate.size.x,
		UI.FS_TEXT, UI.INK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	UI.outlined(self, Vector2(0, 144), "xadrez com peso na consciência", UI.FS_UI, UI.CREAM, 640,
		HORIZONTAL_ALIGNMENT_CENTER, 4)

	# um peão culpado chorando e um bispo pronto para absolver
	var bob := roundf(absf(sin(anim_t * 2.5)) * 3.0)
	_deco(Vector2(118, 200), RemorseGame.PAWN, RemorseGame.WHITE, true, 0.0, sin(anim_t * 5.0) * 0.04)
	_deco(Vector2(458, 200), RemorseGame.BISHOP, RemorseGame.BLACK, false, bob, 0.0)
	for d in drops:
		draw_rect(Rect2(d.pos.round(), Vector2(2, 3)), Color("#9ad6ff", 1.0 - d.t / 0.6))

	UI.outlined(self, Vector2(0, 352), "v0.8   Esc pausa  |  M som  |  F11 tela cheia", UI.FS_SMALL, UI.ROSE_L,
		630, HORIZONTAL_ALIGNMENT_RIGHT, 3)


func _deco(pos: Vector2, type: int, color: int, guilty: bool, bob: float, rot: float) -> void:
	# desenhado em 2x para destaque, girando em torno da base
	draw_texture_rect_region(TEX_ICONS, Rect2(pos + Vector2(8, 50), Vector2(48, 14)), Rect2(0, 16, 24, 7))
	draw_set_transform(pos + Vector2(32, 64), rot, Vector2(2, 2))
	if guilty:
		UI.draw_guilt_token(self, Vector2(-16, -32))
	UI.draw_piece(self, type, color, Vector2(-16, -32 - bob / 2.0), false, UI.GUILT_TINT if guilty else Color.WHITE)
	if guilty:
		UI.draw_guilt_cloud(self, Vector2(-16, -32 - bob / 2.0), anim_t, pos.x * 0.01)
	draw_set_transform_matrix(Transform2D.IDENTITY)
