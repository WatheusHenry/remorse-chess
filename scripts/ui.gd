class_name UI
extends RefCounted
## Tema, paleta e componentes pixel art compartilhados pelas telas.

# paleta
const INK := Color("#1a0d14")
const PLUM := Color("#3a1a2a")
const WINE := Color("#5e2537")
const ROSE_D := Color("#8a3a4c")
const ROSE := Color("#b45a6b")
const ROSE_L := Color("#d98b95")
const CREAM := Color("#f3e2c3")
const CREAM_L := Color("#fff4dc")
const CREAM_D := Color("#d9bf9a")
const MAGENTA := Color("#c23a8f")
const RED := Color("#e0405a")
const GOLD := Color("#ffd75e")

# nomes antigos, usados pelas telas
const C_TEXT := CREAM
const C_DIM := Color("#e8b9b3")
const C_ACCENT := RED
const C_GOLD := GOLD
const C_PANEL := INK
const C_BORDER := ROSE

const FS_BIG := 60
const FS_TITLE := 30
const FS_TEXT := 20
const FS_UI := 15      ## texto de botões, rótulos e painéis (15 = 3 px de tela por pixel da fonte em 1280x720)
const FS_SMALL := 10

const TEX_PIECES := preload("res://assets/sprites/pieces.png")
const TEX_ICONS := preload("res://assets/sprites/icons.png")
const R_SHADOW := Rect2(0, 16, 24, 7)
const R_SPARKLE := Rect2(30, 16, 7, 7)
const R_GUILT_TOKEN := Rect2(0, 32, 30, 12)
const R_GUILT_CLOUD := Rect2(32, 32, 26, 16)
const GUILT_RAIN := Color("#a9b8d0")
const GUILT_TINT := Color(0.8, 0.8, 0.9)   ## peça culpada fica mais fria e apagada

static var _font: FontFile
static var _theme: Theme


static func font() -> FontFile:
	if _font == null:
		_font = load("res://assets/fonts/Jersey10-Regular.ttf")
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.hinting = TextServer.HINTING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _font


static func key_box(state: String) -> PixelBox:
	var fill: Color = {"normal": CREAM, "hover": CREAM_L, "pressed": ROSE, "hover_pressed": ROSE_L,
		"disabled": Color("#b8a294")}[state]
	var pressed := state in ["pressed", "hover_pressed"]
	var b := PixelBox.make(fill, {"depth": 4, "depth_color": WINE if state != "disabled" else Color("#5e4550"),
		"press": 3 if pressed else 0, "highlight": Color(1, 1, 1, 0.55 if not pressed else 0.25),
		"shadow": 2})
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 4 + (3 if pressed else 0)
	b.content_margin_bottom = 8 - (3 if pressed else 0)
	return b


static func panel_box() -> PixelBox:
	var b := PixelBox.make(ROSE_D, {"rim": CREAM, "rim_width": 3, "shadow": 5, "corner": 4,
		"depth": 6, "depth_color": WINE})
	b.set_content_margin_all(16)
	b.content_margin_bottom = 20
	return b


static func plaque_box(fill := CREAM) -> PixelBox:
	var b := PixelBox.make(fill, {"depth": 4, "depth_color": WINE, "shadow": 2,
		"highlight": Color(1, 1, 1, 0.5)})
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 2
	b.content_margin_bottom = 6
	return b


## Altura das maiúsculas da fonte em cada tamanho (para centralizar texto nas placas).
const CAP := {10: 6, 15: 9, 20: 11, 30: 17}


## Linha de base que centraliza o texto na face da placa (a espessura de baixo fica de
## fora), deixando espaço para acentos em cima e para "ç", "g" e parênteses embaixo.
static func plaque_baseline(r: Rect2, size := FS_UI) -> float:
	var face := r.size.y - 4.0
	var cap: int = CAP.get(size, roundi(size * 0.58))
	return r.position.y + floorf((face + cap) / 2.0)


## Placa desenhada à mão (sem nó): caixa + texto centralizado.
static func draw_plaque(ci: CanvasItem, r: Rect2, text: String, size := FS_UI, fill := CREAM,
		color := INK) -> void:
	plaque_box(fill).draw(ci.get_canvas_item(), r)
	ci.draw_string(font(), Vector2(r.position.x, plaque_baseline(r, size)), text, HORIZONTAL_ALIGNMENT_CENTER,
		r.size.x, size, color)


## Largura de placa que cabe o texto com folga dos dois lados.
static func plaque_width(text: String, size := FS_UI, pad := 32.0) -> float:
	return ceilf(font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + pad)


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FS_UI
	t.set_color("font_color", "Label", CREAM)
	t.set_color("default_color", "RichTextLabel", CREAM)
	t.set_font_size("normal_font_size", "RichTextLabel", FS_UI)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "Button", key_box(state))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", CREAM_L)
	t.set_color("font_hover_pressed_color", "Button", CREAM_L)
	t.set_color("font_disabled_color", "Button", Color("#6b5560"))
	var empty := StyleBoxEmpty.new()
	t.set_stylebox("normal", "RichTextLabel", empty)
	t.set_stylebox("focus", "RichTextLabel", empty)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	var tip := PixelBox.make(CREAM, {"shadow": 2})
	tip.set_content_margin_all(6)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", INK)
	_theme = t
	return t


## Botão tecla com "juice": cresce no hover, faz som, afunda ao clicar.
static func button(text: String, cb: Callable, min_width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(min_width, 28)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): Sfx.play("ui"))
	if cb.is_valid():   # o tutorial cria alguns botões sem ação e liga depois
		b.pressed.connect(cb)
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	b.mouse_entered.connect(func():
		if b.disabled:
			return
		Sfx.play("hover")
		var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.12))
	b.mouse_exited.connect(func():
		var tw := b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.1))
	return b


static func label(text: String, size := FS_UI, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Placa creme com texto escuro (títulos).
static func plaque(text: String, size := FS_TEXT, fill := CREAM) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", plaque_box(fill))
	var l := label(text, size, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


## Grupo de botões de escolha única. options: textos; on_pick(i) é chamado ao escolher.
static func choice_row(options: Array, selected: int, on_pick: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := button(options[i], on_pick.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(b)
	return hb


## Escurece a tela e mostra um painel central que "salta" ao abrir. Retorna o VBox do
## painel; a camada (para remover) é vbox.get_meta("overlay").
static func overlay(parent: Control, title: String, min_width := 260, panel: PanelContainer = null) -> VBoxContainer:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.01, 0.03, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.7, 0.15)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var pc := panel if panel != null else PanelContainer.new()
	pc.custom_minimum_size.x = min_width
	center.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)
	if title != "":
		var cc := CenterContainer.new()
		vb.add_child(cc)
		cc.add_child(plaque(title))
	# pop: começa pequeno e cresce com "overshoot"
	pc.scale = Vector2(0.6, 0.6)
	pc.modulate.a = 0.0
	pc.resized.connect(func(): pc.pivot_offset = pc.size / 2.0)
	var tw := pc.create_tween().set_parallel(true)
	tw.tween_property(pc, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pc, "modulate:a", 1.0, 0.12)
	Sfx.play("pop")
	vb.set_meta("overlay", layer)
	return vb


static func draw_piece(ci: CanvasItem, type: int, color: int, pos: Vector2, shadow := true,
		tint := Color.WHITE) -> void:
	var region := Rect2((type - 1) * 32, color * 32, 32, 32)
	if shadow:
		ci.draw_texture_rect_region(TEX_ICONS, Rect2(pos + Vector2(4, 25), R_SHADOW.size), R_SHADOW)
	ci.draw_texture_rect_region(TEX_PIECES, Rect2(pos, Vector2(32, 32)), region, tint)


## Ficha de culpa embaixo da peça (pos = canto da peça 32x32).
static func draw_guilt_token(ci: CanvasItem, pos: Vector2) -> void:
	ci.draw_texture_rect_region(TEX_ICONS, Rect2(pos + Vector2(1, 25), R_GUILT_TOKEN.size), R_GUILT_TOKEN)


## Nuvem carregada sobre a peça culpada, com garoa fina caindo na cabeça dela.
## pos = canto da peça 32x32; t = tempo da animação; phase desencontra as nuvens.
static func draw_guilt_cloud(ci: CanvasItem, pos: Vector2, t: float, phase := 0.0, alpha := 1.0) -> void:
	var cp := (pos + Vector2(3, -13 + sin(t * 1.1 + phase * 7.0) * 1.0)).round()
	for k in 4:
		var f := fmod(t * 0.85 + phase + k * 0.29, 1.0)
		var x := cp.x + 6 + k * 4 + (k % 2)
		var y := cp.y + 14 + f * 15
		ci.draw_rect(Rect2(Vector2(x, y).round(), Vector2(1, 3)), Color(GUILT_RAIN, alpha * 0.8 * (1.0 - f)))
	ci.draw_texture_rect_region(TEX_ICONS, Rect2(cp, R_GUILT_CLOUD.size), R_GUILT_CLOUD, Color(1, 1, 1, alpha))


static func pixel_frame(ci: CanvasItem, r: Rect2, c: Color, w := 1) -> void:
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), c)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), c)
	ci.draw_rect(Rect2(r.position + Vector2(0, w), Vector2(w, r.size.y - 2 * w)), c)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - w, w), Vector2(w, r.size.y - 2 * w)), c)


## Texto com contorno escuro grosso (estilo título de jogo).
static func outlined(ci: CanvasItem, pos: Vector2, text: String, size: int, color: Color,
		width := -1, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 4) -> void:
	var f := font()
	ci.draw_string_outline(f, pos + Vector2(0, 2), text, align, width, size, outline, INK)
	ci.draw_string_outline(f, pos, text, align, width, size, outline, INK)
	ci.draw_string(f, pos, text, align, width, size, color)
