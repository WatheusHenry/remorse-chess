class_name HalftoneBg
extends ColorRect
## Fundo halftone animado (shaders/halftone.gdshader). Fica atrás do nó pai.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/halftone.gdshader")
	material = mat
