class_name ShopView
extends VBoxContainer
## Boutique des plans : on y dépense les tickets d'or gagnés en jouant pour débloquer
## de nouveaux bâtiments. Utilisée dans le menu principal et pendant la partie.

signal closed

const ORDER := [
	BuildingData.Category.FAMILY, BuildingData.Category.THRILL, BuildingData.Category.ZOO,
	BuildingData.Category.FOOD, BuildingData.Category.DRINK, BuildingData.Category.SHOP,
	BuildingData.Category.SERVICE, BuildingData.Category.DECOR,
]

var _tokens: Label
var _count: Label
var _grid: GridContainer
var _tabs: Dictionary = {}
var _category: BuildingData.Category = BuildingData.Category.FAMILY
var _columns := 3


func _init(columns := 3, with_close := true) -> void:
	_columns = columns
	add_theme_constant_override("separation", 12)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	add_child(head)
	head.add_child(UiTheme.icon("", 34, UiTheme.ACCENT))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UiTheme.label("Boutique des plans", 28, UiTheme.TEXT, true))
	_count = UiTheme.label("", 15, UiTheme.MUTED)
	titles.add_child(_count)
	var tok_pill := UiTheme.pill(Color(UiTheme.ACCENT, 0.18))
	head.add_child(tok_pill)
	var tok_row := HBoxContainer.new()
	tok_row.add_theme_constant_override("separation", 6)
	tok_pill.add_child(tok_row)
	tok_row.add_child(UiTheme.icon(UiTheme.I_TOKEN, 26, UiTheme.ACCENT))
	_tokens = UiTheme.label("", 24, UiTheme.ACCENT, true)
	tok_row.add_child(_tokens)
	if with_close:
		var close := UiTheme.icon_button(UiTheme.I_CLOSE, "", 26)
		close.custom_minimum_size = Vector2(52, 52)
		close.pressed.connect(func() -> void: closed.emit())
		head.add_child(close)

	add_child(UiTheme.label("Gagnez des tickets d'or en jouant : 1 par jour, 2 par objectif, et beaucoup en réussissant les missions.", 15, UiTheme.MUTED))

	var tabs_scroll := ScrollContainer.new()
	tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	tabs_scroll.custom_minimum_size.y = 52
	add_child(tabs_scroll)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tabs_scroll.add_child(tabs)
	for cat in ORDER:
		var c: BuildingData.Category = cat
		var info: Dictionary = BuildingData.CATEGORY_INFO[c]
		var b := UiTheme.icon_button(info.icon, info.label, 22)
		b.custom_minimum_size.y = 48
		b.toggle_mode = true
		((b.get_child(0) as HBoxContainer).get_child(0) as Label).add_theme_color_override("font_color", info.color)
		b.pressed.connect(func() -> void: show_category(c))
		tabs.add_child(b)
		_tabs[c] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = _columns
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	Progress.unlocks_changed.connect(refresh)
	Progress.tokens_changed.connect(_on_tokens)


func _on_tokens(_v: int) -> void:
	refresh()


func _ready() -> void:
	show_category(_category)


func show_category(cat: BuildingData.Category) -> void:
	_category = cat
	for k in _tabs:
		_tabs[k].button_pressed = k == cat
	refresh()


func refresh() -> void:
	if not is_inside_tree():
		return
	_tokens.text = str(Progress.tokens)
	_count.text = "%d / %d plans débloqués (bâtiments et animaux)" % [Progress.unlocked_count(), Catalog.all().size() + Animals.ORDER.size()]
	for c in _grid.get_children():
		c.queue_free()
	var items := Catalog.of_category(_category)
	items.sort_custom(func(a: BuildingData, b: BuildingData) -> bool:
		var ua := Progress.is_unlocked(a)
		var ub := Progress.is_unlocked(b)
		if ua != ub:
			return not ua # à acheter d'abord
		return a.cost < b.cost)
	for d in items:
		_grid.add_child(_card(d))
	if _category == BuildingData.Category.ZOO:
		var ids := Animals.ORDER.duplicate()
		ids.sort_custom(func(a: StringName, b: StringName) -> bool:
			var ua := Progress.is_animal_unlocked(a)
			var ub := Progress.is_animal_unlocked(b)
			if ua != ub:
				return not ua
			return Animals.info(a).price < Animals.info(b).price)
		for id in ids:
			_grid.add_child(_animal_card(id))


func _animal_card(id: StringName) -> Control:
	var info := Animals.info(id)
	return _generic_card(Progress.is_animal_unlocked(id), Animals.token_price(id), UiTheme.I_PETS, Color("c8a165"),
		info.name, info.desc, "%s · %d $/jour · %s" % [UiTheme.money(int(info.price)), int(info.food), Animals.needs_text(id)],
		func() -> bool: return Progress.buy_animal(id))


func _card(d: BuildingData) -> Control:
	return _generic_card(Progress.is_unlocked(d), Progress.price_of(d), d.icon, d.category_color(), d.display_name,
		d.description if d.description != "" else d.effect_text(), "%s · %s" % [d.effect_text(), UiTheme.money(d.cost)],
		func() -> bool: return Progress.buy(d))


func _generic_card(owned: bool, price: int, icon: String, color: Color, title: String, description: String,
		stats: String, buy_fn: Callable) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(250, 150)
	var border := UiTheme.GOOD if owned else (UiTheme.ACCENT if Progress.tokens >= price else UiTheme.BORDER)
	p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 14, Color(border, 0.8), 2, 10))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	p.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(UiTheme.icon(icon, 32, color))
	var name_l := UiTheme.label(title, 19, UiTheme.TEXT, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.custom_minimum_size.x = 120
	head.add_child(name_l)
	var desc := UiTheme.label(description, 14, UiTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 200
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(desc)
	var st := UiTheme.label(stats, 14, UiTheme.TEXT)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size.x = 200
	col.add_child(st)
	if owned:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)
		row.add_child(UiTheme.icon(UiTheme.I_CHECK, 22, UiTheme.GOOD))
		row.add_child(UiTheme.label("Débloqué", 17, UiTheme.GOOD, true))
	else:
		var buy := UiTheme.icon_button(UiTheme.I_TOKEN, "Débloquer · %d" % price, 22)
		buy.custom_minimum_size.y = 46
		var can := Progress.tokens >= price
		buy.disabled = not can
		if can:
			buy.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, 12, UiTheme.ACCENT_DARK, 2))
			for c in buy.get_child(0).get_children():
				(c as Label).add_theme_color_override("font_color", UiTheme.BG)
		buy.pressed.connect(func() -> void:
			if buy_fn.call():
				GameState.notify.emit("%s débloqué !" % title))
		col.add_child(buy)
	return p
