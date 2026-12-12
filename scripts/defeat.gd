class_name Defeat
extends Control
## Uma só despedida para a campanha inteira, inclusive a primeira batalha.

const SCENE := "res://scenes/defeat.tscn"
const MENU := "res://scenes/menu.tscn"
const RETURN_TIME := 15.0

var _time := 0.0
var _shards := 0
var _subtitle := ""
var _stats: Array[String] = []


func _ready() -> void:
	if Run.data.get("outcome") != "loss":
		get_tree().change_scene_to_file.call_deferred(MENU)
		return
	theme = UI.theme()
	Music.play("menu")
	var d: Dictionary = Run.data
	var node := Run.battle_node()
	var enemy := Run.BOSS_NAME if node.get("kind") == "boss" else Run.troop_name(node)
	_subtitle = "Derrota"
	if d.last_report.has("reason"):
		_subtitle += " por " + d.last_report.reason.to_lower()
	if not enemy.is_empty():
		_subtitle += "   /   " + enemy
	var stage: int = d.battle[0] + 1 if not d.battle.is_empty() else d.pos[0] + 2
	var survivors: Array = d.army.filter(func(u): return u.type != RemorseGame.KING)
	_stats = ["%d/%d" % [stage, d.map.size()], str(d.wins), str(survivors.size()), str(d.fallen.size())]
	_shards = d.last_report.get("shards", 0)
	Run.clear()

	var back := UI.button("Voltar ao menu", _return_to_menu, 176)
	back.position = Vector2(232, 288)
	back.size = Vector2(176, 32)
	add_child(back)


func _process(delta: float) -> void:
	_time += delta
	if _time >= RETURN_TIME:
		_return_to_menu()
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
			_return_to_menu()


func _return_to_menu() -> void:
	Fx.change_scene(MENU)


func _draw() -> void:
	if _stats.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	_draw_landscape()
	UI.outlined(self, Vector2(0, 49), "Fim da campanha", 45, UI.CREAM_L, 640, HORIZONTAL_ALIGNMENT_CENTER)
	UI.outlined(self, Vector2(0, 73), _subtitle, UI.FS_UI, UI.GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER, 3)

	# A conversa inteira cabe na tela, sem exigir cliques para avançar.
	for i in Lore.GAME_OVER.size():
		var line: Array = Lore.GAME_OVER[i]
		var speaker: Array = Lore.SPEAKERS[line[0]]
		var y := 181 + i * 21
		draw_string(UI.font(), Vector2(76, y), speaker[0], HORIZONTAL_ALIGNMENT_RIGHT, 146, UI.FS_UI, Color(speaker[1]))
		draw_string(UI.font(), Vector2(236, y), line[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FS_UI, UI.CREAM)
	var labels := ["Etapa", "Vitórias", "Sobreviventes", "Caídos"]
	draw_rect(Rect2(96, 218, 448, 1), UI.WINE)
	for i in _stats.size():
		var x := 96 + 112 * i
		if i > 0:
			draw_rect(Rect2(x, 231, 1, 38), UI.WINE)
		draw_string(UI.font(), Vector2(x, 241), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 112, UI.FS_UI, UI.C_DIM)
		draw_string(UI.font(), Vector2(x, 268), _stats[i], HORIZONTAL_ALIGNMENT_CENTER, 112, UI.FS_TITLE, UI.CREAM_L)
	if _shards > 0:
		UI.outlined(self, Vector2(0, 156), "+%d %s de Memória   /   Total %d" % [
			_shards, "Fragmento" if _shards == 1 else "Fragmentos", Run.memory.shards],
			UI.FS_TEXT, UI.GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)
	var seconds := maxi(0, ceili(RETURN_TIME - _time))
	draw_string(UI.font(), Vector2(0, 340), "Retorno automático em %d s" % seconds,
		HORIZONTAL_ALIGNMENT_CENTER, 640, UI.FS_UI, UI.C_DIM)


## Aurélio tombado na estrada. Ermo observa da outra margem.
func _draw_landscape() -> void:
	for k in 8:
		draw_rect(Rect2(0, k * 20, 640, 20), UI.INK.lerp(UI.ROSE_D, k / 7.0))
	var moon := Vector2(106, 74)
	draw_circle(moon, 50, Color(UI.ROSE_L, 0.10))
	draw_circle(moon, 41, Color(UI.ROSE_L, 0.18))
	draw_circle(moon, 34, Color("#ffceb5"))
	draw_texture_rect_region(MapArt.TEX, Rect2(78, 57, 68, 68), MapArt.R_FORTRESS, Color(0.42, 0.34, 0.45))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 121), Vector2(110, 112), Vector2(265, 143),
		Vector2(473, 117), Vector2(535, 110), Vector2(640, 94), Vector2(640, 160), Vector2(0, 160)]), UI.PLUM)
	var ermo := Vector2(515, 80 + roundf(sin(_time * 1.6)))
	draw_texture_rect_region(MapArt.TEX, Rect2(ermo, MapArt.R_ERMO.size), MapArt.R_ERMO)
	for i in 64:
		var f := fmod(_time * 0.85 + i * 0.137, 1.0)
		var pos := Vector2(fmod(i * 73.7 - f * 12.0 + 640.0, 640.0), f * 152.0)
		draw_rect(Rect2(pos.round(), Vector2(1, 4)), Color(UI.GUILT_RAIN, 0.24))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 128), Vector2(170, 148), Vector2(271, 134),
		Vector2(371, 134), Vector2(505, 149), Vector2(640, 125), Vector2(640, 160), Vector2(0, 160)]), UI.INK)
	draw_rect(Rect2(273, 133, 96, 2), UI.ROSE_D)
	draw_set_transform(Vector2(320, 113), -PI / 2, Vector2(2, 2))
	UI.draw_piece(self, RemorseGame.KING, RemorseGame.WHITE, Vector2(-16, -16), false, UI.GUILT_TINT)
	draw_set_transform_matrix(Transform2D.IDENTITY)
