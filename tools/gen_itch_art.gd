extends Node
## Arte da página do itch.io, desenhada com os sprites do jogo:
##   docs/itch/banner.png  960x320   (480x160 em 2x): logo, o rei no morro, o povo culpado, o Ermo,
##                                   Alvor queimando e o exército de Morvan chegando.
##   docs/itch/fundo.png   1920x1080 (640x360 em 3x): Alvor em ruínas à esquerda, as Terras de Cinza
##                                   à direita; o meio fica escuro (o conteúdo da página cobre).
## Uso (precisa de tela, não roda com --headless; é uma cena para os autoloads do jogo existirem):
##   godot --path . res://tools/gen_itch_art.tscn

const OUT := "res://docs/itch/"


func _ready() -> void:
	await get_tree().process_frame
	await _render(Banner.new(), Vector2i(480, 160), 2, "banner.png")
	await _render(Backdrop.new(), Vector2i(640, 360), 3, "fundo.png")
	get_tree().quit()


func _render(art: Control, size: Vector2i, scale: int, file: String) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	art.size = Vector2(size)
	vp.add_child(art)
	var bg := HalftoneBg.new()   # mesma textura de fundo do jogo, por trás de tudo
	art.add_child(bg)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(size.x * scale, size.y * scale, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	print(OUT + file, " ", img.get_size())
	vp.queue_free()


# ---------------------------------------------------------------- pedaços em comum

class Art extends Control:
	const LOGO := preload("res://assets/sprites/logo.png")
	const PAGE_BG := Color("#1a0d14")   ## cor de fundo da página no itch (as bordas do fundo somem nela)

	func sky(c: Control, cols: Array, h: float, alpha := 0.86) -> void:
		var band := ceilf(h / cols.size())
		for k in cols.size():
			c.draw_rect(Rect2(0, k * band, c.size.x, band + 1), Color(cols[k], alpha))


	func stars(c: Control, n: int, area: Rect2, seed_k := 0.0) -> void:
		for k in n:
			var p := area.position + Vector2(fmod(k * 71.3 + seed_k, area.size.x), fmod(k * 37.7 + seed_k * 3.0, area.size.y))
			c.draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(UI.CREAM, 0.25 + 0.5 * fmod(k * 0.37, 1.0)))


	func moon(c: Control, at: Vector2, r: float, col := Color("#f6d9d2"), halo := Color("#f3c8c8")) -> void:
		for k in 3:
			c.draw_circle(at, r * 1.8 - k * r * 0.33, Color(halo, 0.05 + k * 0.03))
		c.draw_circle(at, r, col)
		c.draw_circle(at + Vector2(r * 0.27, -r * 0.2), r * 0.23, col.darkened(0.06))
		c.draw_circle(at + Vector2(-r * 0.33, r * 0.3), r * 0.13, col.darkened(0.06))


	## Nuvem de culpa grande (o sprite em escala inteira).
	func cloud(c: Control, at: Vector2, s: int, tint := Color(0.75, 0.7, 0.8, 0.55)) -> void:
		c.draw_set_transform(at.round(), 0.0, Vector2(s, s))
		c.draw_texture_rect_region(UI.TEX_ICONS, Rect2(Vector2.ZERO, UI.R_GUILT_CLOUD.size), UI.R_GUILT_CLOUD, tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


	## Peça com o pé em `foot`, em escala inteira s; culpada ganha ficha, nuvem e garoa.
	func piece(c: Control, type: int, color: int, foot: Vector2, s := 1, guilty := false, phase := 0.0,
			tint := Color.WHITE) -> void:
		var tl := (foot - Vector2(16 * s, 30 * s)).round()
		c.draw_set_transform(tl, 0.0, Vector2(s, s))
		if guilty:
			UI.draw_guilt_token(c, Vector2.ZERO)
		UI.draw_piece(c, type, color, Vector2.ZERO, tint == Color.WHITE, UI.GUILT_TINT * tint if guilty else tint)
		if guilty:
			UI.draw_guilt_cloud(c, Vector2.ZERO, 1.3 + phase * 4.0, phase)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


	func fire(c: Control, base: Vector2, w: float, height: float, n: int) -> void:
		for k in n:
			var f := fmod(k * 0.618 + 0.13, 1.0)
			var x := base.x + fmod(k * 37.0, w) - w / 2.0 + sin(f * 6.0 + k) * 2.0
			var y := base.y - f * height
			var col := UI.GOLD.lerp(UI.RED, minf(1.0, f * 1.6))
			if f > 0.6:
				col = col.lerp(Color("#3a1a2a"), (f - 0.6) * 2.5)
			var sz := maxf(1.0, roundf(4.0 - f * 3.0))
			c.draw_rect(Rect2(Vector2(x, y).round(), Vector2(sz, sz)), Color(col, 1.0 - f * 0.5))


	func smoke(c: Control, base: Vector2, n: int, rise: float, col := Color("#24101a")) -> void:
		for k in n:
			var f := float(k) / n
			var p := base + Vector2(sin(f * 5.0 + k) * 4.0 - f * rise * 0.3, -f * rise)
			c.draw_circle(p.round(), 3.0 + f * 9.0, Color(col, 0.6 * (1.0 - f)))


	## Partículas caindo paradas no tempo (garoa ou cinza).
	func fall(c: Control, n: int, area: Rect2, col: Color, sz := Vector2(1, 4), seed_k := 0.0, slant := 0.0) -> void:
		for k in n:
			var p := area.position + Vector2(fmod(k * 53.7 + seed_k * 17.0, area.size.x), fmod(k * 91.3 + seed_k * 29.0, area.size.y))
			c.draw_rect(Rect2(p.round(), sz), col)
			if slant != 0.0:
				c.draw_rect(Rect2((p + Vector2(slant, sz.y)).round(), sz), col)


	func hill(c: Control, center: Vector2, rx: float, ry: float, fill: Color, rim := Color(0, 0, 0, 0)) -> void:
		var pts := PackedVector2Array()
		for k in 25:
			var a := PI + PI * k / 24.0
			pts.append(Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry).round())
		c.draw_colored_polygon(pts, fill)
		if rim.a > 0.0:
			c.draw_polyline(pts.slice(5, 20), rim, 2.0)


	func ermo(c: Control, foot: Vector2, s := 1) -> void:
		var tl := (foot - Vector2(16 * s, 30 * s)).round()
		c.draw_texture_rect_region(MapArt.TEX, Rect2(tl, Vector2(32 * s, 32 * s)), MapArt.R_ERMO, Color(0.8, 0.72, 0.88))
		c.draw_circle(tl + Vector2(23, 3) * s, 3.0 * s, Color("#c9b8ff", 0.45))


# ---------------------------------------------------------------- banner

class Banner extends Art:
	func _draw() -> void:
		var W := size.x
		var H := size.y
		sky(self, [Color("#0e070c"), Color("#150a11"), Color("#1d0c16"), Color("#26101c"), Color("#301422"),
			Color("#3a1a2a")], H)
		stars(self, 40, Rect2(0, 0, W, 100))
		moon(self, Vector2(446, 34), 18)
		cloud(self, Vector2(418, 34), 2, Color(0.7, 0.66, 0.76, 0.7))
		cloud(self, Vector2(8, 10), 3, Color(0.7, 0.66, 0.76, 0.35))
		cloud(self, Vector2(250, 2), 2, Color(0.7, 0.66, 0.76, 0.3))
		# morros ao longe
		draw_colored_polygon(PackedVector2Array([Vector2(0, 118), Vector2(60, 104), Vector2(130, 116),
			Vector2(210, 108), Vector2(300, 118), Vector2(380, 102), Vector2(480, 112), Vector2(480, 160),
			Vector2(0, 160)]), Color("#2b1622"))
		# à esquerda, Alvor queimando
		draw_texture_rect_region(MapArt.TEX, Rect2(Vector2(14, 54), Vector2(68, 68)), MapArt.R_FORTRESS,
			Color(0.42, 0.3, 0.38))
		fire(self, Vector2(48, 112), 50, 26, 26)
		smoke(self, Vector2(52, 66), 8, 60)
		smoke(self, Vector2(30, 74), 6, 40)
		# à direita, o exército de Morvan chegando pelo morro, sob a cinza
		for k in 7:
			var t: int = [RemorseGame.PAWN, RemorseGame.KNIGHT, RemorseGame.PAWN, RemorseGame.ROOK,
				RemorseGame.PAWN, RemorseGame.BISHOP, RemorseGame.PAWN][k]
			piece(self, t, RemorseGame.BLACK, Vector2(352 + k * 17, 114 - (k % 2) * 3), 1, false, 0.0,
				Color(0.62, 0.55, 0.62))
		draw_rect(Rect2(452, 78, 2, 36), Color("#3a2a30"))   # estandarte cinzento
		draw_colored_polygon(PackedVector2Array([Vector2(454, 79), Vector2(470, 84), Vector2(454, 90)]),
			Color("#6a6070"))
		fall(self, 40, Rect2(330, 40, 150, 90), Color("#b8adb4", 0.5), Vector2(1, 1), 2.0)
		# chão perto e o morro do rei
		draw_colored_polygon(PackedVector2Array([Vector2(0, 146), Vector2(120, 140), Vector2(360, 144),
			Vector2(480, 138), Vector2(480, 160), Vector2(0, 160)]), Color("#1e0d16"))
		hill(self, Vector2(240, 164), 74, 34, Color("#3a2030"), Color("#74485a"))
		# o Ermo, na encosta, olhando o rei
		ermo(self, Vector2(192, 141))
		# o rei, sem culpa, ao luar
		draw_circle(Vector2(240, 104), 30, Color(UI.GOLD, 0.08))
		draw_circle(Vector2(240, 104), 20, Color(UI.GOLD, 0.06))
		piece(self, RemorseGame.KING, RemorseGame.WHITE, Vector2(240, 132), 2)
		# o povo, cada um com a sua nuvem
		piece(self, RemorseGame.ROOK, RemorseGame.WHITE, Vector2(150, 160), 2, true, 0.3)
		piece(self, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(98, 158), 2, true, 0.7)
		piece(self, RemorseGame.KNIGHT, RemorseGame.WHITE, Vector2(330, 160), 2, true, 0.5)
		piece(self, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(384, 158), 2, true, 0.1)
		# garoa por cima de tudo
		fall(self, 70, Rect2(0, 0, W, H), Color(UI.GUILT_RAIN, 0.3), Vector2(1, 4))
		# logo e subtítulo
		var lp := Vector2(roundf((W - LOGO.get_width()) / 2.0), 10)
		draw_texture(LOGO, lp + Vector2(2, 3), Color(0, 0, 0, 0.45))
		draw_texture(LOGO, lp)
		UI.outlined(self, Vector2(0, 74), "xadrez com culpa", UI.FS_UI, UI.ROSE_L, W, HORIZONTAL_ALIGNMENT_CENTER, 4)
		# vinheta nas laterais
		for k in 10:
			var a := 0.5 * (1.0 - k / 10.0)
			draw_rect(Rect2(k * 3, 0, 3, H), Color(UI.INK, a))
			draw_rect(Rect2(W - (k + 1) * 3, 0, 3, H), Color(UI.INK, a))


# ---------------------------------------------------------------- fundo da página

class Backdrop extends Art:
	## O conteúdo da página (960 px) cobre o meio da imagem (x 160..480 aqui, em 1x). Em telas de
	## 1366 px sobram só ~200 px de cada lado: o principal fica colado no conteúdo (x 92..160 e
	## 480..548) e o resto aparece nas telas mais largas.
	func _draw() -> void:
		var W := size.x
		var H := size.y
		sky(self, [Color("#0d060b"), Color("#120810"), Color("#170a14"), Color("#1c0c18"), Color("#210e1b"),
			Color("#1f0d19"), Color("#1c0c16"), Color("#1a0d14")], H, 0.9)
		stars(self, 50, Rect2(0, 0, 170, 200))
		stars(self, 30, Rect2(470, 0, 170, 160), 11.0)

		# ---- esquerda: Alvor em ruínas, sob a lua e a chuva da culpa
		moon(self, Vector2(122, 66), 24)
		cloud(self, Vector2(90, 72), 3, Color(0.7, 0.66, 0.76, 0.75))
		cloud(self, Vector2(30, 34), 2, Color(0.7, 0.66, 0.76, 0.4))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 246), Vector2(40, 232), Vector2(96, 240),
			Vector2(150, 220), Vector2(200, 232), Vector2(230, 260), Vector2(230, 360), Vector2(0, 360)]), Color("#2b1622"))
		draw_texture_rect_region(MapArt.TEX, Rect2(Vector2(94, 156), Vector2(68, 68)), MapArt.R_FORTRESS,
			Color(0.42, 0.3, 0.38))
		fire(self, Vector2(128, 216), 54, 30, 30)
		smoke(self, Vector2(134, 168), 9, 80)
		smoke(self, Vector2(110, 180), 7, 60)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 292), Vector2(80, 284), Vector2(170, 290),
			Vector2(230, 300), Vector2(230, 360), Vector2(0, 360)]), Color("#1e0d16"))
		for p in [Vector2(12, 268), Vector2(58, 262)]:   # túmulos de quem caiu
			draw_texture_rect_region(MapArt.TEX, Rect2(p, Vector2(26, 26)), MapArt.building("grave"), Color(0.55, 0.45, 0.52))
		piece(self, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(30, 318), 1, true, 0.2)
		piece(self, RemorseGame.BISHOP, RemorseGame.WHITE, Vector2(70, 326), 1, true, 0.6)
		piece(self, RemorseGame.PAWN, RemorseGame.WHITE, Vector2(106, 314), 1, true, 0.9)
		piece(self, RemorseGame.ROOK, RemorseGame.WHITE, Vector2(144, 324), 1, true, 0.4)
		fall(self, 90, Rect2(0, 0, 200, H), Color(UI.GUILT_RAIN, 0.28), Vector2(1, 4))

		# ---- direita: as Terras de Cinza, a fortaleza de Morvan e o exército dele
		moon(self, Vector2(534, 62), 18, Color("#c9786c"), Color("#e0405a"))
		cloud(self, Vector2(552, 70), 3, Color(0.5, 0.46, 0.5, 0.6))
		cloud(self, Vector2(600, 30), 2, Color(0.5, 0.46, 0.5, 0.4))
		draw_colored_polygon(PackedVector2Array([Vector2(410, 270), Vector2(440, 236), Vector2(500, 214),
			Vector2(560, 224), Vector2(640, 206), Vector2(640, 360), Vector2(410, 360)]), Color("#241a20"))
		draw_texture_rect_region(MapArt.TEX, Rect2(Vector2(480, 148), Vector2(68, 68)), MapArt.R_FORTRESS,
			Color(0.3, 0.27, 0.3))
		fire(self, Vector2(514, 158), 30, 16, 10)
		smoke(self, Vector2(510, 154), 8, 70, Color("#2a2228"))
		for d in [[Vector2(560, 208), 6], [Vector2(612, 198), 6]]:   # árvores secas
			draw_texture_rect_region(MapArt.TEX, Rect2(d[0], Vector2(20, 20)), MapArt.deco(d[1]), Color(0.5, 0.45, 0.5))
		draw_colored_polygon(PackedVector2Array([Vector2(410, 300), Vector2(480, 286), Vector2(560, 280),
			Vector2(640, 286), Vector2(640, 360), Vector2(410, 360)]), Color("#1b1318"))
		var army := [RemorseGame.PAWN, RemorseGame.KNIGHT, RemorseGame.PAWN, RemorseGame.ROOK, RemorseGame.PAWN]
		for k in army.size():
			piece(self, army[k], RemorseGame.BLACK, Vector2(500 + k * 28, 308 + (k % 2) * 6), 1, false, 0.0,
				Color(0.75, 0.7, 0.75))
		for k in 4:
			piece(self, [RemorseGame.PAWN, RemorseGame.BISHOP, RemorseGame.QUEEN, RemorseGame.PAWN][k],
				RemorseGame.BLACK, Vector2(510 + k * 30, 336 + (k % 2) * 4), 1)
		draw_rect(Rect2(620, 258, 2, 40), Color("#3a2a30"))   # estandarte cinzento
		draw_colored_polygon(PackedVector2Array([Vector2(622, 259), Vector2(638, 265), Vector2(622, 272)]),
			Color("#6a6070"))
		fall(self, 110, Rect2(440, 0, 200, H), Color("#b8adb4", 0.45), Vector2(1, 1), 4.0)

		# ---- meio: só garoa fina, bem apagada (a página cobre)
		fall(self, 60, Rect2(170, 0, 300, H), Color(UI.GUILT_RAIN, 0.1), Vector2(1, 3), 7.0)

		# bordas somem na cor da página (telas mais largas e o fim da página)
		for k in 16:
			var a := 1.0 - k / 16.0
			draw_rect(Rect2(k, 0, 1, H), Color(PAGE_BG, a))
			draw_rect(Rect2(W - k - 1, 0, 1, H), Color(PAGE_BG, a))
		for k in 40:
			draw_rect(Rect2(0, H - 40 + k, W, 1), Color(PAGE_BG, k / 40.0))
