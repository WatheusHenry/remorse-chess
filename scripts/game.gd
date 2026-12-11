extends Control
## Tela de jogo: tabuleiro centralizado, sem painel. Esc abre a pausa.
## Resolução interna 640x360. Casas e peças de 32x32.

const MENU_SCENE := "res://scenes/menu.tscn"
const SQ := 32
const BOARD_POS := Vector2(176, 36)           ## canto da imagem do tabuleiro (com moldura)
const ORIGIN := BOARD_POS + Vector2(16, 16)   ## canto da casa a8 (sem virar)

const TEX_BOARD := preload("res://assets/sprites/board.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const R_TOKEN := Rect2(0, 0, 28, 9)
const R_TEAR := Rect2(30, 0, 7, 10)
const R_X := Rect2(40, 0, 11, 11)

const C_LAST := Color(1.0, 0.9, 0.45, 0.28)
const C_MOVE := Color(0.16, 0.05, 0.1, 0.45)
const C_CHECK := Color(1.0, 0.15, 0.25, 0.5)

const PROMO_CHOICES := [RemorseGame.QUEEN, RemorseGame.ROOK, RemorseGame.BISHOP, RemorseGame.KNIGHT]
const POPUP := {
	"guilt": ["CULPA!", Color("#ff5a74")],
	"absolve_start": ["absolvendo...", Color("#ffd75e")],
	"absolved": ["ABSOLVIDO!", Color("#ffd75e")],
	"interrupted": ["interrompido", Color("#b69aa4")],
	"check": ["XEQUE!", Color("#ff5a74")],
}

var game := RemorseGame.new()
var selected := -1
var hovered := -1
var moves: Array = []
var blocked: Array = []
var promo_pending := {}
var flipped := false
var anim_t := 0.0
var popups: Array = []   ## { text, pos, color, t }
var pause_layer: Control
var end_layer: Control

# --- IA
const AI_MIN_THINK_MS := 450      ## nem a IA fácil responde "instantâneo"
var ai_color := -1                ## -1 = dois jogadores
var ai_level := 1
var ai_thread: Thread
var ai: RemorseAI
var ai_ply := -1
var ai_started := 0


func _ready() -> void:
	theme = UI.theme()
	add_child(HalftoneBg.new())
	Music.play("game")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	game.guilty_give_check = Settings.guilty_give_check
	Settings.changed.connect(func(): game.guilty_give_check = Settings.guilty_give_check)
	_setup_match()

	var pause_btn := UI.button("II", _open_pause)
	pause_btn.position = Vector2(598, 10)
	pause_btn.tooltip_text = "Pausa (Esc)"
	add_child(pause_btn)


func _setup_match() -> void:
	ai_color = -1
	flipped = false
	if Settings.vs_ai:
		var human: int = Settings.human_color
		if human == 2:
			human = randi() % 2
		ai_color = 1 - human
		ai_level = Settings.ai_level
		flipped = human == RemorseGame.BLACK
	_maybe_ai()


func _exit_tree() -> void:
	if ai != null:
		ai.abort()
	if ai_thread != null:
		ai_thread.wait_to_finish()


# ---------------------------------------------------------------- IA

func _ai_turn() -> bool:
	return ai_color >= 0 and game.turn == ai_color and game.result == ""


func _thinking() -> bool:
	return ai_thread != null


func _maybe_ai() -> void:
	if not _ai_turn() or _thinking():
		return
	ai = RemorseAI.new(ai_level)
	ai_ply = game.ply
	ai_started = Time.get_ticks_msec()
	ai_thread = Thread.new()
	ai_thread.start(ai.choose.bind(game.clone()))


func _poll_ai() -> void:
	if ai_thread == null or ai_thread.is_alive():
		return
	if Time.get_ticks_msec() - ai_started < AI_MIN_THINK_MS:
		return
	var res: Dictionary = ai_thread.wait_to_finish()
	ai_thread = null
	# a partida mudou enquanto pensava (desfazer/reiniciar): descarta e pensa de novo se for o caso
	if game.ply != ai_ply or not _ai_turn():
		_maybe_ai()
		return
	if not res.is_empty():
		_commit(res.move, res.promo)


func _process(delta: float) -> void:
	anim_t += delta
	if pause_layer == null:
		_poll_ai()
	for p in popups:
		p.t += delta
	popups = popups.filter(func(p): return p.t < 1.3)
	queue_redraw()


# ---------------------------------------------------------------- coordenadas

func _sq_pos(s: int) -> Vector2:
	var f := RemorseGame.file_of(s)
	var r := RemorseGame.rank_of(s)
	var col := 7 - f if flipped else f
	var row := r if flipped else 7 - r
	return ORIGIN + Vector2(col * SQ, row * SQ)


func _sq_from_pos(pos: Vector2) -> int:
	var local := (pos - ORIGIN) / SQ
	if local.x < 0 or local.y < 0 or local.x >= 8 or local.y >= 8:
		return -1
	var col := int(local.x)
	var row := int(local.y)
	return RemorseGame.sq(7 - col if flipped else col, row if flipped else 7 - row)


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	var f := UI.font()
	draw_texture(TEX_BOARD, BOARD_POS)
	_draw_turn_indicator()

	var absolving := game.absolving_ids()
	var check_sq := game.find_king(game.turn) if game.in_check(game.turn) else -1
	var blink := fmod(anim_t, 0.8) < 0.5

	for s in 64:
		var rect := Rect2(_sq_pos(s), Vector2(SQ, SQ))
		if not game.last_move.is_empty() and (s == game.last_move.from or s == game.last_move.to):
			draw_rect(rect, C_LAST)
		if s == check_sq:
			draw_rect(rect, C_CHECK)
		if s == hovered and s != selected and _interactive() and not _ai_turn():
			UI.pixel_frame(self, rect, Color(1, 1, 1, 0.35))
		if s == selected:
			UI.pixel_frame(self, rect, UI.C_GOLD)

	for i in 8:
		var fi := 7 - i if flipped else i
		var ri := i if flipped else 7 - i
		draw_string(f, ORIGIN + Vector2(i * SQ + 14, SQ * 8 + 11), "abcdefgh"[fi],
			HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_SMALL, UI.C_DIM)
		draw_string(f, ORIGIN + Vector2(-10, i * SQ + 19), str(ri + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_SMALL, UI.C_DIM)

	for s in 64:
		var p = game.piece_at(s)
		if p == null:
			continue
		var p0 := _sq_pos(s)
		var lift := 0
		if s == selected:
			lift = -2 if fmod(anim_t, 0.6) < 0.3 else -1
		if p.guilty:
			draw_texture_rect_region(TEX_ICONS, Rect2(p0 + Vector2(2, 25), R_TOKEN.size), R_TOKEN)
		UI.draw_piece(self, p.type, p.color, p0 + Vector2(0, lift))
		if p.guilty:
			var bob := 0 if fmod(anim_t + s * 0.13, 1.2) < 0.6 else 1
			draw_texture_rect_region(TEX_ICONS, Rect2(p0 + Vector2(23, 1 + bob), R_TEAR.size), R_TEAR)
		if absolving.has(p.id) and blink:
			UI.pixel_frame(self, Rect2(p0 + Vector2(1, 1), Vector2(SQ - 2, SQ - 2)), UI.C_GOLD)

	for m in moves:
		var p0 := _sq_pos(m.to)
		if m.capture >= 0:
			_corners(Rect2(p0, Vector2(SQ, SQ)), C_MOVE)
		else:
			draw_rect(Rect2(p0 + Vector2(12, 12), Vector2(8, 8)), C_MOVE)
	for t in blocked:
		draw_texture_rect_region(TEX_ICONS, Rect2(_sq_pos(t) + Vector2(11, 11), R_X.size), R_X)

	for p in popups:
		var rise := floorf(p.t * 18.0)
		var alpha := 1.0 if p.t < 0.9 else (0.5 if p.t < 1.1 else 0.25)  # some em degraus
		var pos: Vector2 = p.pos - Vector2(60, 4 + rise)
		draw_string(f, pos + Vector2(1, 1), p.text, HORIZONTAL_ALIGNMENT_CENTER, 120, UI.FS_TEXT,
			Color(0.08, 0.02, 0.05, alpha))
		draw_string(f, pos, p.text, HORIZONTAL_ALIGNMENT_CENTER, 120, UI.FS_TEXT, Color(p.color, alpha))

	if not promo_pending.is_empty():
		_draw_promo_picker()


func _draw_turn_indicator() -> void:
	# à esquerda do tabuleiro: o rei de quem joga, numa moldurinha
	var box := Rect2(108, 154, 48, 48)
	draw_rect(box, Color(UI.C_PANEL, 0.9))
	UI.pixel_frame(self, box, UI.C_BORDER, 2)
	UI.draw_piece(self, RemorseGame.KING, game.turn, box.position + Vector2(8, 6))
	var txt := "vez"
	if ai_color >= 0:
		txt = "pensando" if game.turn == ai_color else "sua vez"
		if txt == "pensando":
			txt += ".".repeat(int(anim_t * 3.0) % 4)
	if game.result == "" and game.in_check(game.turn) and game.turn != ai_color:
		txt = "XEQUE"
	draw_string(UI.font(), Vector2(box.position.x - 20, box.end.y + 14), txt, HORIZONTAL_ALIGNMENT_CENTER,
		box.size.x + 40, UI.FS_SMALL * 2, UI.C_ACCENT if txt == "XEQUE" else UI.C_DIM)
	if ai_color >= 0:
		var lv: String = RemorseAI.LEVELS[ai_level].name
		draw_string(UI.font(), Vector2(box.position.x - 20, box.position.y - 8), "CPU " + lv,
			HORIZONTAL_ALIGNMENT_CENTER, box.size.x + 40, UI.FS_SMALL, UI.C_DIM)


func _corners(r: Rect2, c: Color) -> void:
	var k := 8
	var w := 3
	for x in [r.position.x, r.end.x - k]:
		for y in [r.position.y, r.end.y - w]:
			draw_rect(Rect2(x, y, k, w), c)
	for x in [r.position.x, r.end.x - w]:
		for y in [r.position.y, r.end.y - k]:
			draw_rect(Rect2(x, y, w, k), c)


func _promo_rects() -> Array:
	var out: Array = []
	var w := 48
	var start := ORIGIN + Vector2(SQ * 4 - w * 2, SQ * 3 + 8)
	for i in 4:
		out.append(Rect2(start + Vector2(i * w, 0), Vector2(w, w)))
	return out


func _draw_promo_picker() -> void:
	draw_rect(Rect2(ORIGIN, Vector2(SQ * 8, SQ * 8)), Color(0.05, 0.02, 0.04, 0.7))
	draw_string(UI.font(), ORIGIN + Vector2(0, SQ * 3 - 4), "Promover para:", HORIZONTAL_ALIGNMENT_CENTER,
		SQ * 8, UI.FS_TEXT, UI.C_TEXT)
	var mouse := get_local_mouse_position()
	for i in 4:
		var r: Rect2 = _promo_rects()[i]
		draw_rect(r.grow(-2), Color("#efd9b0") if not r.has_point(mouse) else Color("#fff1cf"))
		UI.pixel_frame(self, r.grow(-2), UI.C_BORDER, 2)
		UI.draw_piece(self, PROMO_CHOICES[i], game.turn, r.position + Vector2(8, 6))


# ---------------------------------------------------------------- input

func _interactive() -> bool:
	return pause_layer == null and end_layer == null


func _gui_input(event: InputEvent) -> void:
	if not _interactive():
		return
	if event is InputEventMouseMotion:
		hovered = _sq_from_pos(event.position)
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var pos: Vector2 = event.position
	if not promo_pending.is_empty():
		var rects := _promo_rects()
		for i in 4:
			if rects[i].has_point(pos):
				_commit(promo_pending, PROMO_CHOICES[i])
				return
		promo_pending = {}
		return
	if game.result != "" or _ai_turn():
		return
	var s := _sq_from_pos(pos)
	if s < 0:
		_deselect()
		return
	for m in moves:
		if m.to == s:
			if m.promo:
				promo_pending = m
				Sfx.play("select")
			else:
				_commit(m)
			return
	if s in blocked:
		Sfx.play("blocked")
		_popup("não consegue...", _sq_pos(s) + Vector2(SQ / 2, 0), Color("#b69aa4"))
		return
	var p = game.piece_at(s)
	if p != null and p.color == game.turn and s != selected:
		selected = s
		moves = game.legal_moves(s)
		blocked = game.blocked_captures(s)
		Sfx.play("select")
	else:
		_deselect()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE:
		if pause_layer != null:
			_close_pause()
		elif end_layer == null:
			_open_pause()
	elif event.keycode == KEY_Z and _interactive():
		_on_undo()


func _deselect() -> void:
	selected = -1
	moves = []
	blocked = []


func _popup(text: String, pos: Vector2, color: Color) -> void:
	popups.append({"text": text, "pos": pos, "color": color, "t": 0.0})


func _commit(m: Dictionary, promo := RemorseGame.QUEEN) -> void:
	game.make_move(m, promo)
	Sfx.play_effects(game.effects)
	promo_pending = {}
	_deselect()
	var delay := 0.0
	for e in game.effect_at:
		var info: Array = POPUP[e[0]]
		var pos := _sq_pos(e[1]) + Vector2(SQ / 2, 0)
		get_tree().create_timer(delay).timeout.connect(_popup.bind(info[0], pos, info[1]))
		delay += 0.25
	if "check" in game.effects:
		var k := game.find_king(game.turn)
		get_tree().create_timer(delay + 0.1).timeout.connect(
			_popup.bind(POPUP.check[0], _sq_pos(k) + Vector2(SQ / 2, 0), POPUP.check[1]))
	if game.result != "":
		get_tree().create_timer(1.0).timeout.connect(_open_end)
	_maybe_ai()


func _on_undo() -> void:
	if not game.can_undo():
		return
	game.undo()
	# contra a IA, desfaz também o lance dela para voltar à sua vez
	if ai_color >= 0 and game.turn == ai_color and game.can_undo():
		game.undo()
	Sfx.play_effects(game.effects)
	promo_pending = {}
	_deselect()
	if ai != null:
		ai.abort()
	_maybe_ai()


func _restart() -> void:
	if ai != null:
		ai.abort()
	game.reset()
	popups.clear()
	promo_pending = {}
	_deselect()
	_setup_match()


# ---------------------------------------------------------------- pausa e fim

func _open_pause() -> void:
	if pause_layer != null or end_layer != null:
		return
	_deselect()
	var vb := UI.overlay(self, "Pausa", 220)
	pause_layer = vb.get_meta("overlay")
	vb.add_child(UI.button("Continuar", _close_pause))
	var undo := UI.button("Desfazer lance  (Z)", func(): _on_undo())
	undo.disabled = not game.can_undo()
	vb.add_child(undo)
	vb.add_child(UI.button("Virar tabuleiro", func(): flipped = not flipped; _close_pause()))
	vb.add_child(UI.button("Reiniciar partida", func(): _restart(); _close_pause()))
	vb.add_child(UI.button("Como jogar", func(): Panels.open_rules(pause_layer)))
	vb.add_child(UI.button("Configurações", func(): Panels.open_settings(pause_layer)))
	vb.add_child(UI.button("Menu principal", func(): get_tree().change_scene_to_file(MENU_SCENE)))


func _close_pause() -> void:
	if pause_layer != null:
		pause_layer.queue_free()
		pause_layer = null


func _open_end() -> void:
	if end_layer != null or game.result == "":
		return
	_close_pause()
	var title := "Xeque-mate!" if game.result.begins_with("Xeque") else "Empate"
	if ai_color >= 0 and game.result.begins_with("Xeque"):
		title = "Você perdeu..." if game.turn != ai_color else "Você venceu!"
	var vb := UI.overlay(self, title, 240)
	end_layer = vb.get_meta("overlay")
	var msg := UI.label(game.result.trim_prefix("Xeque-mate! "))
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(msg)
	vb.add_child(UI.label("%d lances" % ceili(game.move_log.size() / 2.0), UI.FS_TEXT, UI.C_DIM))
	vb.add_child(UI.button("Jogar de novo", func(): _close_end(); _restart()))
	vb.add_child(UI.button("Ver tabuleiro", _close_end))
	vb.add_child(UI.button("Menu principal", func(): get_tree().change_scene_to_file(MENU_SCENE)))


func _close_end() -> void:
	if end_layer != null:
		end_layer.queue_free()
		end_layer = null
