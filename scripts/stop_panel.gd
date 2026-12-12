class_name StopPanel
extends PanelContainer
## A moldura faz parte do lugar. O centro fica livre para os controles da visita.

const WIDTH := 480
# Fundo, acabamento e detalhe claro.
const COLORS := {
	"forge": [Color("#392130"), Color("#ae5033"), Color("#ffb35a")],
	"camp": [Color("#183338"), Color("#357467"), Color("#e6cf81")],
	"oracle": [Color("#31204c"), Color("#724f9b"), Color("#c8b4ff")],
	"dice": [Color("#372130"), Color("#b16c38"), Color("#ffda70")],
	"altar": [Color("#34162c"), Color("#95364e"), Color("#ff7b79")],
	"library": [Color("#172f39"), Color("#3b827e"), Color("#ffd481")],
	"event": [Color("#332139"), Color("#86547a"), Color("#ffd58d")],
	"shop": [Color("#462132"), Color("#ac5838"), Color("#ffbc68")],
	"tavern": [Color("#391d21"), Color("#914331"), Color("#ffbd68")],
	"chapel": [Color("#1e3043"), Color("#397985"), Color("#90e4da")],
	"grave": [Color("#292139"), Color("#746080"), Color("#b4d6ad")],
}

var kind: String
var title: String
var gold := -1
var _time := 0.0


func _init(place: String, heading: String) -> void:
	kind = place
	title = heading
	var colors: Array = COLORS[kind]
	var box := PixelBox.make(colors[0], {"rim": colors[1], "rim_width": 5,
		"corner": 6, "depth": 6, "depth_color": colors[1].darkened(0.45), "shadow": 5})
	box.set_content_margin_all(38)
	box.content_margin_top = 70
	box.content_margin_bottom = 26
	add_theme_stylebox_override("panel", box)
	custom_minimum_size = Vector2(WIDTH, 244)


func _ready() -> void:
	set_process(kind != "shop")


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var accent: Color = COLORS[kind][2]
	var mid := size.x / 2
	# As laterais espelhadas acompanham a altura real do conteúdo.
	for right in [false, true]:
		if right:
			draw_set_transform(Vector2(size.x, 0), 0, Vector2(-1, 1))
		match kind:
			"shop", "tavern", "camp", "forge", "dice": _wood(kind != "shop")
			"oracle", "altar", "library", "event": _arch(accent)
			"chapel": _chapel()
			"grave": _grave()
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if kind == "shop":
		_awning()
	UI.outlined(self, Vector2(0, 39), title, UI.FS_TITLE, UI.CREAM_L, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var offset := ceilf(UI.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_TITLE).x / 2) + 14
	for side in [-1, 1]:
		_diamond(Vector2(mid + side * offset, 30), 3, accent)
	draw_string(UI.font(), Vector2(0, 59), Lore.STOP_TEXT[kind], HORIZONTAL_ALIGNMENT_CENTER, size.x, UI.FS_UI, UI.CREAM_D)
	draw_rect(Rect2(40, 67, size.x - 80, 1), Color(accent, 0.35))
	if gold >= 0:
		var purse := Rect2(size.x - 125, 23, 60, 24)
		PixelBox._round(get_canvas_item(), purse, UI.INK, 4)
		MapArt.draw_icon(self, "gold", purse.position + Vector2(6, 4))
		draw_string(UI.font(), purse.position + Vector2(23, 17), str(gold), HORIZONTAL_ALIGNMENT_CENTER, 32, UI.FS_UI, UI.GOLD)


func _diamond(p: Vector2, radius: int, color: Color) -> void:
	for y in range(-radius, radius + 1):
		var w := radius - absi(y)
		draw_rect(Rect2(p.x - w, p.y + y, w * 2 + 1, 1), color)


func _awning() -> void:
	# Quinze faixas de lona alternadas, com barra recortada.
	for i in 15:
		var x := i * 32
		var fabric := UI.RED if i % 2 == 0 else UI.CREAM
		PixelBox._round(get_canvas_item(), Rect2(x - 2, -5, 36, 26), UI.INK, 6)
		PixelBox._round(get_canvas_item(), Rect2(x, -3, 32, 21), fabric.darkened(0.28), 5)
		PixelBox._round(get_canvas_item(), Rect2(x, -3, 32, 17), fabric, 4)
		draw_rect(Rect2(x + 3, -1, 26, 3), fabric.lightened(0.3))


func _wood(tavern: bool) -> void:
	var timber: Color = COLORS[kind][1]
	var edge: Color = COLORS[kind][2]
	var base := size.y - 18
	draw_rect(Rect2(4, 6, 13, base), timber)
	draw_rect(Rect2(6, 6, 2, base), edge)
	draw_rect(Rect2(15, 6, 3, base), UI.INK)
	draw_rect(Rect2(4, base, size.x / 2 - 4, 10), timber)
	draw_rect(Rect2(4, base, size.x / 2 - 4, 2), edge)
	for y in [23, base - 12]:
		draw_rect(Rect2(2, y, 17, 10), UI.INK)
		draw_rect(Rect2(3, y + 2, 15, 6), UI.WINE)
		draw_rect(Rect2(8, y + 3, 4, 3), edge)
	if not tavern:
		return
	# Viga, mão francesa e lampião a óleo.
	draw_rect(Rect2(4, 3, size.x / 2 - 4, 10), timber)
	draw_rect(Rect2(5, 4, size.x / 2 - 5, 2), edge)
	for i in 10:
		draw_rect(Rect2(16 + i * 3, 40 - i * 3, 5, 4), timber)
	draw_rect(Rect2(39, 12, 3, 20), UI.INK)
	draw_circle(Vector2(40, 42), 18 + sin(_time * 3), Color(edge, 0.09))
	PixelBox._round(get_canvas_item(), Rect2(31, 30, 19, 25), UI.INK, 4)
	draw_rect(Rect2(34, 34, 13, 16), Color("#ea8033"))
	draw_rect(Rect2(36, 35, 9, 13), UI.GOLD)
	draw_rect(Rect2(38, 38, 5, 8), Color(UI.CREAM_L, 0.75 + 0.25 * sin(_time * 5)))
	draw_rect(Rect2(30, 31, 21, 2), edge)


func _chapel() -> void:
	var aqua: Color = COLORS[kind][2]
	var base := size.y - 17
	# Vitrais entre duas colunas de pedra clara.
	draw_rect(Rect2(6, 5, 14, base), Color("#4aa5ac"))
	for x in [5, 19]:
		draw_rect(Rect2(x, 6, 2, base), UI.CREAM)
	for y in range(24, int(base) - 9, 27):
		_diamond(Vector2(13, y), 8, UI.INK)
		_diamond(Vector2(13, y), 6, aqua)
		_diamond(Vector2(13, y), 2, UI.GOLD)
	for y in [6, base - 4]:
		draw_rect(Rect2(2, y, 24, 8), UI.CREAM)
		draw_rect(Rect2(2, y + 5, 24, 3), UI.CREAM_D)
	for i in 8:
		draw_rect(Rect2(21 + i * 4, 34 - i * 4, 6, 3), aqua)
	draw_rect(Rect2(51, 6, size.x / 2 - 51, 2), UI.CREAM)
	_diamond(Vector2(51, 30), 15, Color("#285664"))
	_diamond(Vector2(51, 30), 12, Color(aqua, 0.5 + 0.16 * sin(_time * 2)))
	draw_rect(Rect2(49, 21, 4, 18), UI.GOLD)
	draw_rect(Rect2(44, 26, 14, 4), UI.GOLD)


func _grave() -> void:
	var moss := Color("#659578")
	var base := size.y - 20
	for y in range(8, int(base), 24):
		var h := minf(22, base - y)
		draw_rect(Rect2(4, y, 12, h), Color("#776384"))
		draw_rect(Rect2(4, y, 3, h), Color("#aa9ab5"))
	# Lajes e musgo sobre os cantos do portão.
	for x in range(4, int(size.x / 2), 30):
		draw_rect(Rect2(x, 3, 28, 8), Color("#887594"))
		draw_rect(Rect2(x, base, 28, 10), Color("#645471"))
	for i in 8:
		draw_rect(Rect2(3 + i * 6, 4, 6, 5 + (i * 7) % 13), moss)
		draw_rect(Rect2(4 + i * 6, base - (i * 5) % 8, 6, 7), moss)
	draw_rect(Rect2(3, 4, 47, 3), COLORS[kind][2])
	draw_rect(Rect2(26, base - 18, 8, 17), UI.CREAM_D)
	draw_circle(Vector2(30, base - 23), 11, Color(UI.GOLD, 0.1))
	_diamond(Vector2(30, base - 23 + roundf(sin(_time * 6))), 3, UI.GOLD)


func _arch(accent: Color) -> void:
	for i in 2:
		draw_rect(Rect2(7 + i * 9, 10, 2, size.y - 26), accent.darkened(0.42))
		draw_rect(Rect2(10, 11 + i * 5, 65 - i * 9, 2), accent.darkened(0.42))
	for y in range(26, int(size.y) - 16, 32):
		_diamond(Vector2(12, y), 5, UI.INK)
		_diamond(Vector2(12, y), 3, accent)
	var pulse := 0.15 + 0.07 * sin(_time * 3)
	draw_circle(Vector2(46, 40), 20, Color(accent, pulse))
	if kind == "event":
		_diamond(Vector2(46, 39), 12, UI.INK)
		_diamond(Vector2(46, 39), 9, accent)
		_diamond(Vector2(46, 39), 5, UI.WINE)
	else:
		draw_texture_rect(RoadArt.texture(kind), Rect2(29, 23, 34, 34), false)
