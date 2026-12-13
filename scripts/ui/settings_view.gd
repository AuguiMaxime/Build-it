class_name SettingsView
extends VBoxContainer
## Réglages : volume de la musique et des effets, vibrations, tutoriel.
## Utilisé dans le menu principal et dans le menu de la partie.


func _init() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UiTheme.label("Réglages", 22, UiTheme.TEXT, true))
	_slider("", "Musique", "music")
	_slider("", "Effets sonores", "sfx")
	var vib := CheckButton.new()
	vib.text = "Vibrations"
	vib.add_theme_font_size_override("font_size", 18)
	vib.button_pressed = bool(Progress.settings.get("vibration", true))
	vib.toggled.connect(func(on: bool) -> void:
		Progress.set_setting("vibration", on)
		Sfx.apply_settings())
	add_child(vib)
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 8)
	lang_row.add_child(UiTheme.label("Langue", 18, UiTheme.TEXT))
	var group := ButtonGroup.new()
	for code in ["fr", "en"]:
		var lb := Button.new()
		lb.text = Lang.NAMES[code]
		lb.toggle_mode = true
		lb.button_group = group
		lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		lb.add_theme_font_size_override("font_size", 18)
		lb.button_pressed = Lang.current() == code
		lb.pressed.connect(func() -> void: Lang.set_lang(code))
		lang_row.add_child(lb)
	add_child(lang_row)
	var dn := CheckButton.new()
	dn.text = "Cycle jour / nuit"
	dn.add_theme_font_size_override("font_size", 18)
	dn.button_pressed = bool(Progress.settings.get("day_night", true))
	dn.toggled.connect(func(on: bool) -> void: Progress.set_setting("day_night", on))
	add_child(dn)
	var tuto := UiTheme.icon_button("", "Revoir le tutoriel", 20)
	tuto.pressed.connect(func() -> void:
		Progress.set_setting("tutorial_done", false)
		GameState.notify.emit("Le tutoriel se relancera au début de la prochaine partie"))
	add_child(tuto)


func _slider(code: String, text: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	row.add_child(UiTheme.icon(code, 24, UiTheme.ACCENT))
	var l := UiTheme.label(text, 17, UiTheme.TEXT)
	l.custom_minimum_size.x = 130
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Progress.settings.get(key, 0.7))
	s.custom_minimum_size = Vector2(170, 36)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_theme_stylebox_override("slider", UiTheme.box(Color(0, 0, 0, 0.35), 6, Color.TRANSPARENT, 0, 0))
	s.add_theme_stylebox_override("grabber_area", UiTheme.box(UiTheme.ACCENT, 6, Color.TRANSPARENT, 0, 0))
	s.add_theme_stylebox_override("grabber_area_highlight", UiTheme.box(UiTheme.ACCENT.lightened(0.2), 6, Color.TRANSPARENT, 0, 0))
	s.value_changed.connect(func(v: float) -> void:
		Progress.settings[key] = v
		Sfx.apply_settings())
	s.drag_ended.connect(func(_changed: bool) -> void:
		Progress.save_profile()
		if key == "sfx":
			Sfx.play("click"))
	row.add_child(s)
