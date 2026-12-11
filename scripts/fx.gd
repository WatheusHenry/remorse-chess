extends CanvasLayer
## Autoload "Fx": filtro CRT sobre tudo e transição entre telas.

var _crt: ColorRect
var _wipe: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_wipe = _full_rect(preload("res://shaders/wipe.gdshader"))
	_crt = _full_rect(preload("res://shaders/crt.gdshader"))
	Settings.changed.connect(_apply)
	_apply()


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


## Troca de cena com transição em losangos.
func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	Sfx.play("whoosh")
	var m: ShaderMaterial = _wipe.material
	var tw := create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("progress", v), 0.0, 1.0, 0.35)
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	tw = create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("progress", v), 1.0, 0.0, 0.35)
	await tw.finished
	_busy = false
