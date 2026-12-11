class_name Panels
extends RefCounted
## Painéis reutilizáveis: Configurações e Como jogar.


static func open_settings(parent: Control, on_close := Callable()) -> void:
	var vb := UI.overlay(parent, "Configurações", 340)
	var layer: Control = vb.get_meta("overlay")

	var check_btn := UI.button("", func(): Settings.set_value("guilty_give_check", not Settings.guilty_give_check))
	check_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(check_btn)
	var check_hint := UI.label("", UI.FS_SMALL * 2, UI.C_DIM)
	vb.add_child(check_hint)

	var sound := _toggle_volume_row(vb, "sound_on", "volume")
	var music := _toggle_volume_row(vb, "music_on", "music_volume")

	var full_btn := UI.button("", func(): Settings.set_value("fullscreen", not Settings.fullscreen))
	full_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(full_btn)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	vb.add_child(spacer)
	var close := func():
		layer.queue_free()
		if on_close.is_valid():
			on_close.call()
	vb.add_child(UI.button("Voltar", close))

	var refresh := func():
		check_btn.text = _box(Settings.guilty_give_check) + " Peças culpadas dão xeque"
		check_hint.text = "  culpadas ainda ameaçam o rei" if Settings.guilty_give_check \
			else "  culpadas não ameaçam ninguém"
		sound[0].text = _box(Settings.sound_on) + " Som  (M)"
		sound[1].text = "%d%%" % roundi(Settings.volume * 100)
		music[0].text = _box(Settings.music_on) + " Música"
		music[1].text = "%d%%" % roundi(Settings.music_volume * 100)
		full_btn.text = _box(Settings.fullscreen) + " Tela cheia  (F11)"
	refresh.call()
	Settings.changed.connect(refresh)
	layer.tree_exiting.connect(func(): Settings.changed.disconnect(refresh))


static func _box(on: bool) -> String:
	return "[x]" if on else "[ ]"


## Linha "[x] Nome   -  80%  +". Retorna [botão de liga/desliga, label do volume].
static func _toggle_volume_row(parent: Control, toggle_key: String, volume_key: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var toggle := UI.button("", func(): Settings.set_value(toggle_key, not Settings.get(toggle_key)))
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(toggle)
	row.add_child(UI.button("-", func(): Settings.set_value(volume_key, maxf(0.0, snappedf(Settings.get(volume_key) - 0.1, 0.1)))))
	var lbl := UI.label("")
	lbl.custom_minimum_size.x = 44
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(lbl)
	row.add_child(UI.button("+", func(): Settings.set_value(volume_key, minf(1.0, snappedf(Settings.get(volume_key) + 0.1, 0.1)))))
	return [toggle, lbl]


static func open_rules(parent: Control) -> void:
	var vb := UI.overlay(parent, "Como jogar", 460)
	var layer: Control = vb.get_meta("overlay")
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.custom_minimum_size = Vector2(440, 220)
	text.text = "Xadrez normal, mas as peças sentem [color=#e0405a]culpa[/color].\n\n" \
		+ "[color=#e0405a]Culpa:[/color] a peça que captura fica culpada (ficha vermelha e lágrima). Ela ainda se move, mas se recusa a capturar.\n\n" \
		+ "[color=#ffd75e]Absolvição:[/color] mova um bispo para uma casa vizinha (inclusive diagonal) da peça culpada. No fim do seu próximo lance, se o bispo continuou parado ali, ela é absolvida e volta a capturar.\n\n" \
		+ "[color=#ffd75e]Bispo culpado:[/color] se um bispo captura, ele fica culpado e se absolve sozinho no fim do seu próximo lance.\n\n" \
		+ "Sem bispos, ninguém é absolvido, até um peão promover a bispo.\n\n" \
		+ "Vence quem der [color=#e0405a]xeque-mate[/color].\n\n" \
		+ "[color=#b69aa4]Esc pausa  |  Z desfaz  |  M som  |  F11 tela cheia[/color]"
	vb.add_child(text)
	vb.add_child(UI.button("Voltar", func(): layer.queue_free()))
