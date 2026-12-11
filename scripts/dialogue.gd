class_name Dialogue
extends Control
## Caixa de fala com retrato, por cima da tela. As letras aparecem aos poucos;
## clique, Enter ou Espaço completam a fala ou passam para a próxima; Esc pula tudo.
## Falas: [[quem, texto], ...], com quem = chave de Lore.SPEAKERS.

const CPS := 48.0                          ## letras por segundo
const BOX := Rect2(58, 254, 524, 92)
const PORTRAIT := Rect2(68, 222, 92, 112)
const TEXT_POS := Vector2(174, 276)
const TEXT_W := 392.0

var lines: Array = []
var on_done: Callable
var idx := 0
var shown := 0.0
var t := 0.0
var talk := 0.0        ## tempo desde o começo da fala (retrato pula enquanto fala)
var _text: RichTextLabel
var _box: PixelBox
var _frame: PixelBox
var _done := false


static func open(parent: Control, p_lines: Array, p_on_done: Callable) -> Dialogue:
	var d := Dialogue.new()
	d.lines = p_lines
	d.on_done = p_on_done
	parent.add_child(d)
	return d


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.theme()
	_box = UI.panel_box()
	_frame = PixelBox.make(UI.PLUM, {"rim": UI.CREAM, "rim_width": 2, "shadow": 4, "corner": 4,
		"depth": 5, "depth_color": UI.WINE})
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.position = TEXT_POS
	_text.size = Vector2(TEXT_W, 64)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override("default_color", UI.CREAM)
	add_child(_text)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
	Sfx.play("pop")
	_show_line()


func _show_line() -> void:
	_text.text = lines[idx][1]
	_text.visible_characters = 0
	shown = 0.0
	talk = 0.0


func _complete() -> bool:
	return _text.visible_characters < 0 or _text.visible_characters >= _text.get_total_character_count()


func _advance() -> void:
	if _done:
		return
	if not _complete():
		_text.visible_characters = -1
		return
	Sfx.play("select")
	idx += 1
	if idx >= lines.size():
		_finish()
	else:
		_show_line()


func _finish() -> void:
	if _done:
		return
	_done = true
	queue_free()
	if on_done.is_valid():
		on_done.call()


func _process(delta: float) -> void:
	t += delta
	talk += delta
	if not _complete():
		shown += delta * CPS
		_text.visible_characters = int(shown)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_advance()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.01, 0.03, 0.45))
	var ci := get_canvas_item()
	_box.draw(ci, BOX)
	var who: String = lines[idx][0]
	var sp: Array = Lore.SPEAKERS[who]

	# retrato: moldura escura com a peça em 2x, pulando de leve enquanto fala
	_frame.draw(ci, PORTRAIT)
	var inner := PORTRAIT.grow(-6)
	inner.size.y -= 5
	draw_rect(inner, Color("#241a30") if who == "ermo" else Color("#2b1622"))
	draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 18), Vector2(inner.size.x, 18)), UI.WINE)
	var bob := 0.0
	if not _complete():
		bob = -roundf(absf(sin(talk * 12.0)) * 2.0)
	var foot := Vector2(inner.get_center().x, inner.end.y - 6)
	draw_set_transform(foot, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 26, Color(0.04, 0.01, 0.03, 0.5))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if who == "ermo":
		var g := 0.5 + 0.5 * sin(t * 2.2)
		draw_circle(foot + Vector2(0, -32), 30, Color("#c9b8ff", 0.06 + 0.06 * g))
		draw_circle(foot + Vector2(0, -32), 20, Color("#c9b8ff", 0.06 + 0.06 * g))
	var pos := (foot + Vector2(-32, -64 + bob)).round()
	draw_set_transform(pos, 0.0, Vector2(2, 2))
	if sp[2] == 0:
		draw_texture_rect_region(MapArt.TEX, Rect2(Vector2.ZERO, Vector2(32, 32)), MapArt.R_ERMO)
	else:
		UI.draw_piece(self, sp[2], sp[3], Vector2.ZERO, false, sp[4])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if who == "ermo":   # brilho da pedra do cajado
		var orb := pos + Vector2(50, 8)
		for k in 4:
			var f := fmod(t * 0.7 + k * 0.25, 1.0)
			var p := orb + Vector2(sin(f * 9.0 + k * 2.0) * 6.0, -f * 22.0)
			draw_rect(Rect2(p.round(), Vector2(2, 2)), Color("#c9b8ff", 1.0 - f))

	# placa com o nome
	var f := UI.font()
	var nw := f.get_string_size(sp[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI).x + 28
	var np := Rect2(TEXT_POS + Vector2(-6, -30), Vector2(nw, 24))
	UI.plaque_box(Color(sp[1])).draw(ci, np)
	draw_string(f, np.position + Vector2(0, 16), sp[0], HORIZONTAL_ALIGNMENT_CENTER, nw, UI.FS_UI, UI.INK)

	# setinha piscando quando a fala terminou
	if _complete() and fmod(t, 0.8) < 0.55:
		var a := Vector2(BOX.end.x - 22, BOX.end.y - 24)
		for k in 4:
			draw_rect(Rect2(a + Vector2(k, k), Vector2(7 - 2 * k, 1)), UI.GOLD)
	var hint := "%d/%d" % [idx + 1, lines.size()]
	draw_string(f, Vector2(BOX.end.x - 64, BOX.end.y - 16), hint, HORIZONTAL_ALIGNMENT_RIGHT, 32, UI.FS_SMALL, UI.C_DIM)
