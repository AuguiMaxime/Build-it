class_name Hud
extends CanvasLayer
## Interface construite en code (facile à remplacer par une vraie scène UI plus tard).
## Barre du haut (stats), objectif en cours, barre de construction par catégories,
## panneaux latéraux (bâtiment, personnel, parc, menu) et boîte de dialogue.

signal save_requested
signal new_game_requested

var world: IsoWorld
var controller: BuildController

# Barre du haut
var _top: PanelContainer
var _money: Label
var _visitors: Label
var _pop_bar: ProgressBar
var _pop_label: Label
var _day: Label
var _fee: Label
var _objective: Label

# Barre du bas
var _bottom: PanelContainer
var _items_row: HBoxContainer
var _tab_buttons: Dictionary = {} ## Kind -> Button
var _build_buttons: Dictionary = {} ## BuildingData -> Button
var _kind: BuildingData.Kind = BuildingData.Kind.RIDE

# Panneaux latéraux (un seul ouvert à la fois)
var _panels: Array[PanelContainer] = []
var _menu: PanelContainer
var _new_game_btn: Button
var _confirm_new := false

var _info: PanelContainer
var _info_title: Label
var _info_body: Label
var _info_price_row: HBoxContainer
var _info_price: Label
var _info_repair: Button
var _info_destroy: Button
var _confirm_destroy := false
var _selected: Building

var _staff_panel: PanelContainer
var _staff_labels: Dictionary = {} ## Role -> Label

var _park_panel: PanelContainer
var _park_body: Label

# Dialogue + messages
var _dialog: PanelContainer
var _dialog_title: Label
var _dialog_body: Label
var _hint: Label
var _toast: Label
var _toast_time := 0.0
var _refresh := 0.0
var _last_us := 0


func setup(w: IsoWorld, c: BuildController) -> void:
	world = w
	controller = c
	_build_ui()
	controller.mode_changed.connect(_on_mode_changed)
	controller.building_selected.connect(show_building)
	GameState.notify.connect(_show_toast)
	_select_kind(BuildingData.Kind.RIDE)
	_update_stats()


## Utilisé par la caméra pour ignorer les touchers sur l'interface.
func is_over_ui(screen_pos: Vector2) -> bool:
	var blocking: Array[Control] = [_top, _bottom, _dialog]
	blocking.append_array(_panels)
	for p in blocking:
		if p and p.visible and p.get_global_rect().has_point(screen_pos):
			return true
	return false


## Ferme panneaux et dialogue. Renvoie true si quelque chose était ouvert.
func close_panels() -> bool:
	var was_open := _dialog.visible
	for p in _panels:
		was_open = was_open or p.visible
	_dialog.visible = false
	_open_panel(null)
	return was_open


func show_dialog(title: String, body: String) -> void:
	_dialog_title.text = title
	_dialog_body.text = body
	_dialog.visible = true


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


# --- Construction de l'interface -----------------------------------------------------

func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font_size = 20

	var root := Control.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_build_bottom_bar(root)
	_build_menu(root)
	_build_info_panel(root)
	_build_staff_panel(root)
	_build_park_panel(root)
	_build_dialog(root)

	# Aide contextuelle + notifications
	_hint = _floating_label(root, Control.PRESET_CENTER_BOTTOM, Color.WHITE)
	_hint.position.y -= 175
	_hint.visible = false
	_toast = _floating_label(root, Control.PRESET_CENTER_TOP, Color("ffeaa7"))
	_toast.position.y += 100


func _build_top_bar(root: Control) -> void:
	_top = PanelContainer.new()
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(_top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	_top.add_child(top_row)

	_money = _label(top_row)
	_visitors = _label(top_row)
	var pop_box := HBoxContainer.new()
	top_row.add_child(pop_box)
	_pop_label = _label(pop_box)
	_pop_bar = ProgressBar.new()
	_pop_bar.custom_minimum_size = Vector2(100, 18)
	_pop_bar.show_percentage = false
	_pop_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("fdcb6e")
	_pop_bar.add_theme_stylebox_override("fill", fill)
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
	_button(top_row, "Menu", func() -> void: _toggle_panel(_menu))

	# Objectif en cours, juste sous la barre
	var obj_panel := PanelContainer.new()
	obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	obj_panel.position = Vector2(0, 52)
	obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.corner_radius_bottom_right = 8
	obj_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(obj_panel)
	_objective = Label.new()
	_objective.add_theme_font_size_override("font_size", 16)
	_objective.add_theme_color_override("font_color", Color("ffeaa7"))
	obj_panel.add_child(_objective)


func _build_bottom_bar(root: Control) -> void:
	_bottom = PanelContainer.new()
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_bottom)
	var col := VBoxContainer.new()
	_bottom.add_child(col)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	_small_button(tabs, "Annuler", controller.cancel)
	_small_button(tabs, "Chemin %d $" % Catalog.PATH_COST, controller.select_path)
	_small_button(tabs, "Détruire", controller.select_bulldoze)
	var sep := VSeparator.new()
	tabs.add_child(sep)
	for kind in BuildingData.KIND_LABELS:
		var k: BuildingData.Kind = kind
		var b := _small_button(tabs, BuildingData.KIND_LABELS[k], func() -> void: _select_kind(k))
		b.toggle_mode = true
		_tab_buttons[k] = b
	var sep2 := Control.new()
	sep2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(sep2)
	_small_button(tabs, "Personnel", func() -> void: _toggle_panel(_staff_panel))
	_small_button(tabs, "Parc", func() -> void: _toggle_panel(_park_panel))

	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 80)
	col.add_child(scroll)
	_items_row = HBoxContainer.new()
	_items_row.add_theme_constant_override("separation", 8)
	scroll.add_child(_items_row)
	for d in Catalog.all():
		var data: BuildingData = d
		var b := _tool_button(_items_row, "", func() -> void: controller.select_building(data))
		_build_buttons[data] = b


func _select_kind(kind: BuildingData.Kind) -> void:
	_kind = kind
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == kind
	for data: BuildingData in _build_buttons:
		_build_buttons[data].visible = data.kind == kind


func _build_menu(root: Control) -> void:
	var box := VBoxContainer.new()
	_menu = _side_panel(root, box, Control.PRESET_TOP_RIGHT)
	_menu.position.y = 60
	_tool_button(box, "Sauvegarder", func() -> void:
		save_requested.emit()
		_open_panel(null))
	_new_game_btn = _tool_button(box, "Nouvelle partie", _on_new_game_pressed)
	_tool_button(box, "Fermer", func() -> void: _open_panel(null))


func _build_info_panel(root: Control) -> void:
	var box := VBoxContainer.new()
	_info = _side_panel(root, box)
	_info_title = _title(box)
	_info_body = Label.new()
	_info_body.add_theme_font_size_override("font_size", 17)
	box.add_child(_info_body)

	_info_price_row = HBoxContainer.new()
	box.add_child(_info_price_row)
	_label(_info_price_row).text = "Prix"
	_button(_info_price_row, "−", func() -> void: _change_price(-1))
	_info_price = _label(_info_price_row)
	_info_price.custom_minimum_size.x = 60
	_info_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(_info_price_row, "+", func() -> void: _change_price(1))

	_info_repair = _button(box, "Réparer", _on_repair_pressed)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	_info_destroy = _button(actions, "Démolir", _on_destroy_pressed)
	_info_destroy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button(actions, "Fermer", func() -> void: show_building(null))
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_staff_panel(root: Control) -> void:
	var box := VBoxContainer.new()
	_staff_panel = _side_panel(root, box)
	_title(box).text = "Personnel"
	var help := Label.new()
	help.add_theme_font_size_override("font_size", 15)
	help.text = "Salaires payés chaque jour.\nAgents : ramassent les déchets.\nMécaniciens : réparent et entretiennent."
	box.add_child(help)
	for role in [Staff.Role.CLEANER, Staff.Role.MECHANIC]:
		var r: Staff.Role = role
		var info: Dictionary = Catalog.STAFF[Staff.role_key(r)]
		var row := HBoxContainer.new()
		box.add_child(row)
		var l := _label(row)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 17)
		_staff_labels[r] = l
		_button(row, "−", func() -> void: world.fire(r))
		_button(row, "+", func() -> void:
			world.hire(r)
			GameState.notify.emit("%s embauché (%d $/jour)" % [info.name, info.salary]))
	_button(box, "Fermer", func() -> void: _open_panel(null))


func _build_park_panel(root: Control) -> void:
	var box := VBoxContainer.new()
	_park_panel = _side_panel(root, box)
	_title(box).text = "Votre parc"
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_park_body = Label.new()
	_park_body.add_theme_font_size_override("font_size", 16)
	scroll.add_child(_park_body)
	_button(box, "Fermer", func() -> void: _open_panel(null))


func _build_dialog(root: Control) -> void:
	_dialog = PanelContainer.new()
	_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dialog.custom_minimum_size = Vector2(440, 0)
	_dialog.visible = false
	root.add_child(_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_dialog.add_child(_margin(box, 20))
	_dialog_title = _title(box)
	_dialog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_body = Label.new()
	_dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dialog_body)
	_button(box, "OK", func() -> void: _dialog.visible = false)


# --- Panneaux ------------------------------------------------------------------------

func _side_panel(root: Control, content: VBoxContainer, preset := Control.PRESET_CENTER_RIGHT) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(preset)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_RIGHT else Control.GROW_DIRECTION_END
	p.position.x -= 12
	p.custom_minimum_size = Vector2(320, 0)
	p.visible = false
	content.add_theme_constant_override("separation", 8)
	p.add_child(_margin(content))
	root.add_child(p)
	_panels.append(p)
	return p


func _open_panel(p: PanelContainer) -> void:
	for other in _panels:
		other.visible = other == p
	if p != _info and is_instance_valid(_selected):
		_selected.selected = false
		_selected = null
	if p != _menu:
		_confirm_new = false
		_new_game_btn.text = "Nouvelle partie"
	_update_stats()


func _toggle_panel(p: PanelContainer) -> void:
	_open_panel(null if p.visible else p)


func _on_new_game_pressed() -> void:
	if not _confirm_new:
		_confirm_new = true
		_new_game_btn.text = "Sûr ? Tout\nsera effacé"
		return
	new_game_requested.emit()


func show_building(b: Building) -> void:
	if is_instance_valid(_selected):
		_selected.selected = false
	_selected = b
	_confirm_destroy = false
	if b == null:
		if _info.visible:
			_open_panel(null)
		return
	_open_panel(_info)
	_selected = b
	b.selected = true
	_info_price_row.visible = b.data.is_usable()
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
	if d.kind == BuildingData.Kind.DECOR:
		lines.append("Décor : embellit le parc")
		lines.append("Attrait : +%d" % int(d.appeal))
	elif d.bin_radius > 0:
		lines.append("Les visiteurs y jettent leurs")
		lines.append("déchets (rayon %d cases)" % d.bin_radius)
	else:
		if b.broken:
			lines.append("EN PANNE")
		else:
			lines.append(("En marche" if b.running else "À l'arrêt") + " — %d/%d" % [b.riders.size(), d.capacity])
		lines.append("File d'attente : %d/%d" % [b.queue.size(), d.max_queue])
		lines.append("Clients servis : %d" % b.total_riders)
		lines.append("Recettes : %d $" % b.total_revenue)
		if d.ticket_price > 0:
			lines.append("Prix conseillé : %d $" % b.fair_price())
		var effects := _effects_text(d)
		if effects != "":
			lines.append(effects)
		if world.access_cells(b).is_empty():
			lines.append("Attention : pas relié à un chemin !")
	if b.can_break():
		lines.append("État : %d %%" % int(b.condition))
	lines.append("Entretien : %d $/jour" % d.upkeep)
	_info_body.text = "\n".join(lines)

	_info_price.text = "%d $" % b.ticket_price
	var vf := b.value_factor()
	_info_price.add_theme_color_override("font_color",
		Color("ff7675") if vf < 0.7 else (Color("ffeaa7") if vf < 1.0 else Color("55efc4")))
	_info_repair.visible = b.can_break() and b.condition < 100.0
	_info_repair.text = "Réparer maintenant (%d $)" % b.repair_cost()
	if not _confirm_destroy:
		_info_destroy.text = "Démolir (+%d $)" % (d.cost / 2)


func _effects_text(d: BuildingData) -> String:
	var parts: PackedStringArray = []
	if d.hunger_relief > 0: parts.append("faim")
	if d.thirst_relief > 0: parts.append("soif")
	if d.bladder_relief > 0: parts.append("toilettes")
	if d.fatigue_relief > 0: parts.append("fatigue")
	return "" if parts.is_empty() else "Soulage : " + ", ".join(parts)


func _change_price(delta_price: int) -> void:
	if is_instance_valid(_selected):
		_selected.change_price(delta_price)
		_refresh_info()


func _on_repair_pressed() -> void:
	if not is_instance_valid(_selected):
		return
	if GameState.spend(_selected.repair_cost(), "reparations"):
		_selected.repair()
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


# --- Rafraîchissement ------------------------------------------------------------------

func _update_stats() -> void:
	_money.text = "%d $" % GameState.money
	_money.add_theme_color_override("font_color", Color("ff7675") if GameState.money < 0 else Color("55efc4"))
	_visitors.text = "Visiteurs %d/%d" % [GameState.visitors_in_park, world.max_visitors()]
	_pop_label.text = "Pop. %d" % int(GameState.popularity)
	_pop_bar.value = GameState.popularity
	_day.text = "Jour %d" % GameState.day
	_fee.text = "%d $" % GameState.entry_fee
	_objective.text = Objectives.current_text()
	for data: BuildingData in _build_buttons:
		var b: Button = _build_buttons[data]
		if not b.visible:
			continue
		var locked := GameState.popularity < data.unlock_popularity
		if locked:
			b.text = "%s\nPop. %d" % [data.display_name, int(data.unlock_popularity)]
		else:
			b.text = "%s\n%d $" % [data.display_name, data.cost]
		b.disabled = locked or not GameState.can_afford(data.cost)
	_refresh_info()
	if _staff_panel.visible:
		_refresh_staff()
	if _park_panel.visible:
		_refresh_park()


func _refresh_staff() -> void:
	for r in _staff_labels:
		var info: Dictionary = Catalog.STAFF[Staff.role_key(r)]
		_staff_labels[r].text = "%s : %d\n%d $/jour chacun" % [info.name, world.staff_count(r), info.salary]


func _refresh_park() -> void:
	var lines: PackedStringArray = []
	lines.append("Popularité : %d (cible %d)" % [int(GameState.popularity), int(GameState.popularity_target())])
	lines.append("Bonheur moyen : %d %%" % int(GameState.avg_happiness))
	lines.append("Propreté : %d %%" % int(GameState.cleanliness))
	lines.append("Visiteurs accueillis : %d" % GameState.visitors_total)
	lines.append("")
	lines.append("AVIS DES VISITEURS")
	var top := GameState.top_complaints(4)
	if top.is_empty():
		lines.append("  Rien à signaler, ils sont ravis !")
	for c in top:
		lines.append("  « %s » ×%d" % [GameState.COMPLAINT_LABELS.get(c[0], c[0]), c[1]])
	lines.append("")
	lines.append("FINANCES (aujourd'hui / hier)")
	for k in GameState.INCOME_LABELS:
		var t: int = GameState.income_today.get(k, 0)
		var y: int = GameState.income_yesterday.get(k, 0)
		if t or y:
			lines.append("  + %s : %d / %d" % [GameState.INCOME_LABELS[k], t, y])
	for k in GameState.EXPENSE_LABELS:
		var t: int = GameState.expense_today.get(k, 0)
		var y: int = GameState.expense_yesterday.get(k, 0)
		if t or y:
			lines.append("  − %s : %d / %d" % [GameState.EXPENSE_LABELS[k], t, y])
	lines.append("  Bénéfice d'hier : %d $" % GameState.net_yesterday())
	_park_body.text = "\n".join(lines)


func _on_mode_changed(hint: String) -> void:
	_hint.text = hint
	_hint.visible = hint != ""


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_time = 3.0
	_toast.modulate.a = 1.0


# --- Petites briques ---------------------------------------------------------------------

func _margin(child: Control, m := 14) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.add_child(child)
	return mc


func _title(parent: Node) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 24)
	parent.add_child(l)
	return l


func _floating_label(root: Control, preset: Control.LayoutPreset, color: Color) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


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


func _small_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := _button(parent, text, cb)
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(0, 40)
	return b


func _tool_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := _button(parent, text, cb)
	b.custom_minimum_size = Vector2(140, 70)
	b.add_theme_font_size_override("font_size", 16)
	return b
