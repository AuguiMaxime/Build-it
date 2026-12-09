extends Control
## Menu principal : campagne, jeu libre, boutique des plans.
## Construit en code avec UiTheme, comme le HUD.

const GAME_SCENE := "res://scenes/main.tscn"
const BG_PATH := "res://assets/ui/menu_bg.jpg"

var _home: Control
var _campaign_screen: Control
var _shop_screen: Control
var _sandbox_dialog: Control
var _tokens: Label
var _stars: Label
var _bg: TextureRect
var _dim: ColorRect
var _t := 0.0

var _campaign_tabs: HBoxContainer
var _missions_grid: GridContainer
var _brief_holder: VBoxContainer
var _selected_campaign: Dictionary = {}
var _selected_mission: Dictionary = {}


func _ready() -> void:
	GameState.active = false
	GameState.set_speed(1.0)
	theme = UiTheme.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_dim = ColorRect.new()
	_dim.color = Color(0.06, 0.07, 0.14, 0.72)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_build_top_bar()
	_build_home()
	_build_campaign_screen()
	_build_shop_screen()
	_build_sandbox_dialog()
	_show(_home)
	Progress.tokens_changed.connect(_on_tokens)
	_refresh_counters()


func _process(delta: float) -> void:
	# Lent travelling sur l'image de fond
	_t += delta
	if _bg:
		_bg.position = Vector2(sin(_t * 0.05) * 30.0 - 40.0, cos(_t * 0.04) * 16.0 - 24.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not _home.visible or _sandbox_dialog.visible:
			_sandbox_dialog.visible = false
			_show(_home)
		else:
			get_tree().quit()


func _on_tokens(_v: int) -> void:
	_refresh_counters()


func _refresh_counters() -> void:
	_tokens.text = str(Progress.tokens)
	_stars.text = "%d / %d" % [Progress.total_stars(), _max_stars()]


func _max_stars() -> int:
	var n := 0
	for c in Campaigns.all():
		n += c.missions.size() * 3
	return n


# =====================================================================================
# Fond et barre du haut
# =====================================================================================

func _build_background() -> void:
	var base := ColorRect.new()
	base.color = Color("1b1f33")
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	if ResourceLoader.exists(BG_PATH):
		_bg = TextureRect.new()
		_bg.texture = load(BG_PATH)
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg.offset_right = 80
		_bg.offset_bottom = 48
		add_child(_bg)
	# Voile dégradé : sombre à gauche (lisibilité), clair à droite
	var grad := Gradient.new()
	grad.set_color(0, Color(0.06, 0.07, 0.14, 0.92))
	grad.set_color(1, Color(0.06, 0.07, 0.14, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var veil := TextureRect.new()
	veil.texture = gt
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)


func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.position = Vector2(-16, 14)
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	var sp := UiTheme.pill()
	bar.add_child(sp)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	sp.add_child(srow)
	srow.add_child(UiTheme.icon(UiTheme.I_STAR, 26, UiTheme.ACCENT))
	_stars = UiTheme.label("", 22, UiTheme.TEXT, true)
	srow.add_child(_stars)
	var tp := UiTheme.pill()
	bar.add_child(tp)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	tp.add_child(trow)
	trow.add_child(UiTheme.icon(UiTheme.I_TOKEN, 26, UiTheme.ACCENT))
	_tokens = UiTheme.label("", 22, UiTheme.ACCENT, true)
	trow.add_child(_tokens)


func _show(screen: Control) -> void:
	for s in [_home, _campaign_screen, _shop_screen]:
		s.visible = s == screen
	_dim.visible = screen != _home
	if screen == _campaign_screen:
		_refresh_campaigns()
	_refresh_counters()


# =====================================================================================
# Accueil
# =====================================================================================

func _build_home() -> void:
	_home = MarginContainer.new()
	_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home.add_theme_constant_override("margin_left", 64)
	_home.add_theme_constant_override("margin_top", 40)
	_home.add_theme_constant_override("margin_bottom", 40)
	add_child(_home)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_home.add_child(col)

	var title := UiTheme.label("BUILD-IT", 92, UiTheme.ACCENT, true)
	title.add_theme_constant_override("outline_size", 18)
	title.add_theme_color_override("font_outline_color", Color("1b1f33"))
	title.add_theme_constant_override("shadow_offset_y", 8)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	col.add_child(title)
	var sub := UiTheme.label("Construisez le parc d'attractions de vos rêves", 24, UiTheme.TEXT, true)
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color("1b1f33"))
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	col.add_child(gap)

	var camp := _menu_button("", "Campagne", "%d missions, de la prairie au parc ultime" % _mission_count(), UiTheme.GOOD)
	camp.pressed.connect(func() -> void: _show(_campaign_screen))
	col.add_child(camp)
	var free := _menu_button("", "Jeu libre", "Un parc sans limite, à votre rythme", UiTheme.ACCENT)
	free.pressed.connect(_open_sandbox)
	col.add_child(free)
	var shop := _menu_button(UiTheme.I_SHOP, "Boutique des plans", "Débloquez attractions, boutiques et animaux", Color("74b9ff"))
	shop.pressed.connect(func() -> void: _show(_shop_screen))
	col.add_child(shop)
	# Ligne de petits boutons : succès, réglages, quitter
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 10)
	col.add_child(small)
	var ach := _menu_button("\uea3f", "Succès %d/%d" % [Progress.achievements.size(), Achievements.all().size()], "", Color("a29bfe"))
	ach.custom_minimum_size = Vector2(200, 58)
	ach.pressed.connect(_open_achievements)
	small.add_child(ach)
	var sand := _menu_button("\uea3c", "Bac à sable", "", Color("00b894"), false)
	sand.custom_minimum_size = Vector2(220, 58)
	sand.pressed.connect(_open_creative)
	small.add_child(sand)
	var opts := _menu_button("\ue8b8", "Réglages", "", Color("576574"), false)
	opts.custom_minimum_size = Vector2(196, 58)
	opts.pressed.connect(_open_settings)
	small.add_child(opts)
	if not OS.has_feature("mobile"):
		var quit := _menu_button("\ue879", "", "", Color("576574"), false)
		quit.custom_minimum_size = Vector2(58, 58)
		quit.tooltip_text = "Quitter"
		quit.pressed.connect(func() -> void: get_tree().quit())
		small.add_child(quit)


func _mission_count() -> int:
	var n := 0
	for c in Campaigns.all():
		n += c.missions.size()
	return n


## Gros bouton du menu : icône, titre et sous-titre
func _menu_button(code: String, text: String, caption: String, color: Color, dark := true) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(470, 74 if caption != "" else 58)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_stylebox_override("normal", UiTheme.box(color, 18, color.darkened(0.35), 3, 10))
	b.add_theme_stylebox_override("hover", UiTheme.box(color.lightened(0.12), 18, Color.WHITE, 3, 12))
	b.add_theme_stylebox_override("pressed", UiTheme.box(color.darkened(0.1), 18, color.darkened(0.35), 3, 2))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -16
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	b.add_child(row)
	var fg := UiTheme.BG if dark else UiTheme.TEXT
	row.add_child(UiTheme.icon(code, 40, fg))
	var tcol := VBoxContainer.new()
	tcol.alignment = BoxContainer.ALIGNMENT_CENTER
	tcol.add_theme_constant_override("separation", -2)
	tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tcol)
	if text != "":
		tcol.add_child(UiTheme.label(text, 26 if caption != "" else 22, fg, true))
	if caption != "":
		tcol.add_child(UiTheme.label(caption, 16, Color(fg, 0.75)))
	return b


# =====================================================================================
# Jeu libre
# =====================================================================================

func _build_sandbox_dialog() -> void:
	_sandbox_dialog = ColorRect.new()
	(_sandbox_dialog as ColorRect).color = Color(0, 0, 0, 0.55)
	_sandbox_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sandbox_dialog.visible = false
	add_child(_sandbox_dialog)


func _open_sandbox() -> void:
	var info := SaveGame.peek(SaveGame.PATH)
	if info.is_empty():
		_launch_sandbox(true)
		return
	for c in _sandbox_dialog.get_children():
		c.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sandbox_dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 22, UiTheme.ACCENT, 3, 16))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	m.add_child(box)
	panel.add_child(m)
	var t := UiTheme.label("Jeu libre", 32, UiTheme.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var l := UiTheme.label("Partie en cours : jour %d · %s" % [info.day, UiTheme.money(info.money)], 18, UiTheme.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var cont := MissionView.big_button(UiTheme.I_PLAY, "Continuer", UiTheme.GOOD)
	cont.pressed.connect(func() -> void: _launch_sandbox(false))
	box.add_child(cont)
	var fresh := MissionView.big_button(UiTheme.I_REPLAY, "Nouvelle partie", UiTheme.BG_LIGHT, false)
	fresh.pressed.connect(func() -> void:
		if fresh.has_meta("armed"):
			_launch_sandbox(true)
		else:
			fresh.set_meta("armed", true)
			((fresh.get_child(0) as HBoxContainer).get_child(1) as Label).text = "Sûr ? L'ancien parc sera effacé")
	box.add_child(fresh)
	var back := UiTheme.icon_button(UiTheme.I_BACK, "Retour", 22)
	back.pressed.connect(func() -> void: _sandbox_dialog.visible = false)
	box.add_child(back)
	_sandbox_dialog.visible = true


func _open_achievements() -> void:
	for c in _sandbox_dialog.get_children():
		c.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sandbox_dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 22, UiTheme.ACCENT, 3, 16))
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(m)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	m.add_child(box)
	box.add_child(UiTheme.label("Succès  %d / %d" % [Progress.achievements.size(), Achievements.all().size()], 28, UiTheme.TEXT, true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for a in Achievements.all():
		var done: bool = Progress.achievements.has(a.id)
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 310
		card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.ACCENT if done else UiTheme.BORDER, 2, 8))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		row.add_child(UiTheme.icon("\uea3f" if done else UiTheme.I_LOCK, 30, UiTheme.ACCENT if done else UiTheme.MUTED))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		col.add_child(UiTheme.label(a.name, 17, UiTheme.TEXT if done else UiTheme.MUTED, true))
		col.add_child(UiTheme.label("%s · %d tickets" % [a.desc, int(a.tokens)], 13, UiTheme.MUTED))
		grid.add_child(card)
	var ok := MissionView.big_button(UiTheme.I_CHECK, "OK", UiTheme.GOOD)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func() -> void: _sandbox_dialog.visible = false)
	box.add_child(ok)
	_sandbox_dialog.visible = true


func _open_settings() -> void:
	for c in _sandbox_dialog.get_children():
		c.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sandbox_dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 22, UiTheme.ACCENT, 3, 16))
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(m)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size.x = 420
	m.add_child(box)
	box.add_child(SettingsView.new())
	var reset := UiTheme.icon_button(UiTheme.I_REPLAY, "Effacer toute la progression", 18)
	reset.pressed.connect(func() -> void:
		if reset.has_meta("armed"):
			Progress.reset_profile()
			SaveGame.delete(SaveGame.PATH)
			SaveGame.delete(SaveGame.MISSION_PATH)
			SaveGame.delete(SaveGame.CREATIVE_PATH)
			_sandbox_dialog.visible = false
			_refresh_counters()
		else:
			reset.set_meta("armed", true)
			((reset.get_child(0) as HBoxContainer).get_child(1) as Label).text = "Sûr ? Tout sera perdu")
	box.add_child(reset)
	var back := MissionView.big_button(UiTheme.I_CHECK, "OK", UiTheme.GOOD)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: _sandbox_dialog.visible = false)
	box.add_child(back)
	_sandbox_dialog.visible = true


## Bac à sable : argent illimité et tout débloqué, sans tickets ni succès
func _open_creative() -> void:
	var info := SaveGame.peek(SaveGame.CREATIVE_PATH)
	if info.is_empty():
		_launch_creative(true)
		return
	for c in _sandbox_dialog.get_children():
		c.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sandbox_dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 22, Color("00b894"), 3, 16))
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(m)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	m.add_child(box)
	var t := UiTheme.label("Bac à sable", 32, UiTheme.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var l := UiTheme.label("Argent illimité, tout est débloqué.\nPas de tickets ni de succès dans ce mode.", 17, UiTheme.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var cont := MissionView.big_button(UiTheme.I_PLAY, "Continuer (jour %d)" % info.day, UiTheme.GOOD)
	cont.pressed.connect(func() -> void: _launch_creative(false))
	box.add_child(cont)
	var fresh := MissionView.big_button(UiTheme.I_REPLAY, "Nouveau bac à sable", UiTheme.BG_LIGHT, false)
	fresh.pressed.connect(func() -> void: _launch_creative(true))
	box.add_child(fresh)
	var back := UiTheme.icon_button(UiTheme.I_BACK, "Retour", 22)
	back.pressed.connect(func() -> void: _sandbox_dialog.visible = false)
	box.add_child(back)
	_sandbox_dialog.visible = true


func _launch_creative(fresh: bool) -> void:
	Progress.start_creative(fresh)
	get_tree().change_scene_to_file(GAME_SCENE)


func _launch_sandbox(fresh: bool) -> void:
	Progress.start_sandbox(fresh)
	get_tree().change_scene_to_file(GAME_SCENE)


# =====================================================================================
# Campagne
# =====================================================================================

func _build_campaign_screen() -> void:
	_campaign_screen = MarginContainer.new()
	_campaign_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		_campaign_screen.add_theme_constant_override("margin_" + side, 28)
	_campaign_screen.add_theme_constant_override("margin_top", 14)
	add_child(_campaign_screen)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_campaign_screen.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var back := UiTheme.icon_button(UiTheme.I_BACK, "", 30)
	back.custom_minimum_size = Vector2(56, 56)
	back.pressed.connect(func() -> void: _show(_home))
	head.add_child(back)
	head.add_child(UiTheme.label("Campagne", 40, UiTheme.TEXT, true))

	_campaign_tabs = HBoxContainer.new()
	_campaign_tabs.add_theme_constant_override("separation", 10)
	col.add_child(_campaign_tabs)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)
	var left := ScrollContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.1
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(left)
	_missions_grid = GridContainer.new()
	_missions_grid.columns = 2
	_missions_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_missions_grid.add_theme_constant_override("h_separation", 12)
	_missions_grid.add_theme_constant_override("v_separation", 12)
	left.add_child(_missions_grid)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BG, 0.95), 20, UiTheme.BORDER, 2, 10))
	body.add_child(right)
	_brief_holder = VBoxContainer.new()
	_brief_holder.add_theme_constant_override("separation", 12)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 14)
	m.add_child(_brief_holder)
	right.add_child(m)


func _refresh_campaigns() -> void:
	if _selected_campaign.is_empty():
		_selected_campaign = Campaigns.all()[0]
		# Ouvre la dernière campagne accessible
		for c in Campaigns.all():
			if Progress.campaign_open(c):
				_selected_campaign = c
	for c in _campaign_tabs.get_children():
		c.queue_free()
	for camp in Campaigns.all():
		var cdat: Dictionary = camp
		var open := Progress.campaign_open(cdat)
		var earned := 0
		for mm in cdat.missions:
			earned += Progress.stars_of(mm.id)
		var label := "%s  %d/%d" % [cdat.name, earned, cdat.missions.size() * 3] if open else "%s  (%d étoiles)" % [cdat.name, int(cdat.stars_needed)]
		var b := UiTheme.icon_button(cdat.icon if open else UiTheme.I_LOCK, label, 26)
		b.custom_minimum_size.y = 56
		b.toggle_mode = true
		b.button_pressed = cdat == _selected_campaign
		var col: Color = cdat.color
		if b.button_pressed:
			b.add_theme_stylebox_override("pressed", UiTheme.box(Color(col, 0.35), 14, col, 3))
		((b.get_child(0) as HBoxContainer).get_child(0) as Label).add_theme_color_override("font_color", col if open else UiTheme.MUTED)
		b.pressed.connect(func() -> void:
			if not Progress.campaign_open(cdat):
				b.button_pressed = false
				return
			_selected_campaign = cdat
			_selected_mission = {}
			_refresh_campaigns())
		_campaign_tabs.add_child(b)

	for c in _missions_grid.get_children():
		c.queue_free()
	var first_open := {}
	for i in _selected_campaign.missions.size():
		var mi: Dictionary = _selected_campaign.missions[i]
		var open := Progress.mission_open(_selected_campaign, i)
		if open and (first_open.is_empty() or Progress.stars_of(mi.id) == 0 and Progress.stars_of(first_open.id) > 0):
			first_open = mi
		_missions_grid.add_child(_mission_card(mi, i, open))
	if _selected_mission.is_empty():
		_selected_mission = first_open
	_refresh_brief()


func _mission_card(m: Dictionary, index: int, open: bool) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(250, 132)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var selected := m == _selected_mission
	var col: Color = _selected_campaign.color
	b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BG_LIGHT if open else Color(UiTheme.BG, 0.85), 16,
		UiTheme.ACCENT if selected else Color(col, 0.6 if open else 0.2), 3 if selected else 2, 8))
	b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.BG_LIGHT.lightened(0.08), 16, UiTheme.ACCENT, 3, 8))
	var inner := VBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 14
	inner.offset_right = -12
	inner.offset_top = 10
	inner.offset_bottom = -10
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 2)
	b.add_child(inner)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	inner.add_child(head)
	var num := UiTheme.label(str(index + 1), 30, col if open else UiTheme.MUTED, true)
	head.add_child(num)
	var nm := UiTheme.label(m.name if open else "???", 20, UiTheme.TEXT if open else UiTheme.MUTED, true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.custom_minimum_size.x = 150
	head.add_child(nm)
	if not open:
		head.add_child(UiTheme.icon(UiTheme.I_LOCK, 26, UiTheme.MUTED))
	var place := HBoxContainer.new()
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_theme_constant_override("separation", 6)
	inner.add_child(place)
	place.add_child(UiTheme.icon(MissionView.TERRAIN_ICONS.get(m.terrain, UiTheme.I_MAP), 18, Color("badc58")))
	place.add_child(UiTheme.label("%s · %s" % [Campaigns.TERRAIN_LABELS.get(m.terrain, ""), m.place] if open else "Réussissez la mission précédente", 15, UiTheme.MUTED))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sp)
	var stars := MissionView.stars_row(Progress.stars_of(m.id), 26)
	stars.alignment = BoxContainer.ALIGNMENT_BEGIN
	inner.add_child(stars)
	b.pressed.connect(func() -> void:
		if not open:
			return
		_selected_mission = m
		_refresh_campaigns())
	b.modulate = Color.WHITE if open else Color(1, 1, 1, 0.7)
	return b


func _refresh_brief() -> void:
	for c in _brief_holder.get_children():
		c.queue_free()
	if _selected_mission.is_empty():
		return
	var m := _selected_mission
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_brief_holder.add_child(scroll)
	var brief := MissionView.briefing(m)
	brief.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(brief)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	_brief_holder.add_child(row)
	var has_save: bool = SaveGame.saved_mission_id() == m.id
	if has_save:
		var info := SaveGame.peek(SaveGame.MISSION_PATH)
		var restart := MissionView.big_button(UiTheme.I_REPLAY, "Recommencer", UiTheme.BG_LIGHT, false)
		restart.pressed.connect(func() -> void: _launch_mission(m.id, true))
		row.add_child(restart)
		var resume := MissionView.big_button(UiTheme.I_PLAY, "Reprendre (jour %d)" % int(info.get("day", 1)), UiTheme.GOOD)
		resume.pressed.connect(func() -> void: _launch_mission(m.id, false))
		row.add_child(resume)
	else:
		var play := MissionView.big_button(UiTheme.I_PLAY, "Jouer" if Progress.stars_of(m.id) == 0 else "Rejouer", UiTheme.GOOD)
		play.pressed.connect(func() -> void: _launch_mission(m.id, true))
		row.add_child(play)


func _launch_mission(id: String, fresh: bool) -> void:
	Progress.start_mission(id, fresh)
	get_tree().change_scene_to_file(GAME_SCENE)


# =====================================================================================
# Boutique
# =====================================================================================

func _build_shop_screen() -> void:
	_shop_screen = MarginContainer.new()
	_shop_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		_shop_screen.add_theme_constant_override("margin_" + side, 28)
	_shop_screen.add_theme_constant_override("margin_top", 72)
	add_child(_shop_screen)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BG, 0.96), 20, UiTheme.BORDER, 2, 10))
	_shop_screen.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(m)
	var view := ShopView.new(4)
	view.closed.connect(func() -> void: _show(_home))
	m.add_child(view)
