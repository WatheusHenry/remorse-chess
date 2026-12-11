class_name Story
extends Control
## Cena de história (prólogo e epílogo): ilustração animada em cima e o texto
## aparecendo aos poucos embaixo. Clique, Enter ou Espaço avançam; Esc pula.
## Use Story.play(páginas, cena_seguinte). As páginas estão em lore.gd.

const SCENE := "res://scenes/story.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const CPS := 55.0
const ART := Rect2(130, 38, 380, 154)    ## janela da ilustração (corta o topo do céu)
const ART_CUT := 10.0                      ## quanto do topo do desenho fica escondido
const TEXT_BOX := Rect2(64, 206, 512, 116)
const W := 380.0
const H := 164.0                           ## altura do desenho
const SHADE := Color(0.04, 0.01, 0.03, 0.45)

static var pages: Array = []
static var next_scene := MENU_SCENE
static var clear_run := false

var page := 0
var t := 0.0
var shown := 0.0
var _clip: Control
var _art: Control
var _text: RichTextLabel
var _next_btn: Button
var _frame: PixelBox
var _leaving := false


## Toca as páginas e depois vai para `then_scene`. clear = apaga a campanha no fim.
static func play(p_pages: Array, then_scene: String, clear := false) -> void:
	pages = p_pages
	next_scene = then_scene
	clear_run = clear
	Fx.change_scene(SCENE)


func _ready() -> void:
	theme = UI.theme()
	add_child(HalftoneBg.new())
	Music.play("menu")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if pages.is_empty():
		pages = Lore.PROLOGUE
	_frame = PixelBox.make(UI.PLUM, {"rim": UI.CREAM, "rim_width": 2, "shadow": 5, "corner": 4,
		"depth": 6, "depth_color": UI.WINE})
	_clip = Control.new()
	_clip.position = ART.position
	_clip.size = ART.size
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_art = Control.new()
	_art.position = Vector2(0, -ART_CUT)
	_art.size = Vector2(W, H)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	_clip.add_child(_art)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.position = TEXT_BOX.position + Vector2(18, 12)
	_text.size = TEXT_BOX.size - Vector2(36, 20)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override("default_color", UI.CREAM)
	add_child(_text)
	_next_btn = UI.button("Continuar", _advance, 96)
	_next_btn.position = Vector2(TEXT_BOX.end.x - 96, 327)
	add_child(_next_btn)
	var skip := UI.button("Pular", _finish)
	skip.position = Vector2(566, 8)
	add_child(skip)
	_show_page()


func _show_page() -> void:
	var pg: Dictionary = pages[page]
	_text.text = pg.text
	_text.visible_characters = 0
	shown = 0.0
	_next_btn.text = "Continuar" if page < pages.size() - 1 else "Fim"
	_art.modulate.a = 0.0
	_text.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_art, "modulate:a", 1.0, 0.35)
	tw.tween_property(_text, "modulate:a", 1.0, 0.2)


func _complete() -> bool:
	return _text.visible_characters < 0 or _text.visible_characters >= _text.get_total_character_count()


func _advance() -> void:
	if _leaving:
		return
	if not _complete():
		_text.visible_characters = -1
		return
	if page >= pages.size() - 1:
		_finish()
		return
	Sfx.play("select")
	page += 1
	_show_page()


func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	if clear_run:
		Run.clear()
	Fx.change_scene(next_scene)


func _process(delta: float) -> void:
	t += delta
	if not _complete():
		shown += delta * CPS
		_text.visible_characters = int(shown)
	queue_redraw()
	_art.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_advance()
	elif event.keycode == KEY_ESCAPE:
		_finish()


func _draw() -> void:
	var ci := get_canvas_item()
	_frame.draw(ci, ART.grow(6))
	UI.panel_box().draw(ci, TEXT_BOX)
	# título
	var f := UI.font()
	var title: String = pages[page].title
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TEXT).x + 32
	var tr := Rect2(roundf(320 - tw / 2), 3, tw, 26)
	UI.plaque_box().draw(ci, tr)
	draw_string(f, tr.position + Vector2(0, 19), title, HORIZONTAL_ALIGNMENT_CENTER, tw, UI.FS_TEXT, UI.INK)
	# bolinhas das páginas
	var x0 := TEXT_BOX.position.x + 4
	for k in pages.size():
		var c := UI.GOLD if k == page else (UI.CREAM_D if k < page else UI.WINE)
		draw_rect(Rect2(x0 + k * 10, 337, 6, 6), UI.INK)
		draw_rect(Rect2(x0 + k * 10 + 1, 338, 4, 4), c)


# ---------------------------------------------------------------- ilustrações

func _draw_art() -> void:
	var c := _art
	match pages[page].art:
		"reign": _art_reign(c)
		"pride": _art_pride(c)
		"ford": _art_ford(c)
		"ermo": _art_ermo(c)
		"curse": _art_curse(c)
		"fall": _art_fall(c)
		"flight": _art_flight(c)
		"general_down": _art_general_down(c)
		"ashlands": _art_ashlands(c)
		"ermo_watch": _art_ermo_watch(c)
		"survivors": _art_survivors(c)
	UI.pixel_frame(c, Rect2(Vector2(0, ART_CUT), ART.size), UI.INK, 2)


## Céu em faixas (degradê pixelado).
func _sky(c: Control, top: Color, bottom: Color, steps := 7, h := H) -> void:
	for k in steps:
		var y0 := floorf(h * k / steps)
		var y1 := floorf(h * (k + 1) / steps)
		c.draw_rect(Rect2(0, y0, W, y1 - y0), top.lerp(bottom, float(k) / (steps - 1)))


func _ground(c: Control, y: float, col: Color) -> void:
	c.draw_rect(Rect2(0, y, W, H - y), col)
	c.draw_rect(Rect2(0, y, W, 2), col.lightened(0.12))


func _oval(c: Control, center: Vector2, w: float, col: Color, flat := 0.3) -> void:
	c.draw_set_transform(center, 0.0, Vector2(1.0, flat))
	c.draw_circle(Vector2.ZERO, w / 2.0, col)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


## Peça com o pé (centro da base) em `foot`, em escala inteira.
func _piece(c: Control, type: int, color: int, foot: Vector2, s := 1.0, tint := Color.WHITE,
		rot := 0.0, shadow := true, flip := false) -> void:
	if shadow:
		_oval(c, foot + Vector2(0, -1), 24 * s, SHADE)
	var sx := -s if flip else s
	var xf := Transform2D(rot, Vector2(sx, s), 0.0, foot.round())
	c.draw_set_transform_matrix(xf)
	UI.draw_piece(c, type, color, Vector2(-16, -30), false, tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


## Peça culpada: ficha, peça acinzentada e nuvem com garoa, tudo na mesma escala.
func _guilty(c: Control, type: int, foot: Vector2, s: float, phase: float) -> void:
	_oval(c, foot + Vector2(0, -1), 24 * s, SHADE)
	c.draw_set_transform((foot - Vector2(16, 30) * s).round(), 0.0, Vector2(s, s))
	UI.draw_guilt_token(c, Vector2.ZERO)
	UI.draw_piece(c, type, RemorseGame.WHITE, Vector2.ZERO, false, UI.GUILT_TINT)
	UI.draw_guilt_cloud(c, Vector2.ZERO, t, phase)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _ermo(c: Control, foot: Vector2, s: float) -> void:
	var g := 0.5 + 0.5 * sin(t * 2.2)
	for k in 3:
		c.draw_circle(foot + Vector2(0, -15 * s), (12 + k * 7) * s, Color("#c9b8ff", 0.05 + 0.04 * g))
	_oval(c, foot + Vector2(0, -1), 24 * s, SHADE)
	var bob := roundf(sin(t * 1.6) * s)
	c.draw_set_transform((foot - Vector2(16, 30) * s + Vector2(0, bob)).round(), 0.0, Vector2(s, s))
	c.draw_texture_rect_region(MapArt.TEX, Rect2(0, 0, 32, 32), MapArt.R_ERMO)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# faíscas subindo da pedra do cajado
	var orb := foot + Vector2(9, -29) * s + Vector2(0, bob)
	for k in 6:
		var f := fmod(t * 0.6 + k / 6.0, 1.0)
		var p := orb + Vector2(sin(f * 8.0 + k * 1.7) * 3.0 * s, -f * 14.0 * s)
		c.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("#c9b8ff", 1.0 - f))


func _sprite(c: Control, region: Rect2, foot: Vector2, s := 1.0, tint := Color.WHITE) -> void:
	var sz := region.size * s
	c.draw_texture_rect_region(MapArt.TEX, Rect2((foot - Vector2(sz.x / 2.0, sz.y - 4 * s)).round(), sz), region, tint)


func _deco(c: Control, i: int, foot: Vector2, tint := Color.WHITE) -> void:
	var r := MapArt.deco(i)
	c.draw_texture_rect_region(MapArt.TEX, Rect2((foot - Vector2(10, 18)).round(), r.size), r, tint)


## Chamas: quadradinhos subindo e esfriando de dourado para vermelho e fumaça.
func _fire(c: Control, base: Vector2, w: float, height := 22.0, n := 12, speed := 1.2) -> void:
	for k in n:
		var f := fmod(t * speed + k * 0.618, 1.0)
		var x := base.x + fmod(k * 37.0, w) - w / 2.0 + sin(f * 6.0 + k) * 2.0
		var y := base.y - f * height
		var col := UI.GOLD.lerp(UI.RED, minf(1.0, f * 1.6))
		if f > 0.6:
			col = col.lerp(Color("#3a1a2a"), (f - 0.6) * 2.5)
		var sz := maxf(1.0, roundf(4.0 - f * 3.0))
		c.draw_rect(Rect2(Vector2(x, y).round(), Vector2(sz, sz)), Color(col, 1.0 - f * 0.5))


## Partículas caindo (cinza, confete, garoa).
func _fall(c: Control, n: int, col: Color, speed := 0.12, sz := Vector2(1, 1), sway := 6.0, seed_k := 0.0) -> void:
	for k in n:
		var x0 := fmod(k * 53.7 + seed_k * 17.0, W)
		var f := fmod(t * speed + k * 0.137 + seed_k, 1.0)
		var p := Vector2(x0 + sin(f * 7.0 + k) * sway, f * (H + 10) - 6)
		c.draw_rect(Rect2(p.round(), sz), col)


func _stars(c: Control, n: int, h: float) -> void:
	for k in n:
		var p := Vector2(fmod(k * 71.3, W - 8) + 4, fmod(k * 29.9, h))
		c.draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(UI.CREAM, 0.3 + 0.4 * (0.5 + 0.5 * sin(t * 2.0 + k))))


# --- prólogo

func _art_reign(c: Control) -> void:
	_sky(c, Color("#5e2537"), Color("#e8a7a6"))
	c.draw_circle(Vector2(290, 46), 22, Color(UI.GOLD, 0.25))
	c.draw_circle(Vector2(290, 46), 15, Color("#ffe9a8"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 112), Vector2(70, 96), Vector2(150, 108),
		Vector2(260, 92), Vector2(380, 106), Vector2(380, 120), Vector2(0, 120)]), Color("#b45a6b"))
	_sprite(c, MapArt.R_FORTRESS, Vector2(190, 118), 1.0)
	_ground(c, 118, Color("#8a4a5c"))
	c.draw_circle(Vector2(190, 122), 34 + 3 * sin(t * 2.0), Color(UI.GOLD, 0.16))
	_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(190, 156), 2.0)
	var xs := [34, 66, 98, 282, 314, 346]
	for k in xs.size():
		var hop := roundf(absf(sin(t * 4.0 + k * 1.3)) * 7.0)
		_oval(c, Vector2(xs[k], 151), 22, SHADE)
		_piece(c, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(xs[k], 152 - hop), 1.0, Color.WHITE, 0.0, false)
	_fall(c, 22, UI.GOLD, 0.16, Vector2(2, 2), 8.0)
	_fall(c, 16, UI.CREAM_L, 0.13, Vector2(2, 1), 10.0, 0.5)


func _art_pride(c: Control) -> void:
	_sky(c, Color("#1e0f18"), Color("#8a3a4c"))
	# aldeias queimando no horizonte
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 104), Vector2(60, 94), Vector2(130, 102),
		Vector2(230, 90), Vector2(380, 100), Vector2(380, 116), Vector2(0, 116)]), Color("#3a1a2a"))
	for hx in [40.0, 300.0, 352.0]:
		_sprite(c, MapArt.building("tavern"), Vector2(hx, 106), 0.5, Color(0.3, 0.18, 0.24))
		c.draw_circle(Vector2(hx, 94), 18, Color(UI.RED, 0.12 + 0.05 * sin(t * 5.0 + hx)))
		_fire(c, Vector2(hx, 100), 22, 26, 12)
	_ground(c, 114, Color("#4d2b3c"))
	# pedestal alto com o rei
	c.draw_rect(Rect2(160, 84, 60, 72), UI.INK)
	c.draw_rect(Rect2(162, 86, 56, 70), Color("#8e7a84"))
	c.draw_rect(Rect2(162, 86, 56, 4), Color("#b9a6ae"))
	c.draw_rect(Rect2(150, 148, 80, 10), UI.INK)
	c.draw_rect(Rect2(152, 150, 76, 6), Color("#6e5a66"))
	for y in [100, 116, 132]:
		c.draw_rect(Rect2(164, y, 52, 1), Color("#6e5a66"))
	c.draw_circle(Vector2(190, 66), 26, Color(UI.GOLD, 0.12))
	_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(190, 88), 2.0, Color.WHITE, 0.0, false)
	# soldados curvados lá embaixo
	var xs := [44, 76, 108, 272, 304]
	for k in xs.size():
		var bow := 0.5 + 0.5 * sin(t * 1.5 + k * 0.4)
		var xf := Transform2D(0.0, Vector2(1.0 + 0.06 * bow, 1.0 - 0.14 * bow), 0.0, Vector2(xs[k], 156))
		_oval(c, Vector2(xs[k], 155), 22, SHADE)
		c.draw_set_transform_matrix(xf)
		UI.draw_piece(c, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(-16, -30), false)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# o Abade, afastado
	_piece(c, RemorseGame.BISHOP, RemorseGame.WHITE, Vector2(348, 156), 1.0, Color(0.9, 0.88, 0.95), 0.0, true, true)


func _art_ford(c: Control) -> void:
	_sky(c, Color("#2b1622"), Color("#7a5866"), 6, 80)
	c.draw_rect(Rect2(0, 68, W, 38), Color("#4a2a38"))
	c.draw_rect(Rect2(0, 68, W, 2), Color("#5e3a48"))
	_deco(c, 6, Vector2(20, 80), Color(0.8, 0.7, 0.75))
	_deco(c, 6, Vector2(360, 78), Color(0.8, 0.7, 0.75))
	# o inimigo chegando pela outra margem
	var enemy := [RemorseGame.PAWN, RemorseGame.KNIGHT, RemorseGame.PAWN, RemorseGame.PAWN,
		RemorseGame.KNIGHT, RemorseGame.PAWN, RemorseGame.PAWN]
	for k in enemy.size():
		var bob := roundf(absf(sin(t * 3.0 + k)) * 2.0)
		_piece(c, enemy[k], RemorseGame.BLACK, Vector2(60 + k * 40, 100 - bob))
	# o rio e os peões dentro dele
	c.draw_rect(Rect2(0, 104, W, 36), Color("#4f7fae"))
	c.draw_rect(Rect2(0, 104, W, 3), Color("#7fb6e0"))
	for k in 6:
		var pawn_x := 90.0 + k * 40.0
		var wob := roundf(sin(t * 2.0 + k * 1.1) * 1.0)
		_piece(c, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(pawn_x, 134 + wob), 1.0, Color.WHITE, 0.0, false)
	c.draw_rect(Rect2(0, 126, W, 14), Color("#4f7fae", 0.85))
	for k in 14:
		var rx := fmod(k * 41.0 + t * 18.0, W + 20) - 10
		c.draw_rect(Rect2(Vector2(rx, 112 + (k % 4) * 7).round(), Vector2(8, 1)), Color("#a9d2f0", 0.7))
	# a margem de cá: o rei indo embora com os nobres
	c.draw_rect(Rect2(0, 140, W, 24), Color("#5e3a48"))
	c.draw_rect(Rect2(0, 140, W, 2), Color("#7a4a5c"))
	var nobles := [RemorseGame.ROOK, RemorseGame.KNIGHT, RemorseGame.KING]
	for k in nobles.size():
		var bob := roundf(absf(sin(t * 6.0 + k * 1.4)) * 2.0)
		_piece(c, nobles[k], RemorseGame.WHITE, Vector2(282 + k * 34, 166 - bob))


func _art_ermo(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, W, H), Color("#2b1622"))
	for y in range(0, 116, 12):   # tijolos
		var off := 0 if (y / 12) % 2 == 0 else 14
		for x in range(-14 + off, int(W), 28):
			c.draw_rect(Rect2(x, y, 27, 11), Color("#331a28"))
	# chão de tabuleiro
	for k in 24:
		for r in 3:
			var col := Color("#5e3a48") if (k + r) % 2 == 0 else Color("#3a1a2a")
			c.draw_rect(Rect2(k * 16, 116 + r * 16, 16, 16), col)
	for px in [26.0, 354.0]:
		c.draw_rect(Rect2(px - 12, 0, 24, 118), UI.INK)
		c.draw_rect(Rect2(px - 10, 0, 20, 118), Color("#4a2a38"))
		c.draw_rect(Rect2(px - 10, 0, 4, 118), Color("#5e3a48"))
	# trono
	c.draw_rect(Rect2(266, 56, 52, 92), UI.INK)
	c.draw_rect(Rect2(268, 58, 48, 88), Color("#d99a2b"))
	c.draw_rect(Rect2(274, 64, 36, 60), Color("#a42a44"))
	c.draw_rect(Rect2(262, 120, 60, 30), UI.INK)
	c.draw_rect(Rect2(264, 122, 56, 26), Color("#a42a44"))
	_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(292, 142), 2.0, Color.WHITE, 0.0, false)
	# nuvens de culpa se juntando no teto
	for k in 3:
		var cp := Vector2(150 + k * 70 + sin(t * 0.5 + k) * 6.0, 8 + k % 2 * 6)
		c.draw_set_transform(cp.round(), 0.0, Vector2(2, 2))
		UI.draw_guilt_cloud(c, Vector2.ZERO, t, k * 0.3, 0.9)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	_ermo(c, Vector2(120, 158), 3.0)
	for k in 10:   # redemoinho em volta do Ermo
		var a := t * 1.4 + k * TAU / 10.0
		var p := Vector2(120, 112) + Vector2(cos(a) * 52.0, sin(a) * 18.0)
		c.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("#c9b8ff", 0.35 + 0.35 * sin(a * 2.0)))


func _art_curse(c: Control) -> void:
	_sky(c, Color("#16121c"), Color("#4a4252"))
	_ground(c, 122, Color("#3a2c38"))
	_fall(c, 46, Color(UI.GUILT_RAIN, 0.55), 0.5, Vector2(1, 4), 0.0)
	var row := [[RemorseGame.PAWN, 40.0], [RemorseGame.KNIGHT, 104.0], [RemorseGame.ROOK, 276.0],
		[RemorseGame.PAWN, 340.0]]
	for k in row.size():
		_guilty(c, row[k][0], Vector2(row[k][1], 156), 2.0, k * 0.37)
	c.draw_circle(Vector2(190, 120), 30 + 2 * sin(t * 2.0), Color(UI.GOLD, 0.14))
	_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(190, 156), 2.0)


func _art_fall(c: Control) -> void:
	_sky(c, Color("#120910"), Color("#8a3444"))
	_stars(c, 14, 50)
	# Alvor pegando fogo
	c.draw_circle(Vector2(318, 78), 52, Color(UI.RED, 0.14 + 0.05 * sin(t * 4.0)))
	_sprite(c, MapArt.R_FORTRESS, Vector2(318, 116), 1.0, Color(0.5, 0.4, 0.46))
	for fx in [292.0, 318.0, 344.0]:
		_fire(c, Vector2(fx, 70 + absf(fx - 318) * 0.6), 18, 30, 10, 1.4)
	_ground(c, 114, Color("#3a1a2a"))
	# o exército de cinza marchando
	for k in 8:
		var bob := roundf(absf(sin(t * 5.0 + k * 0.9)) * 2.0)
		var tp := RemorseGame.KNIGHT if k % 3 == 1 else RemorseGame.PAWN
		_piece(c, tp, RemorseGame.BLACK, Vector2(14 + k * 30, 128 - bob), 1.0, Color(0.85, 0.8, 0.9))
	# Morvan na frente, com cinzas caindo e o General ao lado
	c.draw_circle(Vector2(112, 118), 46, Color("#d98b95", 0.16 + 0.05 * sin(t * 2.0)))
	_piece(c, RemorseGame.KNIGHT, RemorseGame.BLACK, Vector2(214, 160), 2.0, Color(0.78, 0.76, 0.86))
	_piece(c, RemorseGame.KING, RemorseGame.BLACK, Vector2(112, 162), 3.0)
	_fall(c, 40, Color("#b9a6ae", 0.8), 0.08, Vector2(1, 1), 10.0)


func _art_flight(c: Control) -> void:
	_sky(c, Color("#1e0f18"), Color("#c2707e"))
	c.draw_circle(Vector2(300, 100), 40, Color(UI.GOLD, 0.12))
	# o castelo longe, ainda fumegando
	_sprite(c, MapArt.R_FORTRESS, Vector2(46, 98), 0.5, Color(0.35, 0.25, 0.32))
	for k in 6:
		var f := fmod(t * 0.3 + k / 6.0, 1.0)
		c.draw_circle(Vector2(46 + sin(f * 5.0 + k) * 4.0 + f * 14.0, 74 - f * 50.0).round(), 3.0 + f * 6.0,
			Color("#2b1622", 0.5 * (1.0 - f)))
	_ground(c, 96, Color("#4d2b3c"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(60, 96), Vector2(110, 96), Vector2(380, 150),
		Vector2(380, 164), Vector2(300, 164)]), Color("#6a3d4f"))
	_deco(c, 6, Vector2(150, 108))
	_deco(c, 7, Vector2(26, 140))
	_deco(c, 6, Vector2(352, 118))
	_deco(c, 3, Vector2(60, 156))
	var group := [RemorseGame.PAWN, RemorseGame.PAWN, RemorseGame.ROOK, RemorseGame.KNIGHT, RemorseGame.BISHOP,
		RemorseGame.KING, RemorseGame.PAWN]
	for k in group.size():
		var f := float(k) / (group.size() - 1)
		var foot := Vector2(110, 112).lerp(Vector2(318, 150), f)
		var bob := roundf(absf(sin(t * 5.0 + k * 1.2)) * 2.0)
		_piece(c, group[k], RemorseGame.WHITE, foot - Vector2(0, bob))


# --- epílogo do Ato I

func _art_general_down(c: Control) -> void:
	_sky(c, Color("#211b27"), Color("#6a5f70"))
	_ground(c, 118, Color("#3a3040"))
	# estandarte rasgado
	c.draw_rect(Rect2(62, 52, 2, 72), UI.INK)
	c.draw_colored_polygon(PackedVector2Array([Vector2(64, 54), Vector2(92, 58 + sin(t * 3.0) * 2.0),
		Vector2(80, 66), Vector2(90, 76 + sin(t * 3.0 + 1.0) * 2.0), Vector2(64, 72)]), Color("#6a3040"))
	_piece(c, RemorseGame.KNIGHT, RemorseGame.BLACK, Vector2(150, 160), 2.0, Color(0.78, 0.76, 0.86), 0.42)
	_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(258, 156), 2.0)
	_fall(c, 44, Color("#b9a6ae", 0.75), 0.07, Vector2(1, 1), 10.0)


func _art_ashlands(c: Control) -> void:
	_sky(c, Color("#2c2732"), Color("#8a8090"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 98), Vector2(90, 88), Vector2(200, 96),
		Vector2(300, 84), Vector2(380, 94), Vector2(380, 110), Vector2(0, 110)]), Color("#5a5262"))
	_ground(c, 108, Color("#4a4450"))
	# rio sem cor e a ponte
	c.draw_rect(Rect2(0, 128, W, 14), Color("#5a6a80"))
	c.draw_rect(Rect2(0, 128, W, 2), Color("#7a8aa0"))
	c.draw_rect(Rect2(150, 124, 60, 6), UI.INK)
	c.draw_rect(Rect2(152, 125, 56, 4), Color("#5a4a44"))
	# moinho queimado
	_sprite(c, MapArt.building("tavern"), Vector2(312, 116), 1.0, Color(0.36, 0.33, 0.4))
	for k in 4:
		var f := fmod(t * 0.35 + k / 4.0, 1.0)
		c.draw_circle(Vector2(326 + f * 10.0, 78 - f * 40.0).round(), 2.0 + f * 5.0, Color("#3a3440", 0.6 * (1.0 - f)))
	var gray := Color(0.6, 0.58, 0.65)
	_deco(c, 6, Vector2(40, 116), gray)
	_deco(c, 7, Vector2(96, 120), gray)
	_deco(c, 6, Vector2(236, 112), gray)
	_deco(c, 7, Vector2(358, 150), gray)
	var group := [RemorseGame.BISHOP, RemorseGame.KING]
	for k in group.size():
		_piece(c, group[k], RemorseGame.WHITE, Vector2(70 + k * 34, 160))
	_fall(c, 50, Color("#d8ccd0", 0.7), 0.06, Vector2(1, 1), 12.0)


func _art_ermo_watch(c: Control) -> void:
	_sky(c, Color("#0e0a14"), Color("#2a2034"))
	_stars(c, 14, 60)
	_ground(c, 120, Color("#1e1626"))
	_ermo(c, Vector2(130, 158), 3.0)
	# o rei, pequeno, longe; uma nuvem tenta se formar sobre ele
	_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(298, 146))
	var a := 0.25 + 0.25 * sin(t * 1.3)
	UI.draw_guilt_cloud(c, Vector2(282, 116), t, 0.0, a)
	_fall(c, 24, Color("#c9b8ff", 0.4), 0.05, Vector2(1, 1), 14.0)


func _art_survivors(c: Control) -> void:
	_sky(c, Color("#1e0f18"), Color("#8a3a4c"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, 96), Vector2(120, 80), Vector2(260, 90),
		Vector2(380, 84), Vector2(380, 120), Vector2(0, 120)]), Color("#3a1a2a"))
	# uma cruz para cada um que ficou pelo caminho
	var fallen: int = Run.data.get("fallen", []).size() if Run.active() else 0
	for k in mini(fallen, 14):
		var p := Vector2(30 + k * 24 + (k % 2) * 6, 88 + (k % 3) * 4 - (8 if k > 5 and k < 10 else 0))
		c.draw_rect(Rect2(p + Vector2(-1, -1), Vector2(4, 12)), UI.INK)
		c.draw_rect(Rect2(p + Vector2(-4, 2), Vector2(10, 4)), UI.INK)
		c.draw_rect(Rect2(p, Vector2(2, 10)), Color("#b9a6ae"))
		c.draw_rect(Rect2(p + Vector2(-3, 3), Vector2(8, 2)), Color("#b9a6ae"))
	_ground(c, 118, Color("#4d2b3c"))
	var army: Array = Run.data.get("army", []) if Run.active() else []
	if army.is_empty():
		_piece(c, RemorseGame.KING, RemorseGame.WHITE, Vector2(190, 156), 2.0)
		return
	var gap := minf(40.0, 340.0 / maxf(1.0, army.size() - 1))
	var x0 := 190.0 - gap * (army.size() - 1) / 2.0
	for k in army.size():
		var u: Dictionary = army[k]
		var foot := Vector2(x0 + k * gap, 152 + (k % 2) * 6)
		if u.guilty:
			_guilty(c, u.type, foot, 1.0, k * 0.3)
		else:
			_piece(c, u.type, RemorseGame.WHITE, foot)
