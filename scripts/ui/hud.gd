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


func setup(w: IsoWorld, c: BuildController) -> void:
	world = w
	controller = c
	_build_ui()
	controller.mode_changed.connect(_on_mode_changed)
	GameState.notify.connect(_show_toast)
	_update_stats()


## Utilisé par la caméra pour ignorer les touchers sur l'interface.
func is_over_ui(screen_pos: Vector2) -> bool:
	for p in [_top, _bottom]:
		if p and p.get_global_rect().has_point(screen_pos):
			return true
	return false


func _process(delta: float) -> void:
	_refresh -= delta / maxf(Engine.time_scale, 0.001)
	if _refresh <= 0.0:
		_refresh = 0.25
		_update_stats()
	if _toast_time > 0.0:
		_toast_time -= delta / maxf(Engine.time_scale, 0.001)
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


func _on_mode_changed(hint: String) -> void:
	_hint.text = hint
	_hint.visible = hint != ""


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_time = 3.0
	_toast.modulate.a = 1.0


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
