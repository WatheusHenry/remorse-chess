class_name ImpactFrames
extends Control
## Quadros de impacto (estilo luta/anime) no instante em que uma peça acerta a outra.
## Vive dentro do autoload Fx, por baixo do filtro CRT. Chame com Fx.impact(...).
##
## Sequência (tempo real, ignora o Engine.time_scale do hitstop):
##   quadros estilizados: "dark" (cena em tinta, silhuetas em creme) e "light" (negativo em creme,
##   silhuetas em tinta), com a vítima sempre em vermelho e o ponto de contato marcado;
##   depois o retorno: onda de choque, aberração cromática e um clarão curto sumindo.
## O jogo congela (hitstop) só durante os quadros estilizados: Fx.freeze_time(tier).

enum Tier { CAPTURE, CHECK, MATE }

## Quadros de cada nível. Cada um dura pelo menos um quadro desenhado, mesmo a 30 fps.
const SEQUENCES := {
	Tier.CAPTURE: [["dark", 0.05], ["light", 0.04]],
	Tier.CHECK: [["dark", 0.05], ["light", 0.05]],
	Tier.MATE: [["dark", 0.06], ["light", 0.05], ["dark", 0.05]],
}
const RECOVER := {Tier.CAPTURE: 0.16, Tier.CHECK: 0.18, Tier.MATE: 0.26}
const POWER := {Tier.CAPTURE: 1.0, Tier.CHECK: 1.25, Tier.MATE: 1.6}
const MODE := {"dark": 1, "light": 2, "recover": 3}

var _screen: ColorRect
var _figures: Control
var _frames: Array = []     ## [[modo, duração], ...] da sequência em andamento
var _index := -1            ## quadro atual; -1 = parado
var _frame_start := 0
var _drawn := 0             ## quantas vezes o quadro atual já foi para a tela
var _recover := 0.0
var _at := Vector2.ZERO
var _tier: int = Tier.CAPTURE
var _subjects: Array = []   ## {type, color, pos, victim}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen = ColorRect.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/impact.gdshader")
	m.set_shader_parameter("ink", UI.INK)
	m.set_shader_parameter("shade", UI.WINE)
	m.set_shader_parameter("paper", UI.CREAM)
	m.set_shader_parameter("paper_d", UI.CREAM_D)
	m.set_shader_parameter("flash", UI.CREAM_L)
	_screen.material = m
	add_child(_screen)
	_figures = Control.new()
	_figures.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_figures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/silhouette.gdshader")
	_figures.material = sm
	_figures.draw.connect(_draw_figures)
	add_child(_figures)
	_stop()
	_warm_up()


## Desenha os dois shaders uma vez, invisíveis, para o primeiro impacto da sessão não
## engasgar compilando (principalmente na versão web).
func _warm_up() -> void:
	visible = true
	_figures.visible = true
	_frames = [["warm", 0.0]]
	_index = 0
	_figures.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	if _frames.size() == 1 and _frames[0][0] == "warm":
		_stop()


## Quanto tempo o jogo fica congelado (hitstop) para um nível: a soma dos quadros estilizados.
static func freeze_time(tier: int) -> float:
	var t := 0.0
	for f in SEQUENCES[tier]:
		t += f[1]
	return t


## at: ponto de contato; subjects: peças envolvidas {type, color, pos (canto 32x32), victim}.
## Posições em pixels do jogo (640x360).
func play(at: Vector2, subjects: Array, tier: int) -> void:
	_at = at
	_tier = clampi(tier, Tier.CAPTURE, Tier.MATE)
	_subjects = subjects.duplicate(true)
	_frames = SEQUENCES[_tier].duplicate()
	_frames.append(["recover", RECOVER[_tier]])
	_recover = RECOVER[_tier]
	var m: ShaderMaterial = _screen.material
	m.set_shader_parameter("center", _at)
	m.set_shader_parameter("power", POWER[_tier])
	visible = true
	_enter(0)


func active() -> bool:
	return _index >= 0 and current_mode() != "warm"


## Modo do quadro atual ("dark", "light", "recover") ou "" se parado.
func current_mode() -> String:
	return _frames[_index][0] if _index >= 0 else ""


func stop() -> void:
	_stop()


func _stop() -> void:
	_index = -1
	_frames = []
	_subjects = []
	visible = false
	if _screen != null:
		(_screen.material as ShaderMaterial).set_shader_parameter("mode", 0)


func _enter(i: int) -> void:
	_index = i
	_frame_start = Time.get_ticks_usec()
	_drawn = 0
	var mode: String = _frames[i][0]
	var m: ShaderMaterial = _screen.material
	m.set_shader_parameter("mode", MODE[mode])
	m.set_shader_parameter("progress", 0.0)
	_figures.visible = mode != "recover"
	_figures.queue_redraw()


func _process(_delta: float) -> void:
	if not active():
		return
	var elapsed := (Time.get_ticks_usec() - _frame_start) / 1_000_000.0
	var dur: float = _frames[_index][1]
	if current_mode() == "recover":
		(_screen.material as ShaderMaterial).set_shader_parameter("progress", elapsed / dur)
	# um quadro só avança depois de ter aparecido na tela (máquinas lentas ou web a 30 fps)
	if elapsed >= dur and _drawn > 0:
		if _index + 1 < _frames.size():
			_enter(_index + 1)
		else:
			_stop()
			return
	_drawn += 1


# ---------------------------------------------------------------- silhuetas

func _draw_figures() -> void:
	var mode := current_mode()
	if mode == "warm":
		_figures.draw_texture_rect_region(UI.TEX_PIECES, Rect2(0, 0, 1, 1), Rect2(0, 0, 1, 1), Color(0, 0, 0, 0))
		return
	if mode != "dark" and mode != "light":
		return
	var dark := mode == "dark"
	var body := UI.CREAM_L if dark else UI.INK          # atacante
	var rim := UI.INK if dark else UI.CREAM_L           # contorno de impacto da atacante
	var mark := UI.RED if dark else UI.INK              # estrela do contato

	_draw_burst(_at.round(), mark)
	var attacker := _at
	for s in _subjects:
		if not s.victim:
			attacker = s.pos + Vector2(16, 18)
	for s in _subjects:
		if s.victim:
			# a vítima é empurrada para longe de quem bateu (mais forte no mate)
			var away: Vector2 = (s.pos + Vector2(16, 18) - attacker).normalized() * (3.0 + _tier)
			_silhouette(s, s.pos + away.round(), UI.RED, UI.CREAM_L if dark else UI.INK, 2)
	for s in _subjects:
		if not s.victim:
			_silhouette(s, s.pos, body, rim if dark else UI.CREAM_L, 1)


## Peça recortada numa cor só, com contorno grosso (w px) em volta.
func _silhouette(s: Dictionary, pos: Vector2, fill: Color, outline: Color, w: int) -> void:
	var region := Rect2((s.type - 1) * 32, s.color * 32, 32, 32)
	var p := pos.round()
	for o in [Vector2(-w, 0), Vector2(w, 0), Vector2(0, -w), Vector2(0, w),
			Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_figures.draw_texture_rect_region(UI.TEX_PIECES, Rect2(p + o, Vector2(32, 32)), region, outline)
	_figures.draw_texture_rect_region(UI.TEX_PIECES, Rect2(p, Vector2(32, 32)), region, fill)


## Estrela de impacto em degraus de pixel: miolo em losango, quatro pontas longas e
## quatro curtas na diagonal. Cresce com o nível (captura, xeque, mate).
func _draw_burst(c: Vector2, col: Color) -> void:
	var core := 17 + 2 * _tier
	for y in range(-core, core + 1):
		var half := core - absi(y)
		_figures.draw_rect(Rect2(c.x - half, c.y + y, half * 2 + 1, 1), col)
	var reach := 38 + 6 * _tier
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var side := Vector2(d.y, d.x).abs()
		for i in range(core, reach):
			var w := 3 if i < core + (reach - core) / 2 else 1   # afina em degrau
			var p: Vector2 = c + d * i - side * floorf(w / 2.0)
			_figures.draw_rect(Rect2(p, Vector2.ONE + side * (w - 1)), col)
	var diag := 20 + 3 * _tier
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		for i in range(core / 2 + 1, diag):
			_figures.draw_rect(Rect2(c + d * i, Vector2(2, 2) if i < diag - 3 else Vector2.ONE), col)
