class_name Panels
extends RefCounted
## Painéis reutilizáveis: Configurações e Como jogar.


static func open_settings(parent: Control, on_close := Callable()) -> void:
	var vb := UI.overlay(parent, "Configurações", 320)
	var layer: Control = vb.get_meta("overlay")

	var rules_title := UI.label("Regras", UI.FS_SMALL * 2, UI.C_DIM)
	vb.add_child(rules_title)
	var check_btn := UI.button("", func(): Settings.set_value("guilty_give_check", not Settings.guilty_give_check))
	check_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(check_btn)
	var check_hint := UI.label("", UI.FS_SMALL * 2, UI.C_DIM)
	check_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	check_hint.custom_minimum_size.x = 300
	vb.add_child(check_hint)

	vb.add_child(UI.label("Áudio e vídeo", UI.FS_SMALL * 2, UI.C_DIM))
	var sound_btn := UI.button("", func(): Settings.set_value("sound_on", not Settings.sound_on))
	sound_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(sound_btn)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 6)
	vb.add_child(vol_row)
	vol_row.add_child(UI.button("-", func(): Settings.set_value("volume", maxf(0.0, snappedf(Settings.volume - 0.1, 0.1)))))
	var vol_label := UI.label("")
	vol_label.custom_minimum_size.x = 130
	vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vol_row.add_child(vol_label)
	vol_row.add_child(UI.button("+", func(): Settings.set_value("volume", minf(1.0, snappedf(Settings.volume + 0.1, 0.1)))))

	var full_btn := UI.button("", func(): Settings.set_value("fullscreen", not Settings.fullscreen))
	full_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(full_btn)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	vb.add_child(spacer)
	var back := UI.button("Voltar", func():
		layer.queue_free()
		if on_close.is_valid():
			on_close.call())
	vb.add_child(back)

	var refresh := func():
		check_btn.text = ("[x]" if Settings.guilty_give_check else "[ ]") + " Peças culpadas dão xeque"
		check_hint.text = "Ligado: culpadas não capturam, mas ainda ameaçam o rei." if Settings.guilty_give_check \
			else "Desligado: culpadas não ameaçam ninguém, nem o rei."
		sound_btn.text = ("[x]" if Settings.sound_on else "[ ]") + " Som   (M)"
		vol_label.text = "Volume %d%%" % roundi(Settings.volume * 100)
		full_btn.text = ("[x]" if Settings.fullscreen else "[ ]") + " Tela cheia   (F11)"
	refresh.call()
	Settings.changed.connect(refresh)
	layer.tree_exiting.connect(func(): Settings.changed.disconnect(refresh))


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
