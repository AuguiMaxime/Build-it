class_name Hud
extends CanvasLayer
## Interface du jeu, construite en code avec UiTheme.
## - Haut : compteurs (argent, visiteurs, étoiles, jour), vitesse, boutons Stats / Personnel / Menu
## - Sous les compteurs : objectif en cours
## - Bas : outils + onglets de catégories + cartes de construction
## - Panneaux : bâtiment (droite), personnel, menu, tableau de bord (centre), dialogue

signal save_requested
signal new_game_requested
signal menu_requested
signal next_mission_requested

const CATEGORY_ORDER := [
	BuildingData.Category.FAMILY, BuildingData.Category.THRILL, BuildingData.Category.ZOO, BuildingData.Category.FOOD,
	BuildingData.Category.DRINK, BuildingData.Category.SHOP, BuildingData.Category.SERVICE,
	BuildingData.Category.DECOR,
]

var world: IsoWorld
var controller: BuildController

var _root: Control

# Haut
var _top_left: HBoxContainer
var _top_right: HBoxContainer
var _money: Label
var _money_delta: Label
var _visitors: Label
var _stars: Label
var _pop: Label
var _day: Label
var _day_bar: ProgressBar
var _speed_buttons: Dictionary = {} ## float -> Button
var _objective_panel: PanelContainer
var _objective: Label
var _mission_goals: VBoxContainer
var _weather_icon: Label
var _tokens_label: Label
var _shop: Control
var _shop_view: ShopView
var _mission_overlay: Control
var _mission_box: VBoxContainer

# Bas
var _bottom: PanelContainer
var _cards_scroll: ScrollContainer
var _cards_strip: ScrollStrip
var _tab_buttons: Dictionary = {} ## Category -> Button
## Boutons repérables par le tutoriel (nom -> Control)
var targets: Dictionary = {}
var _tool_buttons: Dictionary = {} ## "path"/"bulldoze" -> Button
var _cards: Dictionary = {} ## BuildingData -> {button, price, lock}
var _animal_cards: Dictionary = {} ## id d'espèce -> {button, price, lock}
## Animal choisi dans la barre : le prochain enclos touché le reçoit
var _pending_animal: StringName = &""
var _zoo_box: VBoxContainer
## Visiteur inspecté
var _vis_panel: PanelContainer
var _vis: Visitor
var _vis_name: Label
var _vis_sub: Label
var _vis_state: Label
var _vis_cash: Label
var _vis_bars: Dictionary = {}
var _vis_thoughts: VBoxContainer
var _vis_follow: Button
var _info_scroll: ScrollContainer
var _info_content: VBoxContainer
var _category: BuildingData.Category = BuildingData.Category.FAMILY
var _hint_panel: PanelContainer
var _hint: Label
var _confirm_row: HBoxContainer
var _confirm_btn: Button
var _cancel_btn: Button
var _rotate_btn: Button
var _undo_btn: Button
var _undo_available := false
var _ghost_shown := false
var _detail_panel: PanelContainer
var _detail_icon: Label
var _detail_title: Label
var _detail_body: Label
var _detail_stats: Label

# Panneaux
var _panels: Array[Control] = []
var _menu: PanelContainer
var _new_game_btn: Button
var _confirm_new := false

var _info: PanelContainer
var _info_header: PanelContainer
var _info_icon: Label
var _info_title: Label
var _info_cat: Label
var _info_body: VBoxContainer
var _info_price_row: HBoxContainer
var _info_price: Label
var _info_price_hint: Label
var _info_cond_row: HBoxContainer
var _info_cond_bar: ProgressBar
var _info_cond_fill: StyleBoxFlat
var _info_repair: Button
var _info_upgrade: Button
var _info_move: Button
var _info_destroy: Button
var _confirm_destroy := false
var _selected: Building

var _staff_panel: PanelContainer
var _staff_counts: Dictionary = {} ## Role -> Label

var _dash: Control ## fond assombri + panneau central
var _dash_tabs: Dictionary = {} ## nom -> Button
var _dash_pages: Dictionary = {} ## nom -> Control
var _charts: Dictionary = {}
var _mk_cards: Dictionary = {} ## id -> {button, card}
var _mk_active: Label
var _bank_status: Label
var _bank_buttons: Array = []
var _bank_repay: Button
var _rs_levels: Array = []
var _rs_focus: Dictionary = {}
var _rs_bar: ProgressBar
var _rs_status: Label
var _dash_stars: Label
var _dash_pop: Label
var _gauge_rows: Dictionary = {} ## clé -> {bar, fill, value, icon}
var _advice_box: VBoxContainer
var _fee_label: Label
var _fee_hint: Label
var _fin_grid: GridContainer
var _complaints_box: VBoxContainer
var _review_score: Label
var _review_stars: Label
var _review_count: Label
var _review_bars: Array[ProgressBar] = []
var _reviews_list: VBoxContainer
var _reviews_dirty := true

# Bulle d'avis qui apparaît de temps en temps
var _popup: PanelContainer
var _popup_name: Label
var _popup_stars: Label
var _popup_text: Label
var _popup_time := 0.0
var _last_popup_ms := -100000

# Dialogue + messages
var _dialog: Control
var _dialog_title: Label
var _dialog_body: Label
var _toast_panel: PanelContainer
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
	controller.visitor_selected.connect(show_visitor)
	controller.ghost_changed.connect(_on_ghost_changed)
	controller.undo_changed.connect(_on_undo_changed)
	GameState.notify.connect(_show_toast)
	GameState.review_added.connect(_on_review_added)
	_select_category(BuildingData.Category.FAMILY)
	_update_stats()


## Utilisé par la caméra pour ignorer les touchers sur l'interface.
func is_over_ui(screen_pos: Vector2) -> bool:
	var blocking: Array[Control] = [_top_left, _top_right, _bottom, _dialog, _confirm_row, _popup, _shop, _mission_overlay, _objective_panel]
	blocking.append_array(_panels)
	for p in blocking:
		if p and p.is_visible_in_tree() and p.get_global_rect().has_point(screen_pos):
			return true
	return false


## Ferme panneaux et dialogue. Renvoie true si quelque chose était ouvert.
func close_panels() -> bool:
	if _mission_overlay.visible and (Objectives.mission_over or GameState.days_in_red >= GameState.BANKRUPT_DAYS):
		return false # écran de fin : on choisit avec les boutons
	var was_open := _dialog.visible or _shop.visible or _mission_overlay.visible
	_shop.visible = false
	_mission_overlay.visible = false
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
		_refresh_visitor()
	_layout_bottom_overlays()
	if _toast_time > 0.0:
		_toast_time -= real
		_toast_panel.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
		_toast_panel.visible = _toast_time > 0.0
	if _popup_time > 0.0:
		_popup_time -= real
		_popup.modulate.a = clampf(_popup_time * 2.0, 0.0, 1.0)
		_popup.visible = _popup_time > 0.0


# =====================================================================================
# Construction de l'interface
# =====================================================================================

func _build_ui() -> void:
	_root = Control.new()
	_root.theme = UiTheme.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_top()
	_build_bottom()
	_build_info_panel()
	_build_visitor_panel()
	_build_staff_panel()
	_build_menu()
	_build_dashboard()
	_build_dialog()
	_build_shop()
	_build_mission_overlay()
	_build_toast()
	# Apparitions en douceur (style appli mobile)
	UiJuice.animate_on_show(_dialog, "fade")
	UiJuice.animate_on_show(_shop, "fade")
	UiJuice.animate_on_show(_mission_overlay, "fade")
	for p in _panels:
		UiJuice.animate_on_show(p, "right" if p == _info else "fade")
	_build_review_popup()


func _build_top() -> void:
	# --- Compteurs à gauche
	_top_left = HBoxContainer.new()
	_top_left.position = Vector2(10, 8)
	_top_left.add_theme_constant_override("separation", 8)
	_root.add_child(_top_left)

	var money_pill := _pill_with_icon(_top_left, UiTheme.I_MONEY, UiTheme.MONEY)
	_money = UiTheme.label("", 20, UiTheme.TEXT, true)
	money_pill.add_child(_money)
	_money_delta = UiTheme.label("", 14, UiTheme.MUTED)
	money_pill.add_child(_money_delta)

	var vis_pill := _pill_with_icon(_top_left, UiTheme.I_PEOPLE, Color("74b9ff"))
	_visitors = UiTheme.label("", 20, UiTheme.TEXT, true)
	vis_pill.add_child(_visitors)

	var star_pill := _pill_with_icon(_top_left, "", UiTheme.ACCENT)
	_stars = UiTheme.icon("", 20, UiTheme.ACCENT)
	star_pill.add_child(_stars)
	_pop = UiTheme.label("", 14, UiTheme.MUTED)
	star_pill.add_child(_pop)

	var day_pill := _pill_with_icon(_top_left, "", Color("feca57"))
	_weather_icon = UiTheme.icon(UiTheme.I_SUN, 24, Color("feca57"))
	day_pill.add_child(_weather_icon)
	var day_col := VBoxContainer.new()
	day_col.add_theme_constant_override("separation", 0)
	day_pill.add_child(day_col)
	_day = UiTheme.label("", 17, UiTheme.TEXT, true)
	day_col.add_child(_day)
	_day_bar = ProgressBar.new()
	_day_bar.show_percentage = false
	_day_bar.custom_minimum_size = Vector2(90, 5)
	_day_bar.max_value = 1.0
	_day_bar.add_theme_stylebox_override("background", UiTheme.box(Color(0, 0, 0, 0.4), 3))
	_day_bar.add_theme_stylebox_override("fill", UiTheme.box(Color("feca57"), 3))
	day_col.add_child(_day_bar)

	# --- Boutons à droite
	_top_right = HBoxContainer.new()
	_top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_top_right.position = Vector2(-10, 8)
	_top_right.add_theme_constant_override("separation", 6)
	_root.add_child(_top_right)

	var speeds := HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 2)
	_top_right.add_child(speeds)
	for s in [[0.0, UiTheme.I_PAUSE, ""], [1.0, UiTheme.I_PLAY, ""], [2.0, UiTheme.I_FAST, ""], [4.0, UiTheme.I_FAST, "4"]]:
		var spd: float = s[0]
		var b := UiTheme.icon_button(s[1], s[2], 22)
		b.custom_minimum_size = Vector2(46 if s[2] == "" else 62, 46)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: GameState.set_speed(spd))
		speeds.add_child(b)
		_speed_buttons[spd] = b

	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	_top_right.add_child(gap)
	var shop_btn := UiTheme.icon_button(UiTheme.I_TOKEN, "0", 24)
	shop_btn.tooltip_text = "Boutique des plans"
	_tokens_label = (shop_btn.get_child(0) as HBoxContainer).get_child(1)
	((shop_btn.get_child(0) as HBoxContainer).get_child(0) as Label).add_theme_color_override("font_color", UiTheme.ACCENT)
	shop_btn.pressed.connect(func() -> void: open_shop())
	_top_right.add_child(shop_btn)
	targets["shop"] = shop_btn
	var stats_btn := UiTheme.icon_button(UiTheme.I_STATS, "Stats", 24)
	stats_btn.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, 12, UiTheme.ACCENT_DARK, 2))
	stats_btn.pressed.connect(func() -> void: _toggle_panel(_dash))
	_set_button_content_color(stats_btn, UiTheme.BG)
	_top_right.add_child(stats_btn)
	targets["stats"] = stats_btn
	var staff_btn := UiTheme.icon_button(UiTheme.I_STAFF, "", 24)
	staff_btn.pressed.connect(func() -> void: _toggle_panel(_staff_panel))
	_top_right.add_child(staff_btn)
	targets["staff"] = staff_btn
	var menu_btn := UiTheme.icon_button(UiTheme.I_MENU, "", 24)
	menu_btn.pressed.connect(func() -> void: _toggle_panel(_menu))
	_top_right.add_child(menu_btn)

	# --- Objectif
	_objective_panel = PanelContainer.new()
	_objective_panel.position = Vector2(10, 66)
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.box(Color(0, 0, 0, 0.55), 12, Color(UiTheme.ACCENT, 0.5), 1)
	_objective_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_objective_panel)
	var obj_row := HBoxContainer.new()
	obj_row.add_theme_constant_override("separation", 8)
	_objective_panel.add_child(obj_row)
	var obj_col := VBoxContainer.new()
	obj_col.add_theme_constant_override("separation", 2)
	_objective_panel.add_child(obj_col)
	obj_row.reparent(obj_col)
	obj_row.add_child(UiTheme.icon(UiTheme.I_TROPHY, 20, UiTheme.ACCENT))
	_objective = UiTheme.label("", 15, Color("ffeaa7"))
	obj_row.add_child(_objective)
	_mission_goals = VBoxContainer.new()
	_mission_goals.add_theme_constant_override("separation", 0)
	obj_col.add_child(_mission_goals)


func _pill_with_icon(parent: Node, code: String, color: Color) -> HBoxContainer:
	var p := UiTheme.pill()
	p.custom_minimum_size.y = 46
	parent.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	if code != "":
		row.add_child(UiTheme.icon(code, 22, color))
	return row


func _build_bottom() -> void:
	_bottom = PanelContainer.new()
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := UiTheme.box(Color(UiTheme.BG, 0.94), 0, UiTheme.BORDER, 0, 12)
	sb.corner_radius_top_left = 20
	sb.corner_radius_top_right = 20
	sb.border_width_top = 2
	sb.border_color = UiTheme.BORDER
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_bottom.add_theme_stylebox_override("panel", sb)
	_root.add_child(_bottom)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_bottom.add_child(col)

	# Ligne 1 : outils + onglets
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	var tabs_strip := ScrollStrip.new(tabs, 58, false)
	col.add_child(tabs_strip)

	var path_btn := _tab_button(tabs, UiTheme.I_PATH, "Chemin", Color("d6c4a0"))
	targets["path"] = path_btn
	path_btn.pressed.connect(func() -> void: _toggle_tool("path"))
	_tool_buttons["path"] = path_btn
	var bull_btn := _tab_button(tabs, UiTheme.I_BULLDOZER, "Détruire", UiTheme.BAD)
	bull_btn.pressed.connect(func() -> void: _toggle_tool("bulldoze"))
	_tool_buttons["bulldoze"] = bull_btn
	var land_btn := _tab_button(tabs, "\ue564", "Parcelles", Color("badc58"))
	land_btn.pressed.connect(func() -> void: _toggle_tool("land"))
	_tool_buttons["land"] = land_btn
	for t in [["up", "\ue3f7", "Monter", Color("6ab04c")], ["down", "\ue5cf", "Creuser", Color("a47148")], ["flat", "\ue8d4", "Aplanir", Color("74b9ff")]]:
		var op: String = t[0]
		var rb := _tab_button(tabs, t[1], t[2], t[3])
		rb.pressed.connect(func() -> void: _toggle_tool("relief_" + op))
		_tool_buttons["relief_" + op] = rb
	var sep := VSeparator.new()
	tabs.add_child(sep)
	for cat in CATEGORY_ORDER:
		var c: BuildingData.Category = cat
		var info: Dictionary = BuildingData.CATEGORY_INFO[c]
		var b := _tab_button(tabs, info.icon, info.label, info.color)
		b.pressed.connect(func() -> void: _select_category(c, true))
		_tab_buttons[c] = b

	# Ligne 2 : cartes des bâtiments
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_cards_strip = ScrollStrip.new(row, 128, true)
	_cards_scroll = _cards_strip.scroll
	col.add_child(_cards_strip)
	for d in Catalog.all():
		_cards[d] = _make_card(row, d)
	for id in Animals.ORDER:
		_animal_cards[id] = _make_animal_card(row, id)

	# Aide contextuelle + bouton Construire, au-dessus de la barre
	_hint_panel = PanelContainer.new()
	_hint_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_panel.position.y = -168
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.6), 18))
	_hint_panel.visible = false
	_root.add_child(_hint_panel)
	_hint = UiTheme.label("", 16, UiTheme.TEXT)
	_hint_panel.add_child(_hint)

	_confirm_row = HBoxContainer.new()
	_confirm_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_confirm_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_confirm_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_confirm_row.position.y = -214
	_confirm_row.add_theme_constant_override("separation", 10)
	_confirm_row.visible = false
	_root.add_child(_confirm_row)
	_confirm_btn = UiTheme.icon_button(UiTheme.I_CHECK, "Construire", 30)
	_confirm_btn.custom_minimum_size.y = 62
	_confirm_btn.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOOD, 14, UiTheme.GOOD.darkened(0.3), 2, 6))
	_confirm_btn.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.GOOD.lightened(0.1), 14, UiTheme.TEXT, 2, 6))
	_confirm_btn.pressed.connect(controller.confirm)
	_confirm_row.add_child(_confirm_btn)
	_rotate_btn = UiTheme.icon_button("\ue41a", "Pivoter", 28)
	_rotate_btn.custom_minimum_size.y = 62
	_rotate_btn.tooltip_text = "Pivoter (R)"
	_rotate_btn.pressed.connect(controller.rotate)
	_confirm_row.add_child(_rotate_btn)
	_cancel_btn = UiTheme.icon_button(UiTheme.I_CLOSE, "", 30)
	_cancel_btn.custom_minimum_size = Vector2(62, 62)
	_cancel_btn.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BAD, 14, UiTheme.BAD.darkened(0.3), 2, 6))
	_cancel_btn.pressed.connect(controller.cancel)
	_confirm_row.add_child(_cancel_btn)
	_undo_btn = UiTheme.icon_button("\ue166", "Annuler la construction", 26)
	_undo_btn.custom_minimum_size.y = 62
	_undo_btn.pressed.connect(controller.undo)
	_undo_btn.visible = false
	_confirm_row.add_child(_undo_btn)

	# Fiche du bâtiment (survol d'une carte ou bâtiment en cours de placement)
	_detail_panel = PanelContainer.new()
	_detail_panel.position = Vector2(10, 300)
	_detail_panel.custom_minimum_size.x = 300
	_detail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_panel.visible = false
	_root.add_child(_detail_panel)
	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 4)
	_detail_panel.add_child(_margin(dbox, 4))
	var dhead := HBoxContainer.new()
	dhead.add_theme_constant_override("separation", 8)
	dbox.add_child(dhead)
	_detail_icon = UiTheme.icon("", 30)
	dhead.add_child(_detail_icon)
	_detail_title = UiTheme.label("", 19, UiTheme.TEXT, true)
	dhead.add_child(_detail_title)
	_detail_body = _wrap_label("", 14, UiTheme.MUTED)
	_detail_body.custom_minimum_size.x = 300
	dbox.add_child(_detail_body)
	_detail_stats = UiTheme.label("", 14, UiTheme.TEXT)
	dbox.add_child(_detail_stats)


func _tab_button(parent: Node, code: String, text: String, color: Color) -> Button:
	var b := UiTheme.icon_button(code, text, 26)
	b.custom_minimum_size.y = 54
	var lbl := (b.get_child(0) as HBoxContainer).get_child(1) as Label
	lbl.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size.x = 34 + 26 + lbl.get_minimum_size().x
	b.toggle_mode = true
	b.set_meta("color", color)
	# L'icône prend la couleur de la catégorie
	var row: HBoxContainer = b.get_child(0)
	(row.get_child(0) as Label).add_theme_color_override("font_color", color)
	parent.add_child(b)
	return b


func _make_card(parent: Node, d: BuildingData) -> Dictionary:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(200, 122)
	b.pressed.connect(func() -> void:
		if not Progress.is_unlocked(d):
			open_shop(d.category)
			return
		controller.select_building(d))
	b.mouse_entered.connect(func() -> void: _show_detail(d))
	b.mouse_exited.connect(func() -> void: _show_detail(controller.selected_data()))
	parent.add_child(b)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 12
	col.offset_right = -10
	col.offset_top = 8
	col.offset_bottom = -8
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	b.add_child(col)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var ic := UiTheme.icon(d.icon, 34, d.category_color())
	head.add_child(ic)
	var name_l := UiTheme.label(d.display_name, 18, UiTheme.TEXT, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.custom_minimum_size.x = 128
	head.add_child(name_l)

	var eff := UiTheme.label(d.effect_text(), 15, UiTheme.MUTED)
	col.add_child(eff)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)
	var lock := UiTheme.icon(UiTheme.I_TOKEN, 22, UiTheme.ACCENT)
	foot.add_child(lock)
	var price := UiTheme.label("", 20, UiTheme.ACCENT, true)
	foot.add_child(price)
	return {"button": b, "price": price, "lock": lock, "icon": ic}


func _make_animal_card(parent: Node, id: StringName) -> Dictionary:
	var info := Animals.info(id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(200, 122)
	b.visible = false
	b.pressed.connect(func() -> void:
		if not Progress.is_animal_unlocked(id):
			open_shop(BuildingData.Category.ZOO)
			return
		_set_pending_animal(&"" if _pending_animal == id else id))
	b.tooltip_text = "%s\n%s" % [info.desc, Animals.needs_text(id)]
	parent.add_child(b)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 12
	col.offset_right = -10
	col.offset_top = 8
	col.offset_bottom = -8
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	b.add_child(col)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var ic := UiTheme.icon(UiTheme.I_PETS, 34, info.color if info.color.v < 0.9 else Color("c8a165"))
	head.add_child(ic)
	var name_l := UiTheme.label(info.name, 18, UiTheme.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	col.add_child(UiTheme.label("Fun +%d · %d $/jour" % [int(info.appeal), int(info.food)], 15, UiTheme.MUTED))
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)
	var lock := UiTheme.icon(UiTheme.I_TOKEN, 22, UiTheme.ACCENT)
	foot.add_child(lock)
	var price := UiTheme.label("", 20, UiTheme.ACCENT, true)
	foot.add_child(price)
	return {"button": b, "price": price, "lock": lock}


func _set_pending_animal(id: StringName) -> void:
	if _pending_animal == id:
		return
	_pending_animal = id
	if id != &"":
		controller.cancel()
		var info := Animals.info(id)
		_on_mode_changed("Touchez un enclos pour y mettre : %s (%s). Retouchez la carte pour arrêter." % [info.name, UiTheme.money(int(info.price))])
	else:
		_on_mode_changed("")
	_update_cards()


func _build_info_panel() -> void:
	var box := VBoxContainer.new()
	var outer := VBoxContainer.new()
	_info = _side_panel(outer, Control.PRESET_TOP_RIGHT, 330)
	_info.position.y = 66
	# Défile si le contenu (enclos du zoo...) dépasse la hauteur de l'écran
	_info_scroll = ScrollContainer.new()
	_info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_info_scroll)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	_info_scroll.add_child(box)
	_info_content = box

	_info_header = PanelContainer.new()
	box.add_child(_info_header)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_info_header.add_child(head)
	_info_icon = UiTheme.icon("", 34, UiTheme.BG)
	head.add_child(_info_icon)
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", -2)
	head.add_child(tcol)
	_info_title = UiTheme.label("", 21, UiTheme.BG, true)
	tcol.add_child(_info_title)
	_info_cat = UiTheme.label("", 13, Color(UiTheme.BG, 0.75))
	tcol.add_child(_info_cat)

	_info_body = VBoxContainer.new()
	_info_body.add_theme_constant_override("separation", 3)
	box.add_child(_info_body)

	_zoo_box = VBoxContainer.new()
	_zoo_box.add_theme_constant_override("separation", 6)
	box.add_child(_zoo_box)

	_info_cond_row = HBoxContainer.new()
	box.add_child(_info_cond_row)
	_info_cond_row.add_child(UiTheme.icon(UiTheme.I_BUILD, 18, UiTheme.MUTED))
	_info_cond_row.add_child(UiTheme.label("État", 15, UiTheme.MUTED))
	_info_cond_bar = ProgressBar.new()
	_info_cond_bar.show_percentage = false
	_info_cond_bar.custom_minimum_size = Vector2(0, 12)
	_info_cond_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_cond_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info_cond_fill = UiTheme.box(UiTheme.GOOD, 6)
	_info_cond_bar.add_theme_stylebox_override("fill", _info_cond_fill)
	_info_cond_row.add_child(_info_cond_bar)

	_info_price_row = HBoxContainer.new()
	_info_price_row.add_theme_constant_override("separation", 6)
	box.add_child(_info_price_row)
	_info_price_row.add_child(UiTheme.icon(UiTheme.I_TICKET, 20, UiTheme.ACCENT))
	_info_price_row.add_child(UiTheme.label("Prix", 16, UiTheme.MUTED))
	_small_icon_btn(_info_price_row, UiTheme.I_REMOVE, func() -> void: _change_price(-1))
	_info_price = UiTheme.label("", 19, UiTheme.TEXT, true)
	_info_price.custom_minimum_size.x = 54
	_info_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_price_row.add_child(_info_price)
	_small_icon_btn(_info_price_row, UiTheme.I_ADD, func() -> void: _change_price(1))
	_info_price_hint = UiTheme.label("", 13, UiTheme.MUTED)
	_info_price_row.add_child(_info_price_hint)

	_info_repair = UiTheme.icon_button(UiTheme.I_BUILD, "Réparer", 20)
	_info_repair.pressed.connect(_on_repair_pressed)
	box.add_child(_info_repair)
	_info_upgrade = UiTheme.icon_button("\uf0fb", "Améliorer", 20)
	_info_upgrade.add_theme_stylebox_override("normal", UiTheme.box(Color("6c5ce7"), 12, Color("a29bfe"), 2))
	_info_upgrade.pressed.connect(_on_upgrade_pressed)
	box.add_child(_info_upgrade)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	_info_move = UiTheme.icon_button("\ue89f", "Déplacer", 20)
	_info_move.pressed.connect(func() -> void:
		var b := _selected
		show_building(null)
		if is_instance_valid(b):
			controller.start_move(b))
	actions.add_child(_info_move)
	_info_destroy = UiTheme.icon_button(UiTheme.I_BULLDOZER, "Démolir", 20)
	_info_destroy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_destroy.pressed.connect(_on_destroy_pressed)
	actions.add_child(_info_destroy)
	var close := UiTheme.icon_button(UiTheme.I_CLOSE, "", 22)
	close.pressed.connect(func() -> void: show_building(null))
	actions.add_child(close)


func _build_staff_panel() -> void:
	var box := VBoxContainer.new()
	_staff_panel = _side_panel(box, Control.PRESET_CENTER_RIGHT, 340)
	_panel_title(box, UiTheme.I_STAFF, "Personnel")
	box.add_child(_wrap_label("Le personnel circule sur les allées. Salaires payés chaque jour.", 14, UiTheme.MUTED))
	for role in [Staff.Role.CLEANER, Staff.Role.MECHANIC, Staff.Role.KEEPER, Staff.Role.SECURITY, Staff.Role.ENTERTAINER]:
		var r: Staff.Role = role
		var info: Dictionary = Catalog.STAFF[Staff.role_key(r)]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 12))
		box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var role_col: Color = {Staff.Role.CLEANER: Color("0984e3"), Staff.Role.MECHANIC: Color("ff7675"), Staff.Role.KEEPER: Color("6ab04c"),
			Staff.Role.SECURITY: Color("a4b0be"), Staff.Role.ENTERTAINER: Color("e17055")}[r]
		row.add_child(UiTheme.icon(info.icon, 30, role_col))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UiTheme.label(info.name, 16, UiTheme.TEXT, true))
		col.add_child(UiTheme.label("%d $ / jour" % info.salary, 13, UiTheme.MUTED))
		_small_icon_btn(row, UiTheme.I_REMOVE, func() -> void: world.fire(r))
		var count := UiTheme.label("0", 20, UiTheme.TEXT, true)
		count.custom_minimum_size.x = 28
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count)
		_staff_counts[r] = count
		_small_icon_btn(row, UiTheme.I_ADD, func() -> void:
			world.hire(r)
			GameState.notify.emit("%s embauché" % info.name))
	box.add_child(UiTheme.label("Gestion automatique", 17, UiTheme.TEXT, true))
	var hire_toggle := CheckButton.new()
	hire_toggle.text = "Embaucher le personnel nécessaire"
	hire_toggle.button_pressed = GameState.auto_hire
	hire_toggle.focus_mode = Control.FOCUS_NONE
	hire_toggle.add_theme_font_size_override("font_size", 15)
	hire_toggle.toggled.connect(func(on: bool) -> void: GameState.auto_hire = on)
	box.add_child(hire_toggle)
	var repair_toggle := CheckButton.new()
	repair_toggle.text = "Réparer les pannes automatiquement"
	repair_toggle.button_pressed = GameState.auto_repair
	repair_toggle.focus_mode = Control.FOCUS_NONE
	repair_toggle.add_theme_font_size_override("font_size", 15)
	repair_toggle.toggled.connect(func(on: bool) -> void: GameState.auto_repair = on)
	box.add_child(repair_toggle)
	_staff_panel.visibility_changed.connect(func() -> void:
		hire_toggle.set_pressed_no_signal(GameState.auto_hire)
		repair_toggle.set_pressed_no_signal(GameState.auto_repair))
	var close := UiTheme.icon_button(UiTheme.I_CLOSE, "Fermer", 20)
	close.pressed.connect(func() -> void: _open_panel(null))
	box.add_child(close)


func _build_menu() -> void:
	var box := VBoxContainer.new()
	_menu = _side_panel(box, Control.PRESET_TOP_RIGHT, 260)
	_menu.position.y = 66
	_panel_title(box, UiTheme.I_MENU, "Menu")
	var save := UiTheme.icon_button("", "Sauvegarder", 20)
	save.pressed.connect(func() -> void:
		save_requested.emit()
		_open_panel(null))
	box.add_child(save)
	_new_game_btn = UiTheme.icon_button("", "Recommencer", 20)
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	box.add_child(_new_game_btn)
	var mission_btn := UiTheme.icon_button(UiTheme.I_FLAG, "Fiche de mission", 20)
	mission_btn.visible = Objectives.in_mission()
	mission_btn.pressed.connect(func() -> void:
		_open_panel(null)
		show_briefing(Objectives.mission, true))
	box.add_child(mission_btn)
	var home := UiTheme.icon_button(UiTheme.I_HOME, "Menu principal", 20)
	home.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(home)
	box.add_child(HSeparator.new())
	box.add_child(SettingsView.new())
	var close := UiTheme.icon_button(UiTheme.I_CLOSE, "Fermer", 20)
	close.pressed.connect(func() -> void: _open_panel(null))
	box.add_child(close)


func _build_dashboard() -> void:
	# Fond assombri qui bloque le jeu
	_dash = ColorRect.new()
	(_dash as ColorRect).color = Color(0, 0, 0, 0.55)
	_dash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dash.visible = false
	_dash.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_open_panel(null))
	_root.add_child(_dash)
	_panels.append(_dash)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_top = 24
	panel.offset_bottom = -24
	_dash.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(_margin(col, 10))

	# En-tête : titre, note, onglets, fermer
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	head.add_child(UiTheme.icon(UiTheme.I_STATS, 30, UiTheme.ACCENT))
	head.add_child(UiTheme.label("Tableau de bord", 24, UiTheme.TEXT, true))
	_dash_stars = UiTheme.icon("", 26, UiTheme.ACCENT)
	head.add_child(_dash_stars)
	_dash_pop = UiTheme.label("", 15, UiTheme.MUTED)
	head.add_child(_dash_pop)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close := UiTheme.icon_button(UiTheme.I_CLOSE, "", 24)
	close.pressed.connect(func() -> void: _open_panel(null))
	head.add_child(close)
	# Onglets sur leur propre rangée (défilante sur petit écran)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(ScrollStrip.new(tabs, 46, false))
	for t in [["gauges", (ParkRatings.GAUGES.values()[0] as Dictionary).icon, "Jauges"], ["finances", UiTheme.I_MONEY, "Finances"],
			["charts", "\ue6e1", "Graphiques"], ["reviews", UiTheme.I_STAR, "Avis"], ["marketing", "\ue8d2", "Marketing"],
			["bank", "\ue84f", "Banque"], ["research", "\uea4b", "Recherche"]]:
		var page: String = t[0]
		var b := UiTheme.icon_button(t[1], t[2], 20)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: _show_dash_page(page))
		tabs.add_child(b)
		_dash_tabs[page] = b

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(pages)

	# --- Page Jauges
	var gp := HBoxContainer.new()
	gp.set_anchors_preset(Control.PRESET_FULL_RECT)
	gp.add_theme_constant_override("separation", 18)
	pages.add_child(gp)
	_dash_pages["gauges"] = gp
	var gscroll := ScrollContainer.new()
	gscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gscroll.size_flags_stretch_ratio = 1.3
	gscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gp.add_child(gscroll)
	var glist := VBoxContainer.new()
	glist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glist.add_theme_constant_override("separation", 6)
	gscroll.add_child(glist)
	for key in ParkRatings.GAUGES:
		_gauge_rows[key] = _make_gauge_row(glist, key)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	gp.add_child(right)
	var todo_head := HBoxContainer.new()
	right.add_child(todo_head)
	todo_head.add_child(UiTheme.icon(UiTheme.I_IDEA, 22, UiTheme.ACCENT))
	todo_head.add_child(UiTheme.label("Ce qui manque à votre parc", 18, UiTheme.TEXT, true))
	var ascroll := ScrollContainer.new()
	ascroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ascroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(ascroll)
	_advice_box = VBoxContainer.new()
	_advice_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_advice_box.add_theme_constant_override("separation", 6)
	ascroll.add_child(_advice_box)

	# Prix d'entrée
	var fee_card := PanelContainer.new()
	fee_card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 12))
	right.add_child(fee_card)
	var fee_row := HBoxContainer.new()
	fee_row.add_theme_constant_override("separation", 6)
	fee_card.add_child(fee_row)
	fee_row.add_child(UiTheme.icon(UiTheme.I_TICKET, 22, UiTheme.ACCENT))
	var fee_col := VBoxContainer.new()
	fee_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fee_row.add_child(fee_col)
	fee_col.add_child(UiTheme.label("Entrée du parc", 15, UiTheme.TEXT, true))
	_fee_hint = UiTheme.label("", 12, UiTheme.MUTED)
	fee_col.add_child(_fee_hint)
	_small_icon_btn(fee_row, UiTheme.I_REMOVE, func() -> void: GameState.change_fee(-1))
	_fee_label = UiTheme.label("", 20, UiTheme.TEXT, true)
	_fee_label.custom_minimum_size.x = 50
	_fee_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fee_row.add_child(_fee_label)
	_small_icon_btn(fee_row, UiTheme.I_ADD, func() -> void: GameState.change_fee(1))

	# --- Page Finances
	var fscroll := ScrollContainer.new()
	fscroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	fscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(fscroll)
	_dash_pages["finances"] = fscroll
	_fin_grid = GridContainer.new()
	_fin_grid.columns = 3
	_fin_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fin_grid.add_theme_constant_override("h_separation", 40)
	_fin_grid.add_theme_constant_override("v_separation", 6)
	fscroll.add_child(_fin_grid)

	# --- Page Avis (façon Google) : note + répartition + plaintes à gauche, commentaires à droite
	var rp := HBoxContainer.new()
	rp.set_anchors_preset(Control.PRESET_FULL_RECT)
	rp.add_theme_constant_override("separation", 18)
	pages.add_child(rp)
	_dash_pages["reviews"] = rp
	_build_extra_pages(pages)
	var rleft := VBoxContainer.new()
	rleft.custom_minimum_size.x = 330
	rleft.add_theme_constant_override("separation", 6)
	rp.add_child(rleft)
	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 12)
	rleft.add_child(score_row)
	_review_score = UiTheme.label("–", 56, UiTheme.TEXT, true)
	score_row.add_child(_review_score)
	var score_col := VBoxContainer.new()
	score_col.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_child(score_col)
	_review_stars = UiTheme.icon("", 24, UiTheme.ACCENT)
	score_col.add_child(_review_stars)
	_review_count = UiTheme.label("", 14, UiTheme.MUTED)
	score_col.add_child(_review_count)
	for i in range(5, 0, -1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		rleft.add_child(row)
		row.add_child(UiTheme.label(str(i), 14, UiTheme.MUTED))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.ACCENT, 5))
		row.add_child(bar)
		_review_bars.push_front(bar) # index 0 = 1 étoile
	rleft.add_child(UiTheme.label("Plaintes fréquentes", 16, UiTheme.TEXT, true))
	_complaints_box = VBoxContainer.new()
	_complaints_box.add_theme_constant_override("separation", 4)
	rleft.add_child(_complaints_box)
	var rscroll := ScrollContainer.new()
	rscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(rscroll)
	_reviews_list = VBoxContainer.new()
	_reviews_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reviews_list.add_theme_constant_override("separation", 8)
	rscroll.add_child(_reviews_list)

	_show_dash_page("gauges")


func _make_gauge_row(parent: Node, key: String) -> Dictionary:
	var g: Dictionary = ParkRatings.GAUGES[key]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BG_LIGHT, 0.7), 10))
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var ic := UiTheme.icon(g.icon, 26)
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var name_l := UiTheme.label(g.label, 16, UiTheme.TEXT, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	var value := UiTheme.label("", 16, UiTheme.TEXT, true)
	top.add_child(value)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	var fill := UiTheme.box(UiTheme.GOOD, 5)
	bar.add_theme_stylebox_override("fill", fill)
	col.add_child(bar)
	var help := UiTheme.label(g.help, 12, UiTheme.MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(help)
	return {"bar": bar, "fill": fill, "value": value, "icon": ic}


func _build_dialog() -> void:
	_dialog = ColorRect.new()
	(_dialog as ColorRect).color = Color(0, 0, 0, 0.5)
	_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.visible = false
	_root.add_child(_dialog)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(_margin(box, 18))
	var icon := UiTheme.icon(UiTheme.I_TROPHY, 48, UiTheme.ACCENT)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(icon)
	_dialog_title = UiTheme.label("", 26, UiTheme.TEXT, true)
	_dialog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dialog_title)
	_dialog_body = _wrap_label("", 17, UiTheme.MUTED)
	_dialog_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dialog_body)
	var ok := UiTheme.icon_button(UiTheme.I_CHECK, "C'est parti !", 22)
	ok.custom_minimum_size.y = 52
	ok.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, 14, UiTheme.ACCENT_DARK, 2))
	_set_button_content_color(ok, UiTheme.BG)
	ok.pressed.connect(func() -> void: _dialog.visible = false)
	box.add_child(ok)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.position.y = 112
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BG, 0.92), 22, UiTheme.ACCENT, 2, 8))
	_toast_panel.visible = false
	_root.add_child(_toast_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_toast_panel.add_child(row)
	row.add_child(UiTheme.icon(UiTheme.I_INFO, 22, UiTheme.ACCENT))
	_toast = UiTheme.label("", 17, UiTheme.TEXT, true)
	row.add_child(_toast)


# =====================================================================================
# Panneaux
# =====================================================================================

func _side_panel(content: VBoxContainer, preset: Control.LayoutPreset, width: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(preset)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_RIGHT else Control.GROW_DIRECTION_END
	p.position.x -= 12
	p.custom_minimum_size = Vector2(width, 0)
	p.visible = false
	content.add_theme_constant_override("separation", 10)
	p.add_child(_margin(content, 6))
	_root.add_child(p)
	_panels.append(p)
	return p


func _open_panel(p: Control) -> void:
	for other in _panels:
		other.visible = other == p
	if p != _info and is_instance_valid(_selected):
		_selected.selected = false
		_selected = null
	if p != _menu:
		_confirm_new = false
		_set_btn_text(_new_game_btn, "Recommencer")
	_update_stats()


func _toggle_panel(p: Control) -> void:
	_open_panel(null if p.visible else p)


func _show_dash_page(page: String) -> void:
	for k in _dash_pages:
		_dash_pages[k].visible = k == page
		_dash_tabs[k].button_pressed = k == page
	_update_stats()


func _select_category(cat: BuildingData.Category, from_user := false) -> void:
	# Retoucher l'onglet actif replie/déplie les cartes
	if from_user and cat == _category and _cards_strip.visible:
		_cards_strip.visible = false
	else:
		_cards_strip.visible = true
	_category = cat
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == cat and _cards_strip.visible
	for d: BuildingData in _cards:
		_cards[d].button.visible = d.category == cat
	for id in _animal_cards:
		_animal_cards[id].button.visible = cat == BuildingData.Category.ZOO
	if cat != BuildingData.Category.ZOO:
		_set_pending_animal(&"")
	_cards_strip.reset()
	_update_cards()


func _toggle_tool(tool: String) -> void:
	if tool.begins_with("relief_"):
		var op := tool.trim_prefix("relief_")
		if controller.mode == BuildController.Mode.RELIEF and controller.relief_op == op:
			controller.cancel()
		else:
			controller.select_relief(op)
		return
	var modes := {"path": BuildController.Mode.PATH, "bulldoze": BuildController.Mode.BULLDOZE, "land": BuildController.Mode.LAND}
	if controller.mode == modes[tool]:
		controller.cancel()
	elif tool == "path":
		controller.select_path()
	elif tool == "land":
		controller.select_land()
	else:
		controller.select_bulldoze()


func _on_mode_changed(hint: String) -> void:
	_hint.text = hint
	_hint_panel.visible = hint != ""
	_update_confirm_row()
	_tool_buttons["path"].button_pressed = controller.mode == BuildController.Mode.PATH
	_tool_buttons["bulldoze"].button_pressed = controller.mode == BuildController.Mode.BULLDOZE
	_tool_buttons["land"].button_pressed = controller.mode == BuildController.Mode.LAND
	for op in ["up", "down", "flat"]:
		_tool_buttons["relief_" + op].button_pressed = controller.mode == BuildController.Mode.RELIEF and controller.relief_op == op
	_show_detail(controller.selected_data())


func _on_ghost_changed(shown: bool, valid: bool) -> void:
	_ghost_shown = shown
	_confirm_btn.disabled = not valid
	match controller.mode:
		BuildController.Mode.PLACE:
			_set_btn_text(_confirm_btn, "Construire · %s" % UiTheme.money(controller.pending_cost()))
		BuildController.Mode.MOVE:
			_set_btn_text(_confirm_btn, "Déplacer ici")
		BuildController.Mode.LAND:
			_set_btn_text(_confirm_btn, "Acheter · %s" % UiTheme.money(controller.pending_cost()))
	_update_confirm_row()


func _on_undo_changed(available: bool) -> void:
	_undo_available = available
	_update_confirm_row()


func _update_confirm_row() -> void:
	# En mode construction, la barre Construire / Annuler est TOUJOURS affichée ;
	# "Construire" reste grisé tant qu'aucun aperçu n'est posé.
	var building_mode := controller.mode in [BuildController.Mode.PLACE, BuildController.Mode.MOVE, BuildController.Mode.LAND]
	_confirm_btn.visible = building_mode
	_cancel_btn.visible = building_mode
	_rotate_btn.visible = controller.mode in [BuildController.Mode.PLACE, BuildController.Mode.MOVE]
	_undo_btn.visible = _undo_available
	_confirm_row.visible = building_mode or _undo_available
	if building_mode and not _ghost_shown:
		_confirm_btn.disabled = true
		match controller.mode:
			BuildController.Mode.PLACE:
				_set_btn_text(_confirm_btn, "Construire · %s" % UiTheme.money(controller.pending_cost()))
			BuildController.Mode.LAND:
				_set_btn_text(_confirm_btn, "Choisissez une parcelle")
	_confirm_row.reset_size()
	_layout_bottom_overlays()


## Garde la barre Construire et l'aide toujours à l'écran, juste au-dessus de la
## barre du bas, quelle que soit la taille de l'écran.
func _layout_bottom_overlays() -> void:
	if _root == null or _bottom == null:
		return
	var screen := _root.size
	var bar_top := _bottom.position.y if _bottom.visible else screen.y
	if bar_top <= 0.0 or bar_top > screen.y:
		bar_top = screen.y - _bottom.get_combined_minimum_size().y
	var y := bar_top - 10.0
	if _confirm_row.visible:
		var sz := _confirm_row.get_combined_minimum_size()
		_confirm_row.size = sz
		_confirm_row.position = Vector2(clampf((screen.x - sz.x) * 0.5, 0.0, maxf(0.0, screen.x - sz.x)), y - sz.y)
		y -= sz.y + 8.0
	if _hint_panel.visible:
		var hs := _hint_panel.get_combined_minimum_size()
		_hint_panel.size = hs
		_hint_panel.position = Vector2((screen.x - hs.x) * 0.5, y - hs.y)


## Fiche descriptive d'un bâtiment (survol ou placement)
func _show_detail(d: BuildingData) -> void:
	if d == null:
		_detail_panel.visible = false
		return
	_detail_panel.visible = true
	_detail_icon.text = d.icon
	_detail_icon.add_theme_color_override("font_color", d.category_color())
	_detail_title.text = d.display_name
	_detail_body.text = d.description if d.description != "" else _default_description(d)
	var lines: PackedStringArray = []
	lines.append("%s · %d×%d cases" % [d.category_label(), d.size.x, d.size.y])
	if d.is_ride():
		lines.append("Divertissement +%d · %d places · gratuit" % [int(d.appeal), d.capacity])
	elif d.sells():
		lines.append("Vend %d $ · %d client(s) à la fois" % [d.ticket_price, d.capacity])
	elif d.kind == BuildingData.Kind.DECOR:
		lines.append("Beauté +%d" % int(d.appeal))
	var eff := _effects_text(d)
	if eff != "":
		lines.append(eff)
	lines.append("Coût %s · entretien %d $/jour" % [UiTheme.money(d.cost), d.upkeep])
	if d.intensity > 0.0:
		lines.append("Plaisir %s/10 · Intensité %s/10 · Nausée %s/10" % [_n10(d.excitement), _n10(d.intensity), _n10(d.nausea)])
		lines.append("Familles ≤ 5, seniors ≤ 3,5, ados : 4 à 10")
	if d.theme != &"":
		lines.append("Thème %s : +10 %% d'attrait aux attractions à moins de 4 cases (max +30 %%)" % Catalog.THEME_NAMES[d.theme])
	if d.is_enclosure():
		lines.append("Construisez l'enclos, choisissez son sol puis achetez des animaux (onglet Zoo).")
	if not Progress.is_unlocked(d):
		lines.append("À débloquer dans la Boutique : %d tickets d'or" % Progress.price_of(d))
	_detail_stats.text = "\n".join(lines)
	_detail_panel.reset_size()
	var bar_h := _bottom.size.y if _bottom.size.y > 0 else 220.0
	_detail_panel.position.y = _root.size.y - bar_h - 20 - _detail_panel.get_combined_minimum_size().y


func _default_description(d: BuildingData) -> String:
	match d.category:
		BuildingData.Category.DECOR:
			return "Embellit le parc : remplit la jauge Beauté."
		BuildingData.Category.SERVICE:
			return "Service pour le confort des visiteurs."
	return ""


func _on_new_game_pressed() -> void:
	if not _confirm_new:
		_confirm_new = true
		_set_btn_text(_new_game_btn, "Sûr ? Le parc sera effacé")
		return
	new_game_requested.emit()


# --- Panneau bâtiment ------------------------------------------------------------------

func show_building(b: Building) -> void:
	if is_instance_valid(_selected):
		_selected.selected = false
	_selected = b
	_confirm_destroy = false
	if b == null:
		if _info.visible:
			_open_panel(null)
		return
	if _pending_animal != &"" and b.data.is_enclosure():
		world.add_animal(b, _pending_animal)
	_clear_visitor()
	_open_panel(_info)
	_selected = b
	b.selected = true
	var d := b.data
	_info_header.add_theme_stylebox_override("panel", UiTheme.box(d.category_color(), 12))
	_info_icon.text = d.icon
	_info_title.text = d.display_name
	_info_cat.text = d.category_label()
	_info_price_row.visible = d.sells()
	_info_cond_row.visible = b.can_break()
	_rebuild_zoo_box()
	_refresh_info()


func _refresh_info() -> void:
	if not _info.visible:
		return
	if not is_instance_valid(_selected):
		show_building(null)
		return
	var b := _selected
	var d := b.data
	for c in _info_body.get_children():
		c.queue_free()
	_refresh_zoo_box()
	if d.description != "":
		_info_body.add_child(_wrap_label(d.description, 14, UiTheme.MUTED))
	if b.level > 1:
		_info_line(UiTheme.I_STAR, "Niveau %d / %d" % [b.level, Building.MAX_LEVEL], UiTheme.ACCENT)
	if d.kind == BuildingData.Kind.DECOR:
		_info_line(UiTheme.I_STAR, "Beauté +%d" % int(b.appeal()))
	elif d.bin_radius > 0:
		_info_line("", "Couvre les allées sur %d cases" % d.bin_radius)
	else:
		if b.broken:
			_info_line(UiTheme.I_WARNING, "EN PANNE", UiTheme.BAD)
		elif d.is_ride() and not d.is_enclosure():
			_info_line(UiTheme.I_PLAY, tr("En marche" if b.running else "En attente") + tr(" · %d/%d à bord") % [b.riders.size(), b.capacity()])
		if not d.is_enclosure():
			_info_line(UiTheme.I_PEOPLE, "File d'attente : %d/%d" % [b.queue.size(), d.max_queue])
		_info_line(UiTheme.I_HAPPY, ("Visiteurs venus : %d" if d.is_enclosure() else "Clients servis : %d") % b.total_riders)
		if d.is_enclosure():
			if b.animals.is_empty():
				_info_line(UiTheme.I_WARNING, "Enclos vide : ajoutez des animaux", UiTheme.ACCENT)
			else:
				_info_line(UiTheme.I_PETS, "Bien-être des animaux : %d %%" % int(b.welfare), ParkRatings.color_for(b.welfare))
				_info_line("", "Place : %d / %d cases" % [b.space_used(), b.space_total()],
					UiTheme.BAD if b.space_used() > b.space_total() else UiTheme.TEXT)
				_info_line("", "Nourriture : %d $/jour · gamelle %d %%" % [b.food_cost(), int(b.fed)], UiTheme.MUTED)
			_info_line("", "Entretien de l'enclos : %d $/jour (%d cases × %d $, sol %s)" % [b.pen_upkeep(), b.space_total(),
				int(Animals.HABITATS[b.habitat].cell_cost), Animals.HABITATS[b.habitat].label.to_lower()], UiTheme.MUTED)
			_info_line("", "Coût total : %d $/jour" % b.daily_cost(), UiTheme.ACCENT)
			for prob in b.problems.slice(0, 3):
				_info_line(UiTheme.I_CLOSE, prob, UiTheme.BAD)
		if d.is_ride() and not (d.is_enclosure() and b.animals.is_empty()):
			_info_line("", "Divertissement +%d (gratuit)" % int(b.appeal()), d.category_color())
		if d.intensity > 0.0:
			_info_line("\ue1b0", "Plaisir %s · Intensité %s · Nausée %s" % [_n10(d.excitement), _n10(d.intensity), _n10(d.nausea)],
				UiTheme.BAD if d.intensity >= 7.5 else (UiTheme.ACCENT if d.intensity >= 4.5 else UiTheme.GOOD))
		if d.is_ride() and b.theme_bonus > 0.0:
			_info_line("\ue3ae", "Zone %s : attrait +%d %%" % [Catalog.THEME_NAMES[b.theme_name], int(b.theme_bonus * 100)], UiTheme.GOOD)
		if b.vandalized:
			_info_line(UiTheme.I_WARNING, "Vandalisé : un mécanicien va le réparer", UiTheme.BAD)
		if d.sells():
			_info_line(UiTheme.I_MONEY, "Recettes : %s" % UiTheme.money(b.total_revenue), UiTheme.MONEY)
		var effects := "" if d.is_enclosure() else _effects_text(d)
		if effects != "":
			_info_line(UiTheme.I_CHECK, effects)
		if world.access_cells(b).is_empty():
			_info_line(UiTheme.I_WARNING, "Pas relié à un chemin !", UiTheme.BAD)
	if not d.is_enclosure():
		_info_line(UiTheme.I_TRENDING_DOWN, "Entretien : %d $/jour" % b.upkeep(), UiTheme.MUTED)

	_info_price.text = "%d $" % b.ticket_price
	var vf := b.value_factor()
	_info_price.add_theme_color_override("font_color", UiTheme.BAD if vf < 0.7 else (UiTheme.ACCENT if vf < 1.0 else UiTheme.GOOD))
	_info_price_hint.text = "conseillé %d $" % b.fair_price()
	_info_cond_bar.value = b.condition
	_info_cond_fill.bg_color = ParkRatings.color_for(b.condition)
	_info_repair.visible = b.can_break() and b.condition < 100.0
	_set_btn_text(_info_repair, "Réparer · %s" % UiTheme.money(b.repair_cost()))
	_info_upgrade.visible = b.can_upgrade()
	if b.can_upgrade():
		_set_btn_text(_info_upgrade, "Améliorer niv. %d · %s" % [b.level + 1, UiTheme.money(b.upgrade_cost())])
		_info_upgrade.disabled = not GameState.can_afford(b.upgrade_cost())
	if not _confirm_destroy:
		_set_btn_text(_info_destroy, "Démolir +%s" % UiTheme.money(b.total_invested() / 2))
	_fit_info.call_deferred()


func _fit_info() -> void:
	var h := _info_content.get_combined_minimum_size().y
	var max_h := _root.size.y - _info.position.y - 30.0
	_info_scroll.custom_minimum_size.y = minf(h, max_h)
	_info.reset_size()


func _info_line(code: String, text: String, color := UiTheme.TEXT) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UiTheme.icon(code, 18, Color(color, 0.8)))
	var l := UiTheme.label(text, 15, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 220
	row.add_child(l)
	_info_body.add_child(row)


func _effects_text(d: BuildingData) -> String:
	var parts: PackedStringArray = []
	if d.hunger_relief > 0: parts.append(tr("Faim").to_lower())
	if d.thirst_relief > 0: parts.append(tr("Soif").to_lower())
	if d.bladder_relief > 0: parts.append(tr("Toilettes").to_lower())
	if d.fatigue_relief > 0: parts.append(tr("Fatigue").to_lower())
	return "" if parts.is_empty() else tr("Soulage : ") + ", ".join(parts)


func _change_price(delta_price: int) -> void:
	if is_instance_valid(_selected):
		_selected.change_price(delta_price)
		_refresh_info()


func _on_upgrade_pressed() -> void:
	if is_instance_valid(_selected) and world.upgrade_building(_selected):
		GameState.notify.emit("%s amélioré au niveau %d !" % [_selected.data.display_name, _selected.level])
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
		_set_btn_text(_info_destroy, "Confirmer ?")
		return
	var b := _selected
	show_building(null)
	world.demolish(b)


# =====================================================================================
# Rafraîchissement
# =====================================================================================

func _update_stats() -> void:
	_money.text = UiTheme.money(GameState.money)
	_money.add_theme_color_override("font_color", UiTheme.BAD if GameState.money < 0 else UiTheme.TEXT)
	if GameState.money < 0:
		_money.tooltip_text = "Dans le rouge : faillite dans %d jour(s)" % (GameState.BANKRUPT_DAYS - GameState.days_in_red)
	_money.add_theme_color_override("font_color", UiTheme.BAD if GameState.money < 0 else UiTheme.TEXT)
	var net := GameState.net_yesterday()
	_money_delta.text = ("+" if net >= 0 else "") + "%d/j" % net
	_money_delta.add_theme_color_override("font_color", UiTheme.MONEY if net >= 0 else UiTheme.BAD)
	_visitors.text = "%d / %d" % [GameState.visitors_in_park, world.max_visitors()]
	_stars.text = UiTheme.stars_text(GameState.stars())
	_pop.text = "%d" % int(GameState.popularity)
	if Objectives.in_mission():
		_day.text = "%s · J%d/%d" % [GameState.weekday_name(true), GameState.day, int(Objectives.mission.days)]
	else:
		_day.text = "%s · Jour %d" % [GameState.weekday_name(true), GameState.day]
	var wi := GameState.weather_info()
	_weather_icon.text = wi.icon
	_weather_icon.add_theme_color_override("font_color", wi.color)
	_tokens_label.text = str(Progress.tokens)
	_update_mission_goals()
	_day_bar.value = GameState.day_progress()
	for spd in _speed_buttons:
		_speed_buttons[spd].button_pressed = is_equal_approx(spd, GameState.speed)
	_objective.text = Objectives.current_text()
	_update_cards()
	_refresh_info()
	if _staff_panel.visible:
		for r in _staff_counts:
			_staff_counts[r].text = str(world.staff_count(r))
	if _dash.visible:
		_refresh_dashboard()


func _update_cards() -> void:
	for id in _animal_cards:
		var ac: Dictionary = _animal_cards[id]
		if not ac.button.visible:
			continue
		var info := Animals.info(id)
		var locked := not Progress.is_animal_unlocked(id)
		ac.lock.visible = locked
		ac.price.text = ("%d · Boutique" % Animals.token_price(id)) if locked else UiTheme.money(int(info.price))
		ac.price.add_theme_color_override("font_color",
			UiTheme.ACCENT if locked else (UiTheme.MONEY if GameState.can_afford(int(info.price)) else UiTheme.BAD))
		ac.button.modulate = Color(1, 1, 1, 0.6) if locked else Color.WHITE
		ac.button.add_theme_stylebox_override("normal",
			UiTheme.box(UiTheme.BG_LIGHT.lightened(0.15), 12, UiTheme.ACCENT, 3) if _pending_animal == id else UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.BORDER, 2))
	for d: BuildingData in _cards:
		var c: Dictionary = _cards[d]
		if not c.button.visible:
			continue
		var locked := not Progress.is_unlocked(d)
		c.lock.visible = locked
		c.price.text = ("%d · Boutique" % Progress.price_of(d)) if locked else UiTheme.money(d.cost)
		c.price.add_theme_color_override("font_color",
			UiTheme.ACCENT if locked else (UiTheme.MONEY if GameState.can_afford(d.cost) else UiTheme.BAD))
		c.button.modulate = Color(1, 1, 1, 0.6) if locked else Color.WHITE
		var active := controller.selected_data() == d
		c.button.add_theme_stylebox_override("normal",
			UiTheme.box(UiTheme.BG_LIGHT.lightened(0.15), 12, UiTheme.ACCENT, 3) if active else UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.BORDER, 2))


func _refresh_dashboard() -> void:
	_dash_stars.text = UiTheme.stars_text(GameState.stars())
	_dash_pop.text = "Popularité %d (cible %d) · %d visiteurs" % [int(GameState.popularity), int(GameState.popularity_target()), GameState.visitors_in_park]
	if _dash_pages.gauges.visible:
		for key in _gauge_rows:
			var row: Dictionary = _gauge_rows[key]
			var v := GameState.rating(key)
			var col := ParkRatings.color_for(v)
			row.bar.value = v
			row.fill.bg_color = col
			row.value.text = "%d" % int(v)
			row.value.add_theme_color_override("font_color", col)
			row.icon.add_theme_color_override("font_color", col)
		for c in _advice_box.get_children():
			c.queue_free()
		if GameState.advice.is_empty():
			_advice_box.add_child(_advice_card(UiTheme.I_CHECK, "Tout va bien ! Agrandissez le parc pour attirer plus de monde.", UiTheme.GOOD))
		for a in GameState.advice.slice(0, 6):
			var g: Dictionary = ParkRatings.GAUGES[a.gauge]
			_advice_box.add_child(_advice_card(g.icon, a.text, ParkRatings.color_for(GameState.rating(a.gauge))))
		_fee_label.text = "%d $" % GameState.entry_fee
		var fair := GameState.fair_entry_fee()
		_fee_hint.text = "Juste prix selon votre parc : %d $" % fair
		_fee_label.add_theme_color_override("font_color", UiTheme.BAD if GameState.entry_fee > fair else UiTheme.GOOD)
	elif _dash_pages.finances.visible:
		_refresh_finances()
	elif _dash_pages.charts.visible:
		_refresh_charts()
	elif _dash_pages.marketing.visible:
		_refresh_marketing()
	elif _dash_pages.bank.visible:
		_refresh_bank()
	elif _dash_pages.research.visible:
		_refresh_research()
	else:
		_refresh_reviews()


func _advice_card(code: String, text: String, color: Color) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(color, 0.14), 10, Color(color, 0.5), 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	row.add_child(UiTheme.icon(code, 22, color))
	var l := _wrap_label(text, 14, UiTheme.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return card


func _refresh_finances() -> void:
	for c in _fin_grid.get_children():
		c.queue_free()
	_fin_grid.add_child(UiTheme.label("", 15))
	_fin_grid.add_child(UiTheme.label("Aujourd'hui", 15, UiTheme.MUTED, true))
	_fin_grid.add_child(UiTheme.label("Hier", 15, UiTheme.MUTED, true))
	for k in GameState.INCOME_LABELS:
		_fin_row(GameState.INCOME_LABELS[k], GameState.income_today.get(k, 0), GameState.income_yesterday.get(k, 0), UiTheme.MONEY, "+")
	for k in GameState.EXPENSE_LABELS:
		_fin_row(GameState.EXPENSE_LABELS[k], GameState.expense_today.get(k, 0), GameState.expense_yesterday.get(k, 0), UiTheme.BAD, "-")
	var today := GameState.total(GameState.income_today) - GameState.total(GameState.expense_today)
	_fin_row("Bénéfice", today, GameState.net_yesterday(), UiTheme.ACCENT, "", true)


func _fin_row(title: String, today: int, yesterday: int, color: Color, prefix: String, bold := false) -> void:
	_fin_grid.add_child(UiTheme.label(title, 16, UiTheme.TEXT, bold))
	for v in [today, yesterday]:
		var txt := "—" if v == 0 and prefix != "" else prefix + UiTheme.money(v)
		_fin_grid.add_child(UiTheme.label(txt, 16, color if v != 0 else UiTheme.MUTED, bold))


func _refresh_reviews() -> void:
	var score := GameState.review_score()
	_review_score.text = ("%.1f" % score).replace(".", ",") if GameState.review_count > 0 else "–"
	_review_stars.text = UiTheme.stars_text(round(score * 2.0) / 2.0)
	_review_count.text = "%d avis" % GameState.review_count
	var dist := GameState.review_distribution()
	var total := maxi(1, GameState.reviews.size())
	for i in 5:
		_review_bars[i].value = 100.0 * dist[i] / total

	for c in _complaints_box.get_children():
		c.queue_free()
	var top := GameState.top_complaints(5)
	if top.is_empty():
		_complaints_box.add_child(UiTheme.label("Aucune, bravo !", 14, UiTheme.GOOD))
	for c in top:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_complaints_box.add_child(row)
		row.add_child(UiTheme.icon(UiTheme.I_SAD, 18, UiTheme.BAD))
		var l := UiTheme.label("%s ×%d" % [GameState.COMPLAINT_LABELS.get(c[0], c[0]), c[1]], 14)
		row.add_child(l)

	if not _reviews_dirty:
		return
	_reviews_dirty = false
	for c in _reviews_list.get_children():
		c.queue_free()
	if GameState.reviews.is_empty():
		_reviews_list.add_child(UiTheme.label("Pas encore d'avis : attendez que des visiteurs repartent.", 15, UiTheme.MUTED))
	for r in GameState.reviews.slice(0, 25):
		_reviews_list.add_child(_review_card(r))


func _review_card(r: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 12))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var prof: Dictionary = Visitor.PROFILES.get(r.get("profile", "famille"), Visitor.PROFILES.famille)
	# Avatar : initiale dans une pastille de couleur
	var avatar := PanelContainer.new()
	avatar.add_theme_stylebox_override("panel", UiTheme.box(prof.color, 16))
	avatar.custom_minimum_size = Vector2(32, 32)
	var initial := UiTheme.label(String(r.name).substr(0, 1), 16, UiTheme.BG, true)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar.add_child(initial)
	head.add_child(avatar)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", -2)
	head.add_child(who)
	who.add_child(UiTheme.label(r.name, 15, UiTheme.TEXT, true))
	who.add_child(UiTheme.label("%s · jour %d" % [prof.label, int(r.get("day", 1))], 12, UiTheme.MUTED))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(UiTheme.icon(UiTheme.stars_text(r.stars), 18, UiTheme.ACCENT))
	var t := _wrap_label(r.text, 14, UiTheme.TEXT)
	col.add_child(t)
	return card


func _build_review_popup() -> void:
	_popup = PanelContainer.new()
	_popup.position = Vector2(10, 110)
	_popup.custom_minimum_size.x = 300
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.add_theme_stylebox_override("panel", UiTheme.box(Color(1, 1, 1, 0.96), 16, Color(0, 0, 0, 0.1), 1, 8))
	_popup.visible = false
	_popup.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_open_panel(_dash)
			_show_dash_page("reviews"))
	_root.add_child(_popup)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_popup.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	head.add_child(UiTheme.icon("\uf054", 18, Color("4285f4")))
	_popup_name = UiTheme.label("", 14, Color("202124"), true)
	head.add_child(_popup_name)
	_popup_stars = UiTheme.icon("", 15, Color("fbbc04"))
	head.add_child(_popup_stars)
	_popup_text = UiTheme.label("", 13, Color("3c4043"))
	_popup_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_text.custom_minimum_size.x = 280
	col.add_child(_popup_text)


func _on_review_added(r: Dictionary) -> void:
	_reviews_dirty = true
	# Une bulle de temps en temps, pas à chaque avis
	var now := Time.get_ticks_msec()
	if now - _last_popup_ms < 40000 or _dash.visible:
		return
	_last_popup_ms = now
	_popup_name.text = r.name
	_popup_stars.text = UiTheme.stars_text(r.stars)
	_popup_text.text = r.text
	_popup_time = 6.0
	_popup.modulate.a = 1.0
	_popup.visible = true
	_popup.reset_size()


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_time = 3.0
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true
	# Recentre (la taille change avec le texte)
	_toast_panel.reset_size()
	_toast_panel.position.x = (_root.size.x - _toast_panel.get_combined_minimum_size().x) * 0.5


# =====================================================================================
# Petites briques
# =====================================================================================

func _margin(child: Control, m := 14) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.add_child(child)
	return mc


func _panel_title(parent: Node, code: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	row.add_child(UiTheme.icon(code, 26, UiTheme.ACCENT))
	row.add_child(UiTheme.label(text, 22, UiTheme.TEXT, true))


func _wrap_label(text: String, size: int, color: Color) -> Label:
	var l := UiTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


func _small_icon_btn(parent: Node, code: String, cb: Callable) -> Button:
	var b := UiTheme.icon_button(code, "", 20)
	b.custom_minimum_size = Vector2(40, 40)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Change le texte d'un bouton UiTheme.icon_button et adapte sa largeur.
func _set_btn_text(b: Button, text: String) -> void:
	var row := b.get_child(0) as HBoxContainer
	var l := row.get_child(1) as Label
	if l.text == text:
		return
	l.text = text
	b.custom_minimum_size.x = row.get_combined_minimum_size().x + 28


func _set_button_content_color(b: Button, color: Color) -> void:
	for c in b.get_child(0).get_children():
		(c as Label).add_theme_color_override("font_color", color)


# =====================================================================================
# Boutique, missions
# =====================================================================================

func _build_shop() -> void:
	_shop = ColorRect.new()
	(_shop as ColorRect).color = Color(0, 0, 0, 0.6)
	_shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop.visible = false
	_root.add_child(_shop)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36 if side in ["left", "right"] else 24)
	_shop.add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	_shop_view = ShopView.new(4)
	_shop_view.closed.connect(func() -> void:
		_shop.visible = false
		_update_cards())
	panel.add_child(_margin(_shop_view, 8))


func open_shop(cat := BuildingData.Category.FAMILY) -> void:
	_open_panel(null)
	controller.cancel()
	_shop.visible = true
	_shop_view.show_category(cat)


func _build_mission_overlay() -> void:
	_mission_overlay = ColorRect.new()
	(_mission_overlay as ColorRect).color = Color(0, 0, 0, 0.6)
	_mission_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mission_overlay.visible = false
	_root.add_child(_mission_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mission_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 22, UiTheme.ACCENT, 3, 16))
	center.add_child(panel)
	_mission_box = VBoxContainer.new()
	_mission_box.add_theme_constant_override("separation", 14)
	panel.add_child(_margin(_mission_box, 22))


func _clear_mission_box() -> void:
	for c in _mission_box.get_children():
		_mission_box.remove_child(c)
		c.queue_free()


## Fiche de mission au début (ou depuis le menu)
func show_briefing(m: Dictionary, reopen := false) -> void:
	_clear_mission_box()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_mission_box.add_child(head)
	head.add_child(UiTheme.icon(UiTheme.I_FLAG, 44, UiTheme.ACCENT))
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 0)
	head.add_child(tcol)
	tcol.add_child(UiTheme.label("MISSION", 15, UiTheme.ACCENT, true))
	tcol.add_child(UiTheme.label(m.name, 30, UiTheme.TEXT, true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, mini(380, int(_root.size.y) - 230))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mission_box.add_child(scroll)
	var brief := MissionView.briefing(m, false)
	brief.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(brief)
	var go := MissionView.big_button(UiTheme.I_PLAY, "Continuer" if reopen else "C'est parti !", UiTheme.GOOD)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(func() -> void: _mission_overlay.visible = false)
	_mission_box.add_child(go)
	_mission_overlay.visible = true


## Écran de victoire (stars > 0) ou de défaite
func show_mission_end(m: Dictionary, stars: int, gained: int, reason := "") -> void:
	_open_panel(null)
	controller.cancel()
	_clear_mission_box()
	var won := stars > 0
	var icon := UiTheme.icon(UiTheme.I_TROPHY if won else UiTheme.I_SAD, 72, UiTheme.ACCENT if won else UiTheme.BAD)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_box.add_child(icon)
	var title_text := "Mission réussie !" if won else "Mission échouée"
	if reason == "faillite":
		title_text = "Faillite !"
	var title := UiTheme.label(title_text, 40, UiTheme.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_box.add_child(title)
	var sub := UiTheme.label(m.get("name", "Jeu libre"), 20, UiTheme.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_box.add_child(sub)
	if not m.is_empty():
		_mission_box.add_child(MissionView.stars_row(stars, 64))
	# Bilan
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 8)
	_mission_box.add_child(stats)
	stats.add_child(MissionView.chip(UiTheme.I_EVENT, ("Jour %d / %d" % [GameState.day, int(m.days)]) if not m.is_empty() else "Jour %d" % GameState.day, Color("feca57")))
	stats.add_child(MissionView.chip(UiTheme.I_PEOPLE, "%d visiteurs" % GameState.visitors_total, Color("74b9ff")))
	stats.add_child(MissionView.chip(UiTheme.I_MONEY, UiTheme.money(GameState.money), UiTheme.MONEY))
	if won:
		var rew := HFlowContainer.new()
		rew.alignment = FlowContainer.ALIGNMENT_CENTER
		rew.add_theme_constant_override("h_separation", 6)
		rew.add_theme_constant_override("v_separation", 6)
		_mission_box.add_child(rew)
		if gained > 0:
			rew.add_child(MissionView.chip(UiTheme.I_TOKEN, "+%d tickets d'or" % gained, UiTheme.ACCENT))
		for id in m.get("unlocks", []):
			var ch := MissionView.unlock_chip(String(id), "Débloqué : ")
			if ch:
				rew.add_child(ch)
		if stars < 3:
			var hint := UiTheme.label("Plus rapide = plus d'étoiles (3 étoiles avant le jour %d)." % int(int(m.days) * 0.5), 15, UiTheme.MUTED)
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_mission_box.add_child(hint)
	elif reason == "faillite":
		var why := UiTheme.label("La caisse est restée dans le rouge %d jours de suite.\nSurveillez l'entretien, les salaires et la nourriture des animaux !" % GameState.BANKRUPT_DAYS, 17, UiTheme.MUTED)
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mission_box.add_child(why)
	else:
		var why := UiTheme.label("La date limite est passée. Objectifs remplis :", 17, UiTheme.MUTED)
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mission_box.add_child(why)
		for st in Objectives.mission_status():
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 6)
			row.add_child(UiTheme.icon(UiTheme.I_CHECK if st.done else UiTheme.I_CLOSE, 20, UiTheme.GOOD if st.done else UiTheme.BAD))
			row.add_child(UiTheme.label("%s (%s)" % [st.text, st.progress], 16, UiTheme.TEXT))
			_mission_box.add_child(row)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	_mission_box.add_child(buttons)
	var home := MissionView.big_button(UiTheme.I_HOME, "Menu", UiTheme.BG_LIGHT, false)
	home.pressed.connect(func() -> void: menu_requested.emit())
	buttons.add_child(home)
	if won:
		var stay := MissionView.big_button(UiTheme.I_PLAY, "Continuer à jouer", UiTheme.BG_LIGHT, false)
		stay.pressed.connect(func() -> void: _mission_overlay.visible = false)
		buttons.add_child(stay)
		if not m.is_empty() and not Campaigns.next_mission(m.id).is_empty():
			var nxt := MissionView.big_button(UiTheme.I_NEXT, "Mission suivante", UiTheme.GOOD)
			nxt.pressed.connect(func() -> void: next_mission_requested.emit())
			buttons.add_child(nxt)
	else:
		var retry := MissionView.big_button(UiTheme.I_REPLAY, "Réessayer" if not m.is_empty() else "Nouvelle partie", UiTheme.ACCENT)
		retry.pressed.connect(func() -> void: new_game_requested.emit())
		buttons.add_child(retry)
	_mission_overlay.visible = true


func _update_mission_goals() -> void:
	if not Objectives.in_mission():
		_mission_goals.visible = false
		return
	_mission_goals.visible = true
	var status := Objectives.mission_status()
	while _mission_goals.get_child_count() < status.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UiTheme.icon("", 18))
		row.add_child(UiTheme.label("", 15, UiTheme.TEXT))
		_mission_goals.add_child(row)
	for i in status.size():
		var st: Dictionary = status[i]
		var row := _mission_goals.get_child(i)
		var ic := row.get_child(0) as Label
		ic.text = UiTheme.I_CHECK if st.done else ""
		ic.add_theme_color_override("font_color", UiTheme.GOOD if st.done else UiTheme.MUTED)
		var l := row.get_child(1) as Label
		l.text = "%s — %s" % [st.text, st.progress] if not st.done else st.text
		l.add_theme_color_override("font_color", UiTheme.GOOD if st.done else UiTheme.TEXT)



# =====================================================================================
# Zoo : gestion d'un enclos (sol et animaux)
# =====================================================================================

## Reconstruit les boutons (sol, animaux) : seulement quand le contenu change,
## pour ne pas recréer les boutons sous le doigt du joueur.
func _rebuild_zoo_box() -> void:
	for c in _zoo_box.get_children():
		_zoo_box.remove_child(c)
		c.queue_free()
	var b := _selected
	_zoo_box.visible = is_instance_valid(b) and b.data.is_enclosure()
	if not _zoo_box.visible:
		return
	_zoo_box.set_meta("sig", _zoo_signature(b))
	# Sol
	_zoo_box.add_child(UiTheme.label("Sol de l'enclos · changer : %s" % UiTheme.money(world.habitat_cost(b)), 14, UiTheme.MUTED))
	var hab := HFlowContainer.new()
	hab.add_theme_constant_override("h_separation", 4)
	hab.add_theme_constant_override("v_separation", 4)
	_zoo_box.add_child(hab)
	for h in Animals.HABITAT_ORDER:
		var hd: Dictionary = Animals.HABITATS[h]
		var hb := Button.new()
		hb.focus_mode = Control.FOCUS_NONE
		hb.text = "%s %d $/j" % [hd.label, b.space_total() * int(hd.cell_cost)]
		hb.add_theme_font_size_override("font_size", 14)
		var cur: bool = b.habitat == h
		hb.add_theme_stylebox_override("normal", UiTheme.box(Color(hd.color, 0.9 if cur else 0.25), 10, UiTheme.ACCENT if cur else Color(hd.color, 0.6), 2 if cur else 1, 4))
		hb.add_theme_color_override("font_color", UiTheme.BG if cur else UiTheme.TEXT)
		var hh: String = h
		hb.pressed.connect(func() -> void:
			if world.set_habitat(b, hh):
				_rebuild_zoo_box())
		hab.add_child(hb)
	# Animaux présents
	var counts := {}
	for id in b.animals:
		counts[id] = counts.get(id, 0) + 1
	if not counts.is_empty():
		_zoo_box.add_child(UiTheme.label("Animaux", 14, UiTheme.MUTED))
	for id in counts:
		var info := Animals.info(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_zoo_box.add_child(row)
		row.add_child(UiTheme.icon(UiTheme.I_PETS, 18, Color("c8a165")))
		var w: float = b.species_welfare.get(id, b.welfare)
		var l := UiTheme.label("%s ×%d · %d %%" % [info.name, counts[id], int(w)], 15, ParkRatings.color_for(w))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var minus := _small_button("−", "Revendre (+%s)" % UiTheme.money(int(info.price) / 2))
		var sid: StringName = id
		minus.pressed.connect(func() -> void:
			if world.remove_animal(b, sid):
				_rebuild_zoo_box())
		row.add_child(minus)
		var plus := _small_button("+", "Acheter (%s)" % UiTheme.money(int(info.price)))
		plus.pressed.connect(func() -> void:
			if world.add_animal(b, sid):
				_rebuild_zoo_box())
		row.add_child(plus)
	# Ajouter une espèce
	_zoo_box.add_child(UiTheme.label("Ajouter un animal", 14, UiTheme.MUTED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	_zoo_box.add_child(flow)
	for id in Animals.ORDER:
		if counts.has(id):
			continue
		var info := Animals.info(id)
		var open := Progress.is_animal_unlocked(id)
		var ab := Button.new()
		ab.focus_mode = Control.FOCUS_NONE
		ab.add_theme_font_size_override("font_size", 14)
		ab.text = ("+ %s %s" % [tr(info.name), UiTheme.money(int(info.price))]) if open else ("%s · Boutique" % info.name)
		ab.tooltip_text = "%s\n%s" % [info.desc, Animals.needs_text(id)]
		ab.modulate = Color.WHITE if open else Color(1, 1, 1, 0.55)
		var good: bool = info.habitat == b.habitat
		ab.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BG_LIGHT, 10, UiTheme.GOOD if good and open else UiTheme.BORDER, 2 if good and open else 1, 4))
		var sid: StringName = id
		ab.pressed.connect(func() -> void:
			if not Progress.is_animal_unlocked(sid):
				open_shop(BuildingData.Category.ZOO)
				return
			if world.add_animal(b, sid):
				_rebuild_zoo_box())
		flow.add_child(ab)
	_zoo_box.add_child(UiTheme.label("Contour vert : espèce adaptée à ce sol", 12, UiTheme.MUTED))


func _zoo_signature(b: Building) -> String:
	return "%s|%s|%d" % [b.habitat, ",".join(b.animals.map(func(a): return String(a))), Progress.unlocked.size()]


func _refresh_zoo_box() -> void:
	var b := _selected
	if is_instance_valid(b) and b.data.is_enclosure():
		if _zoo_box.get_meta("sig", "") != _zoo_signature(b):
			_rebuild_zoo_box()
		else:
			# Pourcentages de bien-être à jour, sans recréer les boutons
			pass
	elif _zoo_box.visible:
		_zoo_box.visible = false


func _small_button(text: String, tip: String) -> Button:
	var bt := Button.new()
	bt.focus_mode = Control.FOCUS_NONE
	bt.text = text
	bt.tooltip_text = tip
	bt.custom_minimum_size = Vector2(36, 32)
	bt.add_theme_font_size_override("font_size", 18)
	return bt


## Bandeau « Succès débloqué » qui descend du haut de l'écran
func show_achievement(a: Dictionary) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiTheme.box(Color("2d2a12"), 18, UiTheme.ACCENT, 3, 12))
	_root.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(_margin(row, 10))
	row.add_child(UiTheme.icon("", 44, UiTheme.ACCENT))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiTheme.label("SUCCÈS DÉBLOQUÉ", 13, UiTheme.ACCENT, true))
	col.add_child(UiTheme.label(a.name, 22, UiTheme.TEXT, true))
	col.add_child(UiTheme.label("%s · +%d tickets d'or" % [a.desc, int(a.tokens)], 14, UiTheme.MUTED))
	p.reset_size()
	var x := (_root.size.x - p.size.x) * 0.5
	p.position = Vector2(x, -p.size.y - 10)
	var tw := p.create_tween()
	tw.tween_property(p, "position:y", 70.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.2)
	tw.tween_property(p, "position:y", -p.size.y - 10, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)



# =====================================================================================
# Inspection d'un visiteur
# =====================================================================================

func _build_visitor_panel() -> void:
	var box := VBoxContainer.new()
	_vis_panel = _side_panel(box, Control.PRESET_TOP_RIGHT, 320)
	_vis_panel.position.y = 66
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(UiTheme.icon(UiTheme.I_PEOPLE, 32, UiTheme.ACCENT))
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 0)
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tcol)
	_vis_name = UiTheme.label("", 20, UiTheme.TEXT, true)
	tcol.add_child(_vis_name)
	_vis_sub = UiTheme.label("", 14, UiTheme.MUTED)
	tcol.add_child(_vis_sub)
	var close := UiTheme.icon_button(UiTheme.I_CLOSE, "", 22)
	close.pressed.connect(func() -> void:
		_clear_visitor()
		_open_panel(null))
	head.add_child(close)
	_vis_state = _wrap_label("", 14, UiTheme.TEXT)
	box.add_child(_vis_state)
	_vis_cash = UiTheme.label("", 15, UiTheme.MONEY, true)
	box.add_child(_vis_cash)
	for k in [["happy", "Bonheur", UiTheme.I_HAPPY], ["hunger", "Faim", "\ue56c"], ["thirst", "Soif", "\ue544"],
			["bladder", "Toilettes", "\ue63d"], ["fatigue", "Fatigue", "\ue53a"], ["nausea", "Nausée", "\ue7f3"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		row.add_child(UiTheme.icon(k[2], 18, UiTheme.MUTED))
		var l := UiTheme.label(k[1], 14, UiTheme.MUTED)
		l.custom_minimum_size.x = 80
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(170, 12)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", UiTheme.box(Color(0, 0, 0, 0.35), 6, Color.TRANSPARENT, 0, 0))
		var fill := UiTheme.box(UiTheme.GOOD, 6, Color.TRANSPARENT, 0, 0)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		_vis_bars[k[0]] = {"bar": bar, "fill": fill}
	box.add_child(UiTheme.label("Ce qu'il pense", 15, UiTheme.TEXT, true))
	_vis_thoughts = VBoxContainer.new()
	_vis_thoughts.add_theme_constant_override("separation", 3)
	box.add_child(_vis_thoughts)
	_vis_follow = UiTheme.icon_button("\ue55c", "Suivre", 20)
	_vis_follow.toggle_mode = true
	_vis_follow.toggled.connect(func(on: bool) -> void:
		controller.camera.follow = _vis if on and is_instance_valid(_vis) else null)
	box.add_child(_vis_follow)


func show_visitor(v: Visitor) -> void:
	if is_instance_valid(_selected):
		_selected.selected = false
		_selected = null
	_clear_visitor()
	_vis = v
	v.selected = true
	_vis_follow.set_pressed_no_signal(false)
	_open_panel(_vis_panel)
	_refresh_visitor()


func _clear_visitor() -> void:
	if is_instance_valid(_vis):
		_vis.selected = false
	if controller and controller.camera and controller.camera.follow == _vis:
		controller.camera.follow = null
	_vis = null


func _refresh_visitor() -> void:
	if not _vis_panel.visible:
		if _vis != null:
			_clear_visitor()
		return
	if not is_instance_valid(_vis):
		_vis_state.text = "Ce visiteur a quitté le parc."
		return
	var v := _vis
	_vis_name.text = v.visitor_name
	_vis_sub.text = "%s · %s" % [v.profile_label(), v.mood_text()]
	_vis_state.text = v.state_text()
	_vis_cash.text = "Argent : %s · Intensité supportée : %d/10" % [UiTheme.money(v.cash), int(round(v.max_intensity))]
	var vals := {"happy": v.happiness, "hunger": v.needs.hunger, "thirst": v.needs.thirst,
		"bladder": v.needs.bladder, "fatigue": v.needs.fatigue, "nausea": v.nausea}
	for k in vals:
		var val: float = vals[k]
		_vis_bars[k].bar.value = val
		var good: float = val if k == "happy" else 100.0 - val
		_vis_bars[k].fill.bg_color = ParkRatings.color_for(good)
	for c in _vis_thoughts.get_children():
		c.queue_free()
	if v.thoughts.is_empty():
		_vis_thoughts.add_child(UiTheme.label("…", 14, UiTheme.MUTED))
	for t in v.thoughts:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(UiTheme.icon(UiTheme.I_HAPPY if t.good else UiTheme.I_SAD, 16, UiTheme.GOOD if t.good else UiTheme.BAD))
		var l := _wrap_label("« %s »" % t.text, 14, UiTheme.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 230
		row.add_child(l)
		_vis_thoughts.add_child(row)



func _n10(v: float) -> String:
	return ("%.1f" % v).replace(".", ",").trim_suffix(",0")


# =====================================================================================
# Tableau de bord : graphiques, marketing, banque, recherche
# =====================================================================================

func _page_box(pages: Control, key: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(sc)
	_dash_pages[key] = sc
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	sc.add_child(box)
	return box


func _build_extra_pages(pages: Control) -> void:
	# --- Graphiques
	var cbox := _page_box(pages, "charts")
	cbox.add_child(UiTheme.label("Les 30 derniers jours", 16, UiTheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	cbox.add_child(grid)
	for c in [["money", "Argent en caisse", UiTheme.MONEY, false, true], ["profit", "Bénéfice du jour (hors constructions)", UiTheme.GOOD, true, true],
			["visitors", "Visiteurs entrés par jour", Color("74b9ff"), false, false], ["pop", "Popularité", UiTheme.ACCENT, false, false]]:
		var ch := LineChart.new(c[1], c[2], c[3], c[4])
		grid.add_child(ch)
		_charts[c[0]] = ch

	# --- Marketing
	var mbox := _page_box(pages, "marketing")
	_mk_active = _wrap_label("", 15, UiTheme.ACCENT)
	mbox.add_child(_mk_active)
	var mgrid := GridContainer.new()
	mgrid.columns = 2
	mgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mgrid.add_theme_constant_override("h_separation", 10)
	mgrid.add_theme_constant_override("v_separation", 10)
	mbox.add_child(mgrid)
	for id in GameState.MARKETING:
		var m: Dictionary = GameState.MARKETING[id]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.BORDER, 1, 10))
		mgrid.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		row.add_child(UiTheme.icon(m.icon, 34, UiTheme.ACCENT))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		col.add_child(UiTheme.label(m.label, 17, UiTheme.TEXT, true))
		var d := _wrap_label(m.desc, 13, UiTheme.MUTED)
		d.custom_minimum_size.x = 220
		col.add_child(d)
		col.add_child(UiTheme.label("Affluence +%d %% · %d jours" % [int(float(m.traffic) * 100), int(m.days)], 13, UiTheme.TEXT))
		var mid: String = id
		var btn := UiTheme.icon_button(UiTheme.I_PLAY, "Gratuit" if int(m.cost) == 0 else UiTheme.money(int(m.cost)), 18)
		btn.pressed.connect(func() -> void: GameState.start_campaign(mid))
		row.add_child(btn)
		_mk_cards[id] = {"button": btn, "card": card}

	# --- Banque
	var bbox := _page_box(pages, "bank")
	bbox.add_child(UiTheme.label("Emprunt bancaire", 20, UiTheme.TEXT, true))
	bbox.add_child(_wrap_label("La banque prête selon la valeur de votre parc. Vous remboursez %d %% du montant en %d jours, prélevés chaque matin. Attention : 5 jours dans le rouge et c'est la faillite." % [int(GameState.LOAN_RATE * 100), GameState.LOAN_DAYS], 14, UiTheme.MUTED))
	_bank_status = _wrap_label("", 16, UiTheme.TEXT)
	bbox.add_child(_bank_status)
	var brow := HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", 8)
	brow.add_theme_constant_override("v_separation", 8)
	bbox.add_child(brow)
	for amount in [5000, 15000, 40000, 100000]:
		var a: int = amount
		var b := UiTheme.icon_button(UiTheme.I_ADD, "Emprunter %s" % UiTheme.money(a), 18)
		b.pressed.connect(func() -> void:
			if GameState.take_loan(a, world.park_value()):
				Sfx.play("cash"))
		brow.add_child(b)
		_bank_buttons.append([a, b])
	_bank_repay = UiTheme.icon_button(UiTheme.I_CHECK, "Tout rembourser", 18)
	_bank_repay.pressed.connect(func() -> void: GameState.repay_loan())
	bbox.add_child(_bank_repay)

	# --- Recherche
	var rbox := _page_box(pages, "research")
	rbox.add_child(UiTheme.label("Recherche & développement", 20, UiTheme.TEXT, true))
	rbox.add_child(_wrap_label("Un budget quotidien fait découvrir de nouveaux plans avec le temps, sans dépenser de tickets d'or. Les découvertes restent acquises pour toutes vos parties.", 14, UiTheme.MUTED))
	rbox.add_child(UiTheme.label("Budget par jour", 15, UiTheme.TEXT, true))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	rbox.add_child(lrow)
	for i in GameState.RESEARCH_BUDGETS.size():
		var lv: int = i
		var amount: int = GameState.RESEARCH_BUDGETS[i]
		var b := UiTheme.icon_button("", "Arrêt" if amount == 0 else "%s/j" % UiTheme.money(amount), 18)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: GameState.set_research(lv, GameState.research_focus))
		lrow.add_child(b)
		_rs_levels.append(b)
	rbox.add_child(UiTheme.label("Domaine étudié", 15, UiTheme.TEXT, true))
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 8)
	rbox.add_child(frow)
	for key in GameState.RESEARCH_FOCUS:
		var k: String = key
		var b := UiTheme.icon_button("", GameState.RESEARCH_FOCUS[key].label, 18)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: GameState.set_research(GameState.research_level, k))
		frow.add_child(b)
		_rs_focus[key] = b
	_rs_bar = ProgressBar.new()
	_rs_bar.custom_minimum_size = Vector2(400, 18)
	_rs_bar.show_percentage = false
	_rs_bar.add_theme_stylebox_override("background", UiTheme.box(Color(0, 0, 0, 0.35), 9, Color.TRANSPARENT, 0, 0))
	_rs_bar.add_theme_stylebox_override("fill", UiTheme.box(Color("a29bfe"), 9, Color.TRANSPARENT, 0, 0))
	rbox.add_child(_rs_bar)
	_rs_status = _wrap_label("", 15, UiTheme.TEXT)
	rbox.add_child(_rs_status)


func _refresh_charts() -> void:
	var h: Array = GameState.history.slice(-30)
	var d := PackedInt32Array()
	for e in h:
		d.append(int(e.day))
	for k in ["money", "profit", "visitors", "pop"]:
		var v := PackedFloat32Array()
		for e in h:
			v.append(float(e.get(k, 0)))
		_charts[k].set_data(v, d)


func _refresh_marketing() -> void:
	var parts: PackedStringArray = []
	for c in GameState.campaigns:
		parts.append("%s (%d j)" % [GameState.MARKETING[c.id].label, int(c.days)])
	if parts.is_empty():
		_mk_active.text = "Aucune campagne en cours."
	else:
		_mk_active.text = "En cours : %s · affluence +%d %%" % [", ".join(parts), int(GameState.campaign_traffic() * 100)]
	for id in _mk_cards:
		var left := GameState.campaign_active(id)
		var b: Button = _mk_cards[id].button
		b.disabled = left > 0 or GameState.money < int(GameState.MARKETING[id].cost)
		_mk_cards[id].card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.ACCENT if left > 0 else UiTheme.BORDER, 2 if left > 0 else 1, 10))


func _refresh_bank() -> void:
	var value := world.park_value()
	var mx := GameState.max_loan(value)
	if GameState.loan > 0:
		_bank_status.text = "Reste à rembourser : %s · %s par jour (environ %d jours). Vous pouvez encore emprunter %s." % [
			UiTheme.money(GameState.loan), UiTheme.money(GameState.loan_daily), ceili(GameState.loan / float(maxi(1, GameState.loan_daily))), UiTheme.money(mx)]
	else:
		_bank_status.text = "Aucun emprunt en cours. Valeur du parc : %s · vous pouvez emprunter jusqu'à %s." % [UiTheme.money(value), UiTheme.money(mx)]
	for e in _bank_buttons:
		(e[1] as Button).disabled = int(e[0]) > mx
	_bank_repay.visible = GameState.loan > 0
	_bank_repay.disabled = GameState.money < GameState.loan


func _refresh_research() -> void:
	for i in _rs_levels.size():
		_rs_levels[i].set_pressed_no_signal(i == GameState.research_level)
	for k in _rs_focus:
		_rs_focus[k].set_pressed_no_signal(k == GameState.research_focus)
	var cost := GameState.research_cost()
	_rs_bar.max_value = cost
	_rs_bar.value = GameState.research_points
	var left := GameState.research_candidates(GameState.research_focus).size()
	var budget: int = GameState.RESEARCH_BUDGETS[GameState.research_level]
	if left == 0:
		_rs_status.text = "Tout est déjà découvert dans ce domaine : choisissez-en un autre."
	elif budget == 0:
		_rs_status.text = "Recherche à l'arrêt. %d plan(s) à découvrir en %s." % [left, GameState.RESEARCH_FOCUS[GameState.research_focus].label.to_lower()]
	else:
		_rs_status.text = "Prochaine découverte : %s / %s (environ %d jours) · %d plan(s) à découvrir · %d découverte(s) dans cette partie" % [
			UiTheme.money(GameState.research_points), UiTheme.money(cost), ceili((cost - GameState.research_points) / float(budget)), left, GameState.research_count]
