extends Control
## Tela de início: logo à esquerda, menu com ícones e barra de seleção (mouse ou
## setas + Enter) e, à direita, o rei sozinho na pedra enquanto o povo carrega a
## culpa debaixo da chuva.

const GAME_SCENE := "res://scenes/game.tscn"
const RUN_SCENE := "res://scenes/run_map.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TEX_LOGO := preload("res://assets/sprites/logo.png")
const VERSION := "v0.9"
const LOGO_POS := Vector2(22, 28)
const LOGO_O := 139.0          ## centro do "O" no logo (a nuvem chove nele)
const ITEM_POS := Vector2(34, 112)
const ITEM_SIZE := Vector2(206, 28)
const ITEM_GAP := 36.0
const SHADE := Color(0.04, 0.01, 0.03, 0.45)

var anim_t := 0.0
var sel := 0                 ## item em destaque (mouse ou teclado)
var hot: Array = []          ## 0..1 por item: quanto a barra de seleção já cresceu
var flash := 0.0             ## brilho rápido no item escolhido
var items: Array = []        ## [ícone, texto, descrição, ação]
var _key_sel: PixelBox
var _key_press: PixelBox


func _ready() -> void:
	theme = UI.theme()
	add_child(HalftoneBg.new())
	Music.play("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_key_sel = UI.key_box("hover")
	_key_press = UI.key_box("pressed")
	var camp_desc := "Continue de onde parou: a campanha está salva." if Run.has_save() \
		else "A história de Aurélio, o rei que não sente culpa."
	items = [
		["campaign", "Campanha", camp_desc, _on_campaign],
		["play", "Partida livre", "Xadrez com culpa contra o computador ou um amigo.", _on_play],
		["help", "Como jogar", "A culpa e a absolvição, passo a passo.", func(): Tutorial.open(self)],
		["settings", "Configurações", "Som, música, tela cheia e efeito VHS.", func(): Panels.open_settings(self)],
		["quit", "Sair", "O peso continua aqui quando você voltar.", func(): get_tree().quit()],
	]
	if OS.has_feature("web"):
		items.pop_back()   # no navegador não dá para "sair": é só fechar a aba
	for i in items.size():
		hot.append(0.0)
	if Run.restart_pending:   # segurou R na campanha: recomeça pela escolha do poder
		Run.restart_pending = false
		_new_campaign()


func _overlay_open() -> bool:
	return get_child_count() > 1   # só o fundo = nenhum painel aberto


func _item_rect(i: int) -> Rect2:
	return Rect2(ITEM_POS + Vector2(0, i * ITEM_GAP), ITEM_SIZE)


## Entrada em cascata: 0 = fora da tela, 1 = no lugar.
func _intro(i: int) -> float:
	var k := clampf((anim_t - 0.15 - i * 0.07) / 0.3, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


func _activate(i: int) -> void:
	sel = i
	flash = 1.0
	Sfx.play("ui")
	items[i][3].call()


func _gui_input(event: InputEvent) -> void:
	if _overlay_open():
		return
	if event is InputEventMouseMotion:
		for i in items.size():
			if _item_rect(i).grow_individual(10, 2, 30, 2).has_point(event.position):
				if sel != i:
					sel = i
					Sfx.play("hover")
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in items.size():
			if _item_rect(i).grow_individual(10, 2, 30, 2).has_point(event.position):
				_activate(i)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or _overlay_open():
		return
	match event.keycode:
		KEY_UP, KEY_W:
			sel = posmod(sel - 1, items.size())
			Sfx.play("hover")
		KEY_DOWN, KEY_S:
			sel = posmod(sel + 1, items.size())
			Sfx.play("hover")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo:
				_activate(sel)




func _on_campaign() -> void:
	if not Run.has_save() and not Settings.started_campaign:
		_launch("", false)   # primeira vez: direto para o tabuleiro
		return
	var vb := UI.overlay(self, "Campanha", 250)
	var layer: Control = vb.get_meta("overlay")
	if Run.has_save():
		vb.add_child(UI.button("Continuar", func():
			if Run.load_save():
				if Run.data.outcome == "loss":   # derrotas salvas por versões anteriores
					Fx.change_scene(Defeat.SCENE)
				else:
					Fx.change_scene(GAME_SCENE if Run.in_opening() else RUN_SCENE)))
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
	var memories := UI.button("Memórias  ·  %d" % Run.memory.shards, Callable())
	memories.pressed.connect(MemoryPanel.open.bind(self, memories))
	vb.add_child(memories)
	vb.add_child(UI.button("Prólogo", func(): Story.play(Lore.PROLOGUE, MENU_SCENE)))
	vb.add_child(UI.button("Voltar", func(): layer.queue_free()))


func _new_campaign() -> void:
	MemoryPanel.prepare(self, _launch)


func _launch(power: String, legion: bool) -> void:
	Run.new_run(power, legion)
	if not Settings.started_campaign:
		Settings.set_value("started_campaign", true)
	Fx.change_scene(GAME_SCENE)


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




func _process(delta: float) -> void:
	anim_t += delta
	flash = maxf(0.0, flash - delta * 3.0)
	for i in hot.size():
		hot[i] = move_toward(hot[i], 1.0 if i == sel else 0.0, delta * 7.0)
	queue_redraw()


func _draw() -> void:
	_draw_scene()
	# escurece a esquerda para o menu ler bem
	for k in 24:
		draw_rect(Rect2(k * 12, 0, 12, 341), Color(UI.INK, 0.6 * (1.0 - k / 24.0)))
	_draw_logo()
	for i in items.size():
		_draw_item(i)
	# descrição do item em destaque
	var a := _intro(items.size())
	UI.outlined(self, Vector2(ITEM_POS.x + 2, ITEM_POS.y + items.size() * ITEM_GAP + 12), items[sel][2], UI.FS_UI,
		Color(UI.C_DIM, a), 300, HORIZONTAL_ALIGNMENT_LEFT, 3)
	# barra de baixo
	draw_rect(Rect2(0, 341, 640, 19), Color(UI.INK, 0.85))
	draw_rect(Rect2(0, 341, 640, 1), UI.WINE)
	var f := UI.font()
	draw_string(f, Vector2(10, 355), "Setas + Enter: escolher   |   M: som   |   F11: tela cheia", HORIZONTAL_ALIGNMENT_LEFT, -1,
		UI.FS_SMALL, UI.ROSE_L)
	draw_string(f, Vector2(0, 355), VERSION, HORIZONTAL_ALIGNMENT_RIGHT, 630, UI.FS_SMALL, UI.ROSE_L)


func _draw_logo() -> void:
	var k := clampf(anim_t / 0.5, 0.0, 1.0)
	var drop := (1.0 - (1.0 - pow(1.0 - k, 3.0))) * -30.0
	var pos := (LOGO_POS + Vector2(0, drop + roundf(sin(anim_t * 1.4) * 1.5))).round()
	draw_texture(TEX_LOGO, pos + Vector2(0, 3), Color(0, 0, 0, 0.35 * k))
	draw_texture(TEX_LOGO, pos, Color(1, 1, 1, k))
	# a nuvem de culpa chovendo em cima do "O"
	var cp := pos + Vector2(LOGO_O - 26, -22)
	draw_set_transform(cp, 0.0, Vector2(2, 2))
	UI.draw_guilt_cloud(self, Vector2(-3, 13), anim_t, 0.2, k)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_item(i: int) -> void:
	var r := _item_rect(i)
	var ent := _intro(i)
	r.position.x -= (1.0 - ent) * 80.0
	var e: float = hot[i]
	e = e * e * (3.0 - 2.0 * e)
	var ci := get_canvas_item()
	var a := ent
	# faixa escura de fundo, com uma marquinha vinho
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size - Vector2(0, 6)), Color(UI.INK, 0.55 * a))
	draw_rect(Rect2(r.position + Vector2(0, 2), Vector2(3, r.size.y - 6)), Color(UI.ROSE_D, a))
	var shift := roundf(8.0 * e)
	# barra creme que cresce da esquerda no item em destaque
	if e > 0.03:
		var bw := maxf(16.0, roundf(r.size.x * e))
		var box := _key_press if (i == sel and flash > 0.5) else _key_sel
		box.draw(ci, Rect2(r.position + Vector2(shift, 0), Vector2(bw, r.size.y)))
		# setinha dourada apontando
		var ax := r.position.x - 12.0 + roundf(sin(anim_t * 6.0) * 2.0)
		var ay := r.position.y + 7.0
		for k in 5:
			draw_rect(Rect2(ax + k, ay + k, 1, 10 - 2 * k), Color(UI.GOLD, e * a))
		draw_rect(Rect2(ax - 1, ay - 1, 1, 12), Color(UI.INK, e * a))
	var bob := roundf(absf(sin(anim_t * 5.0)) * 2.0 * e)
	draw_texture_rect_region(MapArt.TEX, Rect2(r.position + Vector2(10 + shift, 4 - bob), Vector2(16, 16)),
		MapArt.menu_icon(items[i][0]), Color(1, 1, 1, a))
	var base := Vector2(r.position.x + 34 + shift, UI.plaque_baseline(r, UI.FS_UI))
	if e > 0.5:
		draw_string(UI.font(), base, items[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI, Color(UI.INK, a))
	else:
		UI.outlined(self, base, items[i][1], UI.FS_UI, Color(UI.CREAM, a), -1, HORIZONTAL_ALIGNMENT_LEFT, 3)


# ---------------------------------------------------------------- cena da direita

func _oval(c: Vector2, w: float, col: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, w / 2.0, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _piece(type: int, foot: Vector2, s: float, guilty: bool, phase := 0.0) -> void:
	_oval(foot + Vector2(0, -1), 24 * s, SHADE)
	draw_set_transform((foot - Vector2(16, 30) * s).round(), 0.0, Vector2(s, s))
	if guilty:
		UI.draw_guilt_token(self, Vector2.ZERO)
	UI.draw_piece(self, type, RemorseGame.WHITE, Vector2.ZERO, false, UI.GUILT_TINT if guilty else Color.WHITE)
	if guilty:
		UI.draw_guilt_cloud(self, Vector2.ZERO, anim_t, phase)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_scene() -> void:
	# céu da noite por cima do halftone (que fica só como textura)
	var sky := [Color("#0e070c"), Color("#160a12"), Color("#1e0d17"), Color("#27111d"), Color("#311523"),
		Color("#3a1a2a")]
	for k in sky.size():
		draw_rect(Rect2(0, k * 44, 640, 44 if k < sky.size() - 1 else 140), Color(sky[k], 0.82))
	for k in 22:   # estrelas
		var sp := Vector2(260 + fmod(k * 71.3, 370), 8 + fmod(k * 37.7, 150))
		draw_rect(Rect2(sp.round(), Vector2(1, 1)), Color(UI.CREAM, 0.25 + 0.35 * (0.5 + 0.5 * sin(anim_t * 1.7 + k))))
	# lua grande atrás das nuvens
	var moon := Vector2(512, 92)
	for k in 3:
		draw_circle(moon, 54 - k * 10, Color("#f3c8c8", 0.05 + k * 0.03))
	draw_circle(moon, 30, Color("#f6d9d2"))
	draw_circle(moon + Vector2(8, -6), 7, Color("#ecc4c0"))
	draw_circle(moon + Vector2(-10, 9), 4, Color("#ecc4c0"))
	for k in 3:   # nuvens pesadas passando devagar
		var x := fmod(380.0 + k * 120.0 + anim_t * (4.0 + k), 360.0) + 300.0
		draw_set_transform(Vector2(x, 64 + k * 22).round(), 0.0, Vector2(3, 3))
		draw_texture_rect_region(UI.TEX_ICONS, Rect2(Vector2.ZERO, UI.R_GUILT_CLOUD.size), UI.R_GUILT_CLOUD,
			Color(0.75, 0.7, 0.8, 0.55))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	# morros ao longe, com Alvor em ruínas soltando fumaça
	draw_colored_polygon(PackedVector2Array([Vector2(250, 262), Vector2(330, 238), Vector2(420, 252),
		Vector2(540, 226), Vector2(640, 240), Vector2(640, 360), Vector2(250, 360)]), Color("#2b1622"))
	var castle := MapArt.R_FORTRESS
	draw_texture_rect_region(MapArt.TEX, Rect2(Vector2(584, 196), castle.size * 0.75), castle, Color(0.32, 0.22, 0.3))
	for k in 5:
		var f := fmod(anim_t * 0.25 + k / 5.0, 1.0)
		draw_circle(Vector2(612 + sin(f * 5.0 + k) * 4.0 - f * 18.0, 200 - f * 60.0).round(), 3.0 + f * 7.0,
			Color("#24101a", 0.55 * (1.0 - f)))
	# Ermo, pequenininho, olhando de longe
	draw_texture_rect_region(MapArt.TEX, Rect2(Vector2(338, 214), Vector2(32, 32)), MapArt.R_ERMO, Color(0.7, 0.62, 0.78))
	var g := 0.5 + 0.5 * sin(anim_t * 2.4)
	draw_circle(Vector2(361, 217), 3 + g, Color("#c9b8ff", 0.25 + 0.3 * g))
	# chão mais perto
	draw_colored_polygon(PackedVector2Array([Vector2(280, 312), Vector2(400, 296), Vector2(560, 306),
		Vector2(640, 298), Vector2(640, 360), Vector2(280, 360)]), Color("#1e0d16"))
	# o morrinho onde o rei fica, acima de todo mundo
	var hill := PackedVector2Array()
	for k in 17:
		var a := PI + PI * k / 16.0
		hill.append(Vector2(470 + cos(a) * 64.0, 304 + sin(a) * 44.0).round())
	hill.append(Vector2(534, 320))
	hill.append(Vector2(406, 320))
	draw_colored_polygon(hill, Color("#3a2030"))
	var rim := PackedVector2Array()
	for k in range(4, 13):
		var a := PI + PI * k / 16.0
		rim.append(Vector2(470 + cos(a) * 64.0, 304 + sin(a) * 44.0).round())
	draw_polyline(rim, Color("#74485a"), 2.0)
	for p in [Vector2(446, 286), Vector2(492, 292), Vector2(470, 300), Vector2(512, 304)]:   # pedrinhas
		draw_rect(Rect2(p, Vector2(4, 2)), Color("#4e2c3c"))
	# o rei, sem culpa nenhuma, com o luar nele
	draw_circle(Vector2(470, 226), 30 + sin(anim_t * 1.5) * 2.0, Color(UI.GOLD, 0.08))
	_piece(RemorseGame.KING, Vector2(470, 262), 2.0, false)
	# o povo embaixo, cada um com a sua nuvem
	_piece(RemorseGame.PAWN, Vector2(392, 334), 2.0, true, 0.1)
	_piece(RemorseGame.KNIGHT, Vector2(554, 338), 2.0, true, 0.5)
	_piece(RemorseGame.PAWN, Vector2(616, 330), 2.0, true, 0.8)
	_piece(RemorseGame.ROOK, Vector2(320, 340), 2.0, true, 0.3)
	# garoa fina por cima de tudo
	for k in 60:
		var x0 := 260.0 + fmod(k * 53.7, 380.0)
		var f := fmod(anim_t * 0.55 + k * 0.137, 1.0)
		draw_rect(Rect2(Vector2(x0 - f * 10.0, f * 370.0 - 8.0).round(), Vector2(1, 4)), Color(UI.GUILT_RAIN, 0.28))
