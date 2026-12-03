class_name Tutorial
extends Control
## Tutoriel guidé de la première partie : une bulle en bas de l'écran explique
## une étape à la fois, un cadre lumineux pulse autour du bouton concerné, et
## l'étape se valide toute seule quand le joueur l'a faite.

var hud: Hud
var world: IsoWorld
var _steps: Array = []
var _i := 0
var _bubble: PanelContainer
var _title: Label
var _text: Label
var _progress: Label
var _next_btn: Button
var _ring: Panel
var _t := 0.0
var _start_paths := 0


func _init(h: Hud, w: IsoWorld) -> void:
	hud = h
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_steps = [
		{"title": "Bienvenue, directeur !", "text": "Glissez un doigt pour déplacer la vue, pincez (ou molette) pour zoomer. Un double appui zoome sur un endroit.", "manual": true},
		{"title": "Tracez des allées", "text": "Touchez « Chemin » puis glissez depuis l'entrée rouge pour tracer une allée d'au moins 5 cases.", "target": "path",
			"done": func() -> bool: return world.path_cells().size() >= _start_paths + 5},
		{"title": "Une première attraction", "text": "Onglet « Familial » : choisissez le Carrousel, posez-le au bord de l'allée puis touchez « Construire ».", "target": "cat_0",
			"done": func() -> bool: return _has_cat(BuildingData.Category.FAMILY)},
		{"title": "Les visiteurs ont faim", "text": "Onglet « Restauration » : un stand de hot-dogs rapporte de l'argent à chaque vente.", "target": "cat_2",
			"done": func() -> bool: return _has_cat(BuildingData.Category.FOOD)},
		{"title": "… et soif !", "text": "Onglet « Boissons » : ajoutez un stand de boissons.", "target": "cat_3",
			"done": func() -> bool: return _has_cat(BuildingData.Category.DRINK)},
		{"title": "Le confort", "text": "Onglet « Services » : des toilettes, des bancs et des poubelles rendent le parc agréable.", "target": "cat_5",
			"done": func() -> bool: return _has_cat(BuildingData.Category.SERVICE)},
		{"title": "Le personnel", "text": "Bouton Personnel en haut : embauchez un agent d'entretien, sinon le parc deviendra sale.", "target": "staff",
			"done": func() -> bool: return world.staff_count(Staff.Role.CLEANER) > 0},
		{"title": "Surveillez vos jauges", "text": "« Stats » montre les 10 jauges, les finances et les avis. Réglez aussi le prix d'entrée : trop cher, les visiteurs râlent.", "target": "stats", "manual": true},
		{"title": "Tickets d'or et boutique", "text": "Chaque jour rapporte un ticket d'or. Dépensez-les dans la Boutique pour débloquer attractions, commerces et animaux. Attention : 5 jours de suite dans le rouge et c'est la faillite !", "target": "shop", "manual": true},
	]
	_start_paths = world.path_cells().size()

	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.add_theme_stylebox_override("panel", UiTheme.box(Color.TRANSPARENT, 14, UiTheme.ACCENT, 4, 0))
	add_child(_ring)

	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	_bubble.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BG, 0.97), 18, UiTheme.ACCENT, 3, 14))
	add_child(_bubble)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	_bubble.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size.x = 460
	m.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(UiTheme.icon("", 28, UiTheme.ACCENT))
	_title = UiTheme.label("", 21, UiTheme.TEXT, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_progress = UiTheme.label("", 14, UiTheme.MUTED)
	head.add_child(_progress)
	_text = UiTheme.label("", 16, UiTheme.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var skip := UiTheme.icon_button(UiTheme.I_CLOSE, "Passer le tutoriel", 16)
	skip.pressed.connect(_finish)
	row.add_child(skip)
	_next_btn = UiTheme.icon_button(UiTheme.I_NEXT, "Suivant", 20)
	_next_btn.pressed.connect(_advance)
	row.add_child(_next_btn)
	_show_step()


func _has_cat(cat: BuildingData.Category) -> bool:
	for b in world.buildings:
		if b.data.category == cat and not b.natural:
			return true
	return false


func _show_step() -> void:
	var st: Dictionary = _steps[_i]
	_title.text = st.title
	_text.text = st.text
	_progress.text = "%d / %d" % [_i + 1, _steps.size()]
	_next_btn.visible = st.get("manual", false)
	_set_button_text(_next_btn, "Terminer" if _i == _steps.size() - 1 else "Suivant")
	_bubble.modulate.a = 0.0
	create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.25)


func _set_button_text(b: Button, t: String) -> void:
	((b.get_child(0) as HBoxContainer).get_child(1) as Label).text = t


func _advance() -> void:
	Sfx.play("notify")
	_i += 1
	if _i >= _steps.size():
		_finish()
		return
	_show_step()


func _finish() -> void:
	Progress.set_setting("tutorial_done", true)
	GameState.notify.emit("Tutoriel terminé : à vous de jouer !")
	queue_free()


func _target_control() -> Control:
	var key: String = _steps[_i].get("target", "")
	if key == "":
		return null
	if key.begins_with("cat_"):
		return hud._tab_buttons.get(int(key.trim_prefix("cat_")))
	return hud.targets.get(key)


func _process(delta: float) -> void:
	_t += delta
	var st: Dictionary = _steps[_i]
	if st.has("done") and st.done.call():
		_advance()
		return
	# Bulle : au-dessus de la barre du bas, centrée
	var vp := get_viewport_rect().size
	_bubble.reset_size()
	var bottom_h := 250.0
	_bubble.position = Vector2((vp.x - _bubble.size.x) * 0.5, vp.y - bottom_h - _bubble.size.y - 10.0)
	# Cadre qui pulse autour du bouton visé
	var tc := _target_control()
	_ring.visible = tc != null and tc.is_visible_in_tree()
	if _ring.visible:
		var r := tc.get_global_rect().grow(6.0 + 3.0 * sin(_t * 6.0))
		_ring.position = r.position
		_ring.size = r.size
		_ring.modulate.a = 0.6 + 0.4 * sin(_t * 6.0)
