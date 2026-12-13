class_name Panels
extends RefCounted
## Painéis reutilizáveis: Configurações e Como jogar.


static func open_settings(parent: Control, on_close := Callable()) -> void:
	var vb := UI.overlay(parent, "Configurações", 330)
	var layer: Control = vb.get_meta("overlay")

	var sound := _toggle_volume_row(vb, "sound_on", "volume")
	var music := _toggle_volume_row(vb, "music_on", "music_volume")

	var crt := _toggle_volume_row(vb, "crt", "crt_strength", 0.25, 2.0, 0.25)

	var full_btn := _toggle(vb, "fullscreen")
	var fx_row := HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 8)
	vb.add_child(fx_row)
	var shake_btn := _toggle(fx_row, "shake")
	var impact_btn := _toggle(fx_row, "impact_frames")

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	vb.add_child(spacer)
	var close := func():
		layer.queue_free()
		if on_close.is_valid():
			on_close.call()
	vb.add_child(UI.button("Voltar", close))

	var refresh := func():
		sound[0].text = _box(Settings.sound_on) + " Som  (M)"
		sound[1].text = "%d%%" % roundi(Settings.volume * 100)
		music[0].text = _box(Settings.music_on) + " Música"
		music[1].text = "%d%%" % roundi(Settings.music_volume * 100)
		full_btn.text = _box(Settings.fullscreen) + " Tela cheia (F11)"
		crt[0].text = _box(Settings.crt) + " Efeito VHS"
		crt[1].text = "%d%%" % roundi(Settings.crt_strength * 100)
		shake_btn.text = _box(Settings.shake) + " Tremor"
		impact_btn.text = _box(Settings.impact_frames) + " Impact Frames"
	refresh.call()
	Settings.changed.connect(refresh)
	layer.tree_exiting.connect(func(): Settings.changed.disconnect(refresh))


## Botão "[x] Nome" que liga/desliga uma preferência booleana, ocupando a largura livre.
static func _toggle(parent: Control, key: String) -> Button:
	var b := UI.button("", func(): Settings.set_value(key, not Settings.get(key)))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b


static func _box(on: bool) -> String:
	return "[x]" if on else "[ ]"


## Linha "[x] Nome   -  80%  +". Retorna [botão de liga/desliga, label do volume].
static func _toggle_volume_row(parent: Control, toggle_key: String, volume_key: String,
		lo := 0.0, hi := 1.0, step := 0.1) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var toggle := UI.button("", func(): Settings.set_value(toggle_key, not Settings.get(toggle_key)))
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(toggle)
	row.add_child(UI.button("-", func(): Settings.set_value(volume_key, maxf(lo, snappedf(Settings.get(volume_key) - step, step)))))
	var lbl := UI.label("")
	lbl.custom_minimum_size.x = 40
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	row.add_child(UI.button("+", func(): Settings.set_value(volume_key, minf(hi, snappedf(Settings.get(volume_key) + step, step)))))
	return [toggle, lbl]
