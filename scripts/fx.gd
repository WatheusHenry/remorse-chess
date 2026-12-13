extends CanvasLayer
## Autoload "Fx": filtro CRT sobre tudo, transição entre telas, hitstop e Impact Frames.
## Ordem de desenho: Impact Frames -> transição -> (cópia da tela) -> CRT, para o filtro
## passar por cima dos quadros de impacto também.

const HITSTOP_SCALE := 0.05

var _crt: ColorRect
var _wipe: ColorRect
var _impact: ImpactFrames
var _backbuffer: BackBufferCopy
var _busy := false
var _hitstop_until := 0     ## Time.get_ticks_msec() em que o congelamento acaba (0 = nenhum)


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_impact = ImpactFrames.new()
	add_child(_impact)
	_wipe = _full_rect(preload("res://shaders/wipe.gdshader"))
	# o CRT relê a tela depois dos quadros de impacto (senão leria a cópia antiga)
	_backbuffer = BackBufferCopy.new()
	_backbuffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_backbuffer.visible = false
	add_child(_backbuffer)
	_crt = _full_rect(preload("res://shaders/crt.gdshader"))
	Settings.changed.connect(_apply)
	_apply()


func _process(_delta: float) -> void:
	_backbuffer.visible = _impact.active()
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = 1.0


func _full_rect(shader: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	r.material = m
	add_child(r)
	return r


func _apply() -> void:
	_crt.visible = Settings.crt
	# cada parâmetro do shader escala com a intensidade escolhida em Configurações
	var k: float = Settings.crt_strength
	var m: ShaderMaterial = _crt.material
	m.set_shader_parameter("curvature", 0.035 * k)
	m.set_shader_parameter("scanline", minf(0.6, 0.22 * k))
	m.set_shader_parameter("aberration", 0.9 * k)
	m.set_shader_parameter("vignette", minf(0.9, 0.45 * k))
	m.set_shader_parameter("flicker", 0.012 * k)
	if not Settings.impact_frames:
		_impact.stop()


## Micro pausa: o jogo anda a 5% da velocidade por `sec` segundos reais.
## Pedidos que se sobrepõem não se somam: vale o que terminar por último.
func hitstop(sec: float) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + int(sec * 1000.0))
	Engine.time_scale = HITSTOP_SCALE


func clear_hitstop() -> void:
	_hitstop_until = 0
	Engine.time_scale = 1.0


## Impact Frames no ponto de contato de uma captura (ver scripts/impact_frames.gd).
## subjects: [{type, color, pos (canto da peça 32x32), victim: bool}], em pixels do jogo.
## tier: ImpactFrames.Tier (CAPTURE, CHECK, MATE).
## Retorna false (e não faz nada) se a opção estiver desligada ou se a tela estiver trocando;
## nesse caso quem chamou segue com o hitstop de sempre.
func impact(at: Vector2, subjects: Array, tier := ImpactFrames.Tier.CAPTURE) -> bool:
	if not Settings.impact_frames or _busy:
		return false
	_impact.play(at, subjects, tier)
	hitstop(ImpactFrames.freeze_time(tier))
	return true


func impact_active() -> bool:
	return _impact.active()


## Troca de cena com transição em losangos.
func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	_impact.stop()
	Sfx.play("whoosh")
	var m: ShaderMaterial = _wipe.material
	var tw := create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("progress", v), 0.0, 1.0, 0.35)
	await tw.finished
	clear_hitstop()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	tw = create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("progress", v), 1.0, 0.0, 0.35)
	await tw.finished
	_busy = false
