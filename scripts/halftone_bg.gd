class_name HalftoneBg
extends ColorRect
## Fundo halftone animado (shaders/halftone.gdshader). Fica atrás do nó pai.

var swirl := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# margem extra para o tremor de tela não mostrar as bordas
	offset_left = -12
	offset_top = -12
	offset_right = 12
	offset_bottom = 12
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/halftone.gdshader")
	material = mat
	mat.set_shader_parameter("swirl", swirl)


func pulse(amount := 1.0) -> void:
	var m: ShaderMaterial = material
	var tw := create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("tint", v), amount, 0.0, 0.5)
