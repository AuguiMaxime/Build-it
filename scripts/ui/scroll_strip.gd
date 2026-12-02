class_name ScrollStrip
extends VBoxContainer
## Rangée défilante horizontale : flèches ◀ ▶ de chaque côté et, en option, une
## barre de défilement épaisse dessous (facile à attraper au doigt).
## Les flèches se grisent au bout de la rangée et disparaissent si tout tient à l'écran.

const I_LEFT := ""
const I_RIGHT := ""

var scroll: ScrollContainer
var _left: Button
var _right: Button
var _bar: HScrollBar
var _tween: Tween


func _init(content: Control, height: float, with_bar := true) -> void:
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	_left = _arrow(I_LEFT, height)
	_left.pressed.connect(page.bind(-1))
	row.add_child(_left)
	scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.custom_minimum_size.y = height
	scroll.add_child(content)
	row.add_child(scroll)
	_right = _arrow(I_RIGHT, height)
	_right.pressed.connect(page.bind(1))
	row.add_child(_right)
	if with_bar:
		# Barre « slider » reliée au défilement
		_bar = HScrollBar.new()
		_bar.custom_minimum_size.y = 14
		_bar.add_theme_stylebox_override("scroll", UiTheme.box(Color(0, 0, 0, 0.35), 7, Color.TRANSPARENT, 0, 0))
		var grab := UiTheme.box(UiTheme.ACCENT, 7, UiTheme.ACCENT_DARK, 1, 0)
		_bar.add_theme_stylebox_override("grabber", grab)
		_bar.add_theme_stylebox_override("grabber_highlight", UiTheme.box(UiTheme.ACCENT.lightened(0.2), 7, UiTheme.ACCENT_DARK, 1, 0))
		_bar.add_theme_stylebox_override("grabber_pressed", UiTheme.box(UiTheme.ACCENT.lightened(0.3), 7, UiTheme.ACCENT_DARK, 1, 0))
		_bar.value_changed.connect(func(v: float) -> void: scroll.scroll_horizontal = int(v))
		add_child(_bar)


func _arrow(code: String, height: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, height)
	b.text = code
	b.add_theme_font_override("font", UiTheme.icon_font())
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_color_override("font_color", UiTheme.ACCENT)
	b.add_theme_color_override("font_disabled_color", Color(UiTheme.MUTED, 0.35))
	b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.BORDER, 2, 0))
	b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.BG_LIGHT.lightened(0.1), 12, UiTheme.ACCENT, 2, 0))
	b.add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.ACCENT_DARK, 12, UiTheme.ACCENT, 2, 0))
	b.add_theme_stylebox_override("disabled", UiTheme.box(Color(UiTheme.BG_LIGHT, 0.5), 12, Color(UiTheme.BORDER, 0.4), 1, 0))
	return b


## Fait défiler d'environ une page (80 % de la largeur visible)
func page(dir: int) -> void:
	var target := clampf(scroll.scroll_horizontal + dir * scroll.size.x * 0.8, 0.0, _max_scroll())
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(scroll, "scroll_horizontal", int(target), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reset() -> void:
	if _tween:
		_tween.kill()
	scroll.scroll_horizontal = 0


func _max_scroll() -> float:
	var content_w := 0.0
	if scroll.get_child_count() > 0:
		content_w = (scroll.get_child(0) as Control).get_combined_minimum_size().x
	return maxf(0.0, content_w - scroll.size.x)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var mx := _max_scroll()
	var overflow := mx > 1.0
	_left.visible = overflow
	_right.visible = overflow
	_left.disabled = scroll.scroll_horizontal <= 0
	_right.disabled = scroll.scroll_horizontal >= mx - 1.0
	if _bar:
		_bar.visible = overflow
		_bar.max_value = mx + scroll.size.x
		_bar.page = scroll.size.x
		if not is_equal_approx(_bar.value, scroll.scroll_horizontal):
			_bar.set_value_no_signal(scroll.scroll_horizontal)
