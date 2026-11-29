class_name Hud
extends CanvasLayer
## Interface construite en code (facile à remplacer par une vraie scène UI plus tard).

var world: IsoWorld
var controller: BuildController

var _money: Label
var _visitors: Label
var _pop_bar: ProgressBar
var _pop_label: Label
var _day: Label
var _fee: Label
var _hint: Label
var _toast: Label
var _toast_time := 0.0
var _top: PanelContainer
var _bottom: PanelContainer
var _build_buttons: Dictionary = {} ## BuildingData -> Button
var _refresh := 0.0
var _last_us := 0

signal save_requested
signal new_game_requested

# Menu
var _menu: PanelContainer
var _new_game_btn: Button
var _confirm_new := false

# Panneau d'info bâtiment
var _info: PanelContainer
var _info_title: Label
var _info_body: Label
var _info_price_row: HBoxContainer
var _info_price: Label
var _info_destroy: Button
var _confirm_destroy := false
var _selected: Building


func setup(w: IsoWorld, c: BuildController) -> void:
	world = w
	controller = c
	_build_ui()
	controller.mode_changed.connect(_on_mode_changed)
	controller.building_selected.connect(show_building)
	GameState.notify.connect(_show_toast)
	_update_stats()


## Utilisé par la caméra pour ignorer les touchers sur l'interface.
func is_over_ui(screen_pos: Vector2) -> bool:
	for p in [_top, _bottom, _menu, _info]:
		if p and p.visible and p.get_global_rect().has_point(screen_pos):
			return true
	return false


## Ferme menu / panneau d'info. Renvoie true si quelque chose était ouvert.
func close_panels() -> bool:
	var was_open := _menu.visible or _info.visible
	_close_menu()
	show_building(null)
	return was_open


func _process(_delta: float) -> void:
	# Temps réel (l'interface doit vivre même quand le jeu est en pause).
	var now := Time.get_ticks_usec()
	var real := 0.0 if _last_us == 0 else (now - _last_us) / 1_000_000.0
	_last_us = now
	_refresh -= real
	if _refresh <= 0.0:
		_refresh = 0.25
		_update_stats()
	if _toast_time > 0.0:
		_toast_time -= real
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)


func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font_size = 20

	var root := Control.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Barre du haut : stats + vitesse + prix d'entrée
	_top = PanelContainer.new()
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(_top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	_top.add_child(top_row)

	_money = _label(top_row)
	_visitors = _label(top_row)
	var pop_box := HBoxContainer.new()
	top_row.add_child(pop_box)
	_pop_label = _label(pop_box)
	_pop_bar = ProgressBar.new()
	_pop_bar.custom_minimum_size = Vector2(120, 20)
	_pop_bar.show_percentage = false
	_pop_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pop_box.add_child(_pop_bar)
	_day = _label(top_row)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	_label(top_row).text = "Entrée"
	_button(top_row, "−", func() -> void: GameState.change_fee(-1))
	_fee = _label(top_row)
	_button(top_row, "+", func() -> void: GameState.change_fee(1))

	for s in [[0.0, "II"], [1.0, "x1"], [2.0, "x2"], [4.0, "x4"]]:
		var spd: float = s[0]
		_button(top_row, s[1], func() -> void: GameState.set_speed(spd))
	_button(top_row, "Menu", _toggle_menu)

	# --- Barre du bas : outils + catalogue
	_bottom = PanelContainer.new()
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_bottom)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 86)
	_bottom.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	scroll.add_child(row)

	_tool_button(row, "Annuler", controller.cancel)
	_tool_button(row, "Chemin\n%d $" % Catalog.PATH_COST, controller.select_path)
	_tool_button(row, "Détruire", controller.select_bulldoze)
	for d in Catalog.all():
		var data: BuildingData = d
		var b := _tool_button(row, "", func() -> void: controller.select_building(data))
		_build_buttons[data] = b

	_build_menu(root)
	_build_info_panel(root)

	# --- Aide contextuelle + notifications
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position.y -= 130
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.visible = false
	root.add_child(_hint)

	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y += 70
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.add_theme_color_override("font_color", Color("ffeaa7"))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)


func _update_stats() -> void:
	_money.text = "%d $" % GameState.money
	_money.add_theme_color_override("font_color", Color("ff7675") if GameState.money < 0 else Color("55efc4"))
	_visitors.text = "Visiteurs %d/%d" % [GameState.visitors_in_park, world.max_visitors()]
	_pop_label.text = "Popularité %d" % int(GameState.popularity)
	_pop_bar.value = GameState.popularity
	_day.text = "Jour %d" % GameState.day
	_fee.text = "%d $" % GameState.entry_fee
	for data: BuildingData in _build_buttons:
		var b: Button = _build_buttons[data]
		var locked := GameState.popularity < data.unlock_popularity
		if locked:
			b.text = "%s\nPop. %d" % [data.display_name, int(data.unlock_popularity)]
		else:
			b.text = "%s\n%d $" % [data.display_name, data.cost]
		b.disabled = locked or not GameState.can_afford(data.cost)
	_refresh_info()


func _on_mode_changed(hint: String) -> void:
	_hint.text = hint
	_hint.visible = hint != ""


# --- Menu -----------------------------------------------------------------------

func _build_menu(root: Control) -> void:
	_menu = PanelContainer.new()
	_menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_menu.position.y = 60
	_menu.visible = false
	root.add_child(_menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_menu.add_child(_margin(box))
	_tool_button(box, "Sauvegarder", func() -> void:
		save_requested.emit()
		_close_menu())
	_new_game_btn = _tool_button(box, "Nouvelle partie", _on_new_game_pressed)
	_tool_button(box, "Fermer", _close_menu)


func _toggle_menu() -> void:
	if _menu.visible:
		_close_menu()
	else:
		show_building(null)
		_menu.visible = true


func _close_menu() -> void:
	_menu.visible = false
	_confirm_new = false
	_new_game_btn.text = "Nouvelle partie"


func _on_new_game_pressed() -> void:
	if not _confirm_new:
		_confirm_new = true
		_new_game_btn.text = "Sûr ? Tout\nsera effacé"
		return
	new_game_requested.emit()


# --- Panneau d'info bâtiment --------------------------------------------------------

func _build_info_panel(root: Control) -> void:
	_info = PanelContainer.new()
	_info.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_info.grow_vertical = Control.GROW_DIRECTION_BOTH
	_info.position.x -= 12
	_info.custom_minimum_size = Vector2(300, 0)
	_info.visible = false
	root.add_child(_info)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_info.add_child(_margin(box))

	_info_title = Label.new()
	_info_title.add_theme_font_size_override("font_size", 24)
	box.add_child(_info_title)
	_info_body = Label.new()
	_info_body.add_theme_font_size_override("font_size", 17)
	box.add_child(_info_body)

	_info_price_row = HBoxContainer.new()
	box.add_child(_info_price_row)
	_label(_info_price_row).text = "Ticket"
	_button(_info_price_row, "−", func() -> void: _change_price(-1))
	_info_price = _label(_info_price_row)
	_info_price.custom_minimum_size.x = 60
	_info_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(_info_price_row, "+", func() -> void: _change_price(1))

	var actions := HBoxContainer.new()
	box.add_child(actions)
	_info_destroy = _button(actions, "Démolir", _on_destroy_pressed)
	_info_destroy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button(actions, "Fermer", func() -> void: show_building(null))
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func show_building(b: Building) -> void:
	if is_instance_valid(_selected):
		_selected.selected = false
	_selected = b
	_confirm_destroy = false
	if b == null:
		_info.visible = false
		return
	_menu.visible = false
	b.selected = true
	_info.visible = true
	_info_price_row.visible = b.data.kind != BuildingData.Kind.DECOR
	_refresh_info()


func _refresh_info() -> void:
	if not _info.visible:
		return
	if not is_instance_valid(_selected):
		show_building(null)
		return
	var b := _selected
	var d := b.data
	_info_title.text = d.display_name
	var lines: PackedStringArray = []
	match d.kind:
		BuildingData.Kind.DECOR:
			lines.append("Décor — embellit le parc")
			lines.append("Attrait : +%d" % int(d.appeal))
		_:
			var access := world.access_cells(b).size()
			lines.append(("En marche" if b.running else "À l'arrêt") + " — %d/%d à bord" % [b.riders.size(), d.capacity])
			lines.append("File d'attente : %d/%d" % [b.queue.size(), d.max_queue])
			lines.append("Visiteurs servis : %d" % b.total_riders)
			lines.append("Recettes totales : %d $" % b.total_revenue)
			lines.append("Prix conseillé : %d $" % b.fair_price())
			if access == 0:
				lines.append("Attention : non relié à un chemin !")
	lines.append("Entretien : %d $/jour" % d.upkeep)
	_info_body.text = "\n".join(lines)
	_info_price.text = "%d $" % b.ticket_price
	var vf := b.value_factor()
	_info_price.add_theme_color_override("font_color",
		Color("ff7675") if vf < 0.7 else (Color("ffeaa7") if vf < 1.0 else Color("55efc4")))
	if not _confirm_destroy:
		_info_destroy.text = "Démolir (+%d $)" % (d.cost / 2)


func _change_price(delta_price: int) -> void:
	if is_instance_valid(_selected):
		_selected.change_price(delta_price)
		_refresh_info()


func _on_destroy_pressed() -> void:
	if not is_instance_valid(_selected):
		return
	if not _confirm_destroy:
		_confirm_destroy = true
		_info_destroy.text = "Confirmer ?"
		return
	var b := _selected
	show_building(null)
	world.demolish(b)


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_time = 3.0
	_toast.modulate.a = 1.0


func _margin(child: Control, m := 14) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.add_child(child)
	return mc


func _label(parent: Node) -> Label:
	var l := Label.new()
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _tool_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := _button(parent, text, cb)
	b.custom_minimum_size = Vector2(130, 72)
	b.add_theme_font_size_override("font_size", 16)
	return b
