class_name HoldReset
extends Control
## Segurar R reinicia (a run na campanha, a partida no modo livre). Uma placa no meio
## da tela enche enquanto a tecla está apertada; soltar antes do fim cancela.

signal triggered

const HOLD_TIME := 0.8     ## segundos segurando até reiniciar
const FADE_TIME := 0.25    ## a placa esvazia nesse tempo quando a tecla é solta
const KEY := KEY_R
const HEIGHT := 34.0
const MIN_WIDTH := 200.0

var text := ""
var allowed := Callable()   ## -> bool; quando falso, a tecla é ignorada

var _holding := false
var _fired := false         ## já reiniciou; espera soltar antes de valer de novo
var _progress := 0.0
var _last_usec := 0


func _init(label := "") -> void:
	text = label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	_last_usec = Time.get_ticks_usec()


func progress() -> float:
	return _progress


func holding() -> bool:
	return _holding


func _can_hold() -> bool:
	return not allowed.is_valid() or allowed.call()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or event.keycode != KEY:
		return
	if event.pressed:
		if not event.echo and not _fired and _can_hold():
			_holding = true
			Sfx.play("select")
		get_viewport().set_input_as_handled()
	else:
		_release()


func _release() -> void:
	_holding = false
	_fired = false


func _process(_delta: float) -> void:
	# tempo real: o hitstop baixa o Engine.time_scale e não pode atrasar o reinício
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_usec) / 1000000.0, 0.1)
	_last_usec = now
	if _holding and (not Input.is_key_pressed(KEY) or not _can_hold()):
		_holding = false
	var before := _progress
	if _holding:
		_progress = minf(_progress + dt / HOLD_TIME, 1.0)
		if _progress >= 1.0:
			_holding = false
			_fired = true
			_progress = 0.0
			triggered.emit()
	else:
		_progress = maxf(_progress - dt / FADE_TIME, 0.0)
	if _progress != before:
		queue_redraw()


func _draw() -> void:
	if _progress <= 0.0:
		return
	var w := maxf(UI.plaque_width(text, UI.FS_TEXT, 48.0), MIN_WIDTH)
	var r := Rect2(((size - Vector2(w, HEIGHT)) / 2.0).round(), Vector2(w, HEIGHT))
	UI.plaque_box().draw(get_canvas_item(), r)
	# a face da placa (sem a espessura de baixo) enche da esquerda para a direita
	var face := Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, r.size.y - 8))
	draw_rect(Rect2(face.position, Vector2(floorf(face.size.x * _progress), face.size.y)), UI.RED)
	draw_string(UI.font(), Vector2(r.position.x, UI.plaque_baseline(r, UI.FS_TEXT)), text,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, UI.FS_TEXT, UI.INK)
