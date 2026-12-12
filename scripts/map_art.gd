class_name MapArt
extends RefCounted
## Regiões da folha assets/sprites/map.png (gerada por tools/gen_map_art.py).

const TEX := preload("res://assets/sprites/map.png")
const BUILDING := {"battle": 0, "elite": 1, "chapel": 2, "shop": 3, "grave": 4, "tavern": 5}
const ICON := {"gold": 0, "skull": 1, "sword": 2, "guilt": 3}
const RELIC := {"rosario": 0, "agua_benta": 1, "moeda": 2, "estandarte": 3, "mortalha": 4, "ferradura": 5}
const DECO_COUNT := 8   ## árvore, pinheiro, arbusto, pedras, capim, flores, árvore seca, toco
const CHIMNEY := Vector2(36, 7)   ## saída de fumaça no sprite da taverna
const R_FORTRESS := Rect2(0, 52, 68, 68)
const R_CAMP := Rect2(68, 52, 36, 36)
const R_ERMO := Rect2(0, 120, 32, 32)   ## Ermo, o Peão Bruxo (mesmo tamanho das peças)
const MENU_ICON := {"campaign": 0, "play": 1, "help": 2, "settings": 3, "quit": 4}

static var _cache := {}


static func building(kind: String) -> Rect2:
	if kind == "boss":
		return R_FORTRESS
	return Rect2(BUILDING[kind] * 52, 0, 52, 52)


static func icon(name: String) -> Rect2:
	return Rect2(104 + ICON[name] * 16, 52, 16, 16)


static func menu_icon(key: String) -> Rect2:
	return Rect2(32 + MENU_ICON[key] * 16, 120, 16, 16)


static func deco(i: int) -> Rect2:
	return Rect2(104 + i * 20, 72, 20, 20)


static func relic(key: String) -> Rect2:
	return Rect2(104 + RELIC[key] * 20, 92, 20, 20)


static func tex(r: Rect2) -> AtlasTexture:
	if not _cache.has(r):
		var a := AtlasTexture.new()
		a.atlas = TEX
		a.region = r
		_cache[r] = a
	return _cache[r]


## Desenha um ícone 16x16 (ouro, caveira...) com o canto em pos.
static func draw_icon(ci: CanvasItem, name: String, pos: Vector2) -> void:
	ci.draw_texture_rect_region(TEX, Rect2(pos, Vector2(16, 16)), icon(name))


static func draw_smoke(ci: CanvasItem, pos: Vector2, t: float, zoom := 1.0) -> void:
	for k in 3:
		var f := fmod(t * 0.5 + k / 3.0, 1.0)
		var p := pos + (CHIMNEY + Vector2(sin(f * 6.0 + k) * 2.0, -f * 12.0)) * zoom
		ci.draw_circle(p.round(), (1.0 + f * 1.5) * zoom, Color(UI.CREAM_D, (1.0 - f) * 0.6))


static func relic_texture(key: String) -> Texture2D:
	return tex(relic(key)) if RELIC.has(key) else RoadArt.texture(key)
