extends Control
## Interface pixel art do Remorse Chess.
## Resolução interna 640x360 (escala inteira na janela). Casas e peças de 32x32.

const SQ := 32
const BOARD_POS := Vector2(16, 36)            ## canto da imagem do tabuleiro (com moldura)
const ORIGIN := BOARD_POS + Vector2(16, 16)   ## canto da casa a8
const PANEL := Rect2(318, 16, 306, 328)

const TEX_BG := preload("res://assets/sprites/background.png")
const TEX_BOARD := preload("res://assets/sprites/board.png")
const TEX_PIECES := preload("res://assets/sprites/pieces.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
var FONT: FontFile = preload("res://assets/fonts/Jersey10-Regular.ttf")

const R_TOKEN := Rect2(0, 0, 28, 9)
const R_TEAR := Rect2(30, 0, 7, 10)
const R_X := Rect2(40, 0, 11, 11)

const C_TEXT := Color("#f3e2c3")
const C_DIM := Color("#b69aa4")
const C_ACCENT := Color("#e0405a")
const C_GOLD := Color("#ffd75e")
const C_PANEL := Color("#1a0d14")
const C_BORDER := Color("#a42a7a")
const C_SELECT := Color("#ffd75e")
const C_LAST := Color(1.0, 0.9, 0.45, 0.28)
const C_MOVE := Color(0.16, 0.05, 0.1, 0.45)
const C_CHECK := Color(1.0, 0.15, 0.25, 0.5)

const FS_TITLE := 30
const FS_TEXT := 20
const FS_SMALL := 10

const PROMO_CHOICES := [RemorseGame.QUEEN, RemorseGame.ROOK, RemorseGame.BISHOP, RemorseGame.KNIGHT]

var game := RemorseGame.new()
var selected := -1
var hovered := -1
var moves: Array = []
var blocked: Array = []
var promo_pending := {}
var flipped := false
var anim_t := 0.0

var status_label: Label
var events_label: RichTextLabel
var log_label: RichTextLabel
var undo_btn: Button
var check_btn: Button
var sound_btn: Button
var sfx: Sfx


func _ready() -> void:
	FONT.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	FONT.hinting = TextServer.HINTING_NONE
	FONT.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	theme = _make_theme()
	sfx = Sfx.new()
	add_child(sfx)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_panel()
	_refresh_panel()


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = FS_TEXT
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("default_color", "RichTextLabel", C_TEXT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color("#2a1420"), "hover": Color("#3f1a30"),
			"pressed": Color("#5c1546"), "disabled": Color("#1d1117"), "focus": Color(0, 0, 0, 0)}[state]
		sb.border_color = C_DIM if state == "disabled" else C_BORDER
		if state == "focus":
			sb.border_color = C_GOLD
			sb.draw_center = false
		sb.set_border_width_all(2)
		sb.set_content_margin_all(4)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.anti_aliasing = false
		t.set_stylebox(state, "Button", sb)
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", C_GOLD)
	t.set_color("font_disabled_color", "Button", Color("#6b5560"))
	var empty := StyleBoxEmpty.new()
	t.set_stylebox("normal", "RichTextLabel", empty)
	t.set_stylebox("focus", "RichTextLabel", empty)
	return t


func _build_panel() -> void:
	var vb := VBoxContainer.new()
	vb.position = PANEL.position + Vector2(10, 8)
	vb.size = Vector2(PANEL.size.x - 20, PANEL.size.y - 16)
	vb.add_theme_constant_override("separation", 4)
	add_child(vb)

	var title := Label.new()
	title.text = "REMORSE CHESS"
	title.add_theme_font_size_override("font_size", FS_TITLE)
	title.add_theme_color_override("font_color", C_ACCENT)
	vb.add_child(title)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.custom_minimum_size = Vector2(PANEL.size.x - 20, 34)
	vb.add_child(status_label)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)
	hb.add_child(_button("Novo", _on_new_game))
	undo_btn = _button("Desfazer", _on_undo)
	hb.add_child(undo_btn)
	hb.add_child(_button("Virar", func(): flipped = not flipped))
	sound_btn = _button("Som", _on_toggle_sound)
	hb.add_child(sound_btn)

	check_btn = _button("", _on_toggle_check)
	check_btn.tooltip_text = "Desligado (padrão): culpadas não ameaçam ninguém, nem o rei.\nLigado: culpadas não capturam, mas ainda dão xeque e mate."
	check_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(check_btn)

	events_label = RichTextLabel.new()
	events_label.bbcode_enabled = true
	events_label.custom_minimum_size = Vector2(0, 110)
	events_label.scroll_following = true
	vb.add_child(events_label)

	log_label = RichTextLabel.new()
	log_label.custom_minimum_size = Vector2(0, 60)
	log_label.scroll_following = true
	log_label.add_theme_color_override("default_color", C_DIM)
	vb.add_child(log_label)



func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): sfx.play("ui"))
	b.pressed.connect(cb)
	return b


func _process(delta: float) -> void:
	anim_t += delta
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
	draw_texture(TEX_BG, Vector2.ZERO)
	draw_texture(TEX_BOARD, BOARD_POS)
	_draw_panel_frame()

	var absolving := game.absolving_ids()
	var check_sq := game.find_king(game.turn) if game.in_check(game.turn) else -1
	var blink := fmod(anim_t, 0.8) < 0.5

	# realces das casas
	for s in 64:
		var p0 := _sq_pos(s)
		var rect := Rect2(p0, Vector2(SQ, SQ))
		if not game.last_move.is_empty() and (s == game.last_move.from or s == game.last_move.to):
			draw_rect(rect, C_LAST)
		if s == check_sq:
			draw_rect(rect, C_CHECK)
		if s == hovered and s != selected:
			_pixel_frame(rect, Color(1, 1, 1, 0.35))
		if s == selected:
			_pixel_frame(rect, C_SELECT)

	# coordenadas na moldura
	for i in 8:
		var f := 7 - i if flipped else i
		var r := i if flipped else 7 - i
		draw_string(FONT, ORIGIN + Vector2(i * SQ + 14, SQ * 8 + 11), "abcdefgh"[f],
			HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, C_DIM)
		draw_string(FONT, ORIGIN + Vector2(-10, i * SQ + 19), str(r + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, C_DIM)

	# peças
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
		_draw_piece(p.type, p.color, p0 + Vector2(0, lift))
		if p.guilty:
			var bob := 0 if fmod(anim_t + s * 0.13, 1.2) < 0.6 else 1
			draw_texture_rect_region(TEX_ICONS, Rect2(p0 + Vector2(23, 1 + bob), R_TEAR.size), R_TEAR)
		if absolving.has(p.id) and blink:
			_pixel_frame(Rect2(p0 + Vector2(1, 1), Vector2(SQ - 2, SQ - 2)), C_GOLD)

	# lances possíveis
	for m in moves:
		var p0 := _sq_pos(m.to)
		if m.capture >= 0:
			_corners(Rect2(p0, Vector2(SQ, SQ)), C_MOVE)
		else:
			draw_rect(Rect2(p0 + Vector2(12, 12), Vector2(8, 8)), C_MOVE)
	for t in blocked:
		draw_texture_rect_region(TEX_ICONS, Rect2(_sq_pos(t) + Vector2(11, 11), R_X.size), R_X)

	if not promo_pending.is_empty():
		_draw_promo_picker()
	elif game.result != "":
		var r := Rect2(ORIGIN + Vector2(24, SQ * 3), Vector2(SQ * 8 - 48, SQ * 2))
		draw_rect(r, C_PANEL)
		_pixel_frame(r, C_BORDER, 2)
		draw_string(FONT, r.position + Vector2(0, r.size.y / 2 + 6), game.result,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, FS_TEXT, C_TEXT)


func _draw_panel_frame() -> void:
	draw_rect(PANEL, Color(C_PANEL, 0.92))
	_pixel_frame(PANEL, C_BORDER, 2)
	_pixel_frame(PANEL.grow(-4), Color(C_BORDER, 0.35))


func _draw_piece(type: int, color: int, pos: Vector2) -> void:
	var region := Rect2((type - 1) * SQ, color * SQ, SQ, SQ)
	# sombra
	draw_texture_rect_region(TEX_PIECES, Rect2(pos + Vector2(2, 2), Vector2(SQ, SQ)), region, Color(0, 0, 0, 0.35))
	draw_texture_rect_region(TEX_PIECES, Rect2(pos, Vector2(SQ, SQ)), region)


func _pixel_frame(r: Rect2, c: Color, w := 1) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, w)), c)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), c)
	draw_rect(Rect2(r.position + Vector2(0, w), Vector2(w, r.size.y - 2 * w)), c)
	draw_rect(Rect2(r.position + Vector2(r.size.x - w, w), Vector2(w, r.size.y - 2 * w)), c)


func _corners(r: Rect2, c: Color) -> void:
	var k := 8
	var w := 3
	for corner in [r.position, r.position + Vector2(r.size.x - k, 0),
			r.position + Vector2(0, r.size.y - k), r.position + r.size - Vector2(k, k)]:
		var hx: float = corner.x if corner.x == r.position.x else r.end.x - k
		var vy: float = corner.y if corner.y == r.position.y else r.end.y - w
		draw_rect(Rect2(Vector2(hx, vy), Vector2(k, w)), c)
		var vx: float = corner.x if corner.x == r.position.x else r.end.x - w
		var hy: float = corner.y if corner.y == r.position.y else r.end.y - k
		draw_rect(Rect2(Vector2(vx, hy), Vector2(w, k)), c)


func _promo_rects() -> Array:
	var out: Array = []
	var w := 48
	var start := ORIGIN + Vector2(SQ * 4 - w * 2, SQ * 3 + 8)
	for i in 4:
		out.append(Rect2(start + Vector2(i * w, 0), Vector2(w, w)))
	return out


func _draw_promo_picker() -> void:
	draw_rect(Rect2(ORIGIN, Vector2(SQ * 8, SQ * 8)), Color(0.05, 0.02, 0.04, 0.7))
	draw_string(FONT, ORIGIN + Vector2(0, SQ * 3 - 4), "Promover para:", HORIZONTAL_ALIGNMENT_CENTER,
		SQ * 8, FS_TEXT, C_TEXT)
	var rects := _promo_rects()
	var mouse := get_local_mouse_position()
	for i in 4:
		var r: Rect2 = rects[i]
		draw_rect(r.grow(-2), Color("#efd9b0") if not r.has_point(mouse) else Color("#fff1cf"))
		_pixel_frame(r.grow(-2), C_BORDER, 2)
		_draw_piece(PROMO_CHOICES[i], game.turn, r.position + Vector2(8, 6))


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _sq_from_pos(event.position)
		hovered = h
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
	if game.result != "":
		return
	var s := _sq_from_pos(pos)
	if s < 0:
		_deselect()
		return
	for m in moves:
		if m.to == s:
			if m.promo:
				promo_pending = m
				sfx.play("select")
			else:
				_commit(m)
			return
	if s in blocked:
		sfx.play("blocked")
		return
	var p = game.piece_at(s)
	if p != null and p.color == game.turn and s != selected:
		selected = s
		moves = game.legal_moves(s)
		blocked = game.blocked_captures(s)
		sfx.play("select")
	else:
		_deselect()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			_on_new_game()
		elif event.keycode == KEY_Z:
			_on_undo()
		elif event.keycode == KEY_M:
			_on_toggle_sound()
		elif event.keycode == KEY_F11:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _deselect() -> void:
	selected = -1
	moves = []
	blocked = []


func _commit(m: Dictionary, promo := RemorseGame.QUEEN) -> void:
	game.make_move(m, promo)
	sfx.play_effects(game.effects)
	promo_pending = {}
	_deselect()
	_refresh_panel()


func _on_new_game() -> void:
	game.reset()
	promo_pending = {}
	events_label.clear()
	_deselect()
	_refresh_panel()


func _on_undo() -> void:
	if not game.can_undo():
		return
	game.undo()
	sfx.play_effects(game.effects)
	promo_pending = {}
	_deselect()
	_refresh_panel()


func _on_toggle_sound() -> void:
	sfx.muted = not sfx.muted
	sound_btn.text = "Mudo" if sfx.muted else "Som"


func _on_toggle_check() -> void:
	game.guilty_give_check = not game.guilty_give_check
	_deselect()
	_refresh_panel()


func _refresh_panel() -> void:
	if game.result != "":
		status_label.text = game.result
	else:
		var t := "Vez das %s" % RemorseGame.COLOR_PT[game.turn]
		if game.in_check(game.turn):
			t += " - XEQUE!"
		if not game.has_bishop(game.turn):
			t += "\nSem bispos: não pode absolver."
		status_label.text = t
	check_btn.text = ("[x]" if game.guilty_give_check else "[ ]") + " Culpadas dão xeque"
	for e in game.events:
		var col := "#e0405a" if "CULP" in e else ("#ffd75e" if "bsolv" in e else "#f3e2c3")
		events_label.append_text("[color=%s]> %s[/color]\n" % [col, e])
	var txt := ""
	for i in game.move_log.size():
		if i % 2 == 0:
			txt += "%d. " % (i / 2 + 1)
		txt += game.move_log[i] + ("  " if i % 2 == 0 else "\n")
	log_label.text = txt
	undo_btn.disabled = not game.can_undo()
