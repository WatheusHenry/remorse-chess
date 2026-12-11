@tool
class_name PixelBox
extends StyleBox
## StyleBox pixel art: cantos em degrau, contorno, aro interno, "espessura" (tecla
## física) e sombra dura. Usado em botões, placas e painéis.

@export var fill := Color("#f3e2c3")
@export var outline := Color("#1a0d14")
@export var rim := Color(0, 0, 0, 0)        ## aro interno (moldura de placa)
@export var rim_width := 0
@export var highlight := Color(1, 1, 1, 0)  ## linha de luz no topo da face
@export var depth := 0                      ## espessura sob a face, em px
@export var depth_color := Color("#7a3445")
@export var press := 0                      ## face afundada (botão pressionado)
@export var shadow := 0                     ## sombra dura deslocada para baixo
@export var shadow_color := Color(0.06, 0.02, 0.05, 0.55)
@export var corner := 3


func _draw(ci: RID, rect: Rect2) -> void:
	if shadow > 0:
		_round(ci, Rect2(rect.position + Vector2(0, shadow), rect.size), shadow_color, corner)
	if depth > 0:
		_round(ci, rect, outline, corner)
		_round(ci, rect.grow(-2), depth_color, corner - 1)
	var face := Rect2(rect.position + Vector2(0, press), Vector2(rect.size.x, rect.size.y - depth))
	_round(ci, face, outline, corner)
	var inner := face.grow(-2)
	if rim_width > 0:
		_round(ci, inner, rim, corner - 1)
		inner = inner.grow(-rim_width)
		_round(ci, inner, outline, corner - 1)
		inner = inner.grow(-2)
	_round(ci, inner, fill, maxi(corner - 1, 0))
	if highlight.a > 0.0:
		RenderingServer.canvas_item_add_rect(ci, Rect2(inner.position + Vector2(corner, 1),
			Vector2(inner.size.x - 2 * corner, 2)), highlight)


## Retângulo com cantos em degrau, sem sobreposição (para cores com alfa).
static func _round(ci: RID, r: Rect2, c: Color, k: int) -> void:
	k = clampi(k, 0, int(minf(r.size.x, r.size.y) / 2.0))
	var rs := RenderingServer
	for i in k:
		var inset := k - i
		rs.canvas_item_add_rect(ci, Rect2(r.position.x + inset, r.position.y + i, r.size.x - 2 * inset, 1), c)
		rs.canvas_item_add_rect(ci, Rect2(r.position.x + inset, r.end.y - 1 - i, r.size.x - 2 * inset, 1), c)
	rs.canvas_item_add_rect(ci, Rect2(r.position.x, r.position.y + k, r.size.x, r.size.y - 2 * k), c)


static func make(fill_c: Color, opts := {}) -> PixelBox:
	var b := PixelBox.new()
	b.fill = fill_c
	for k in opts:
		b.set(k, opts[k])
	return b
