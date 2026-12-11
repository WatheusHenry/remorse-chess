class_name UI
extends RefCounted
## Tema, cores e componentes pixel art compartilhados pelas telas.

const C_TEXT := Color("#f3e2c3")
const C_DIM := Color("#b69aa4")
const C_ACCENT := Color("#e0405a")
const C_GOLD := Color("#ffd75e")
const C_PANEL := Color("#1a0d14")
const C_BORDER := Color("#a42a7a")

const FS_BIG := 60
const FS_TITLE := 30
const FS_TEXT := 20
const FS_SMALL := 10

const TEX_PIECES := preload("res://assets/sprites/pieces.png")

static var _font: FontFile
static var _theme: Theme


static func font() -> FontFile:
	if _font == null:
		_font = load("res://assets/fonts/Jersey10-Regular.ttf")
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.hinting = TextServer.HINTING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _font


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FS_TEXT
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("default_color", "RichTextLabel", C_TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color("#2a1420"), "hover": Color("#4a1d38"),
			"pressed": Color("#6e1a52"), "hover_pressed": Color("#7d1f5e"), "disabled": Color("#1d1117"), "focus": Color(0, 0, 0, 0)}[state]
		sb.border_color = C_DIM if state == "disabled" else (C_GOLD if state in ["hover", "pressed", "hover_pressed"] else C_BORDER)
		if state == "focus":
			sb.border_color = C_GOLD
			sb.draw_center = false
		sb.set_border_width_all(2)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		sb.anti_aliasing = false
		t.set_stylebox(state, "Button", sb)
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_GOLD)
	t.set_color("font_pressed_color", "Button", C_GOLD)
	t.set_color("font_disabled_color", "Button", Color("#6b5560"))
	var empty := StyleBoxEmpty.new()
	t.set_stylebox("normal", "RichTextLabel", empty)
	t.set_stylebox("focus", "RichTextLabel", empty)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(C_PANEL, 0.97)
	panel.border_color = C_BORDER
	panel.set_border_width_all(2)
	panel.set_content_margin_all(14)
	panel.anti_aliasing = false
	t.set_stylebox("panel", "PanelContainer", panel)
	_theme = t
	return t


static func button(text: String, cb: Callable, min_width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = min_width
	b.pressed.connect(func(): Sfx.play("ui"))
	b.pressed.connect(cb)
	return b


## Grupo de botões de escolha única. options: textos; on_pick(i) é chamado ao escolher.
static func choice_row(options: Array, selected: int, on_pick: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := button(options[i], on_pick.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(b)
	return hb


static func label(text: String, size := FS_TEXT, color := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Cria uma camada que escurece a tela e centraliza um painel. Retorna o VBox do painel;
## a camada (para remover/esconder) é vbox.get_meta("overlay").
static func overlay(parent: Control, title: String, min_width := 260) -> VBoxContainer:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.01, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size.x = min_width
	center.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	if title != "":
		var t := label(title, FS_TITLE, C_ACCENT)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(t)
	vb.set_meta("overlay", layer)
	return vb


static func draw_piece(ci: CanvasItem, type: int, color: int, pos: Vector2, shadow := true) -> void:
	var region := Rect2((type - 1) * 32, color * 32, 32, 32)
	if shadow:
		ci.draw_texture_rect_region(TEX_PIECES, Rect2(pos + Vector2(2, 2), Vector2(32, 32)), region, Color(0, 0, 0, 0.35))
	ci.draw_texture_rect_region(TEX_PIECES, Rect2(pos, Vector2(32, 32)), region)


static func pixel_frame(ci: CanvasItem, r: Rect2, c: Color, w := 1) -> void:
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), c)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), c)
	ci.draw_rect(Rect2(r.position + Vector2(0, w), Vector2(w, r.size.y - 2 * w)), c)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - w, w), Vector2(w, r.size.y - 2 * w)), c)
