class_name UiTheme
extends RefCounted
## Thème visuel du jeu : police Fredoka, icônes Material, panneaux arrondis.
## Tout est généré en code : changer les couleurs ici change tout le jeu.

const FONT_PATH := "res://assets/fonts/Fredoka.ttf"
const ICON_FONT_PATH := "res://assets/fonts/MaterialIcons-Regular.ttf"

const BG := Color("1b1f33")
const BG_LIGHT := Color("2a3052")
const BORDER := Color("454d80")
const ACCENT := Color("ffc93c")
const ACCENT_DARK := Color("e0a100")
const TEXT := Color("f5f6fa")
const MUTED := Color("a4b0d0")
const GOOD := Color("2ecc71")
const BAD := Color("ff6b6b")
const MONEY := Color("7bed9f")

# Icônes (MaterialIcons)
const I_MONEY := ""
const I_PEOPLE := ""
const I_STAR := ""
const I_STAR_HALF := ""
const I_STAR_EMPTY := ""
const I_SUN := ""
const I_PAUSE := ""
const I_PLAY := ""
const I_FAST := ""
const I_STATS := ""
const I_STAFF := ""
const I_MENU := ""
const I_TROPHY := ""
const I_PATH := ""
const I_BULLDOZER := ""
const I_CHECK := ""
const I_CLOSE := ""
const I_INFO := ""
const I_LOCK := ""
const I_WARNING := ""
const I_BUILD := ""
const I_ADD := ""
const I_REMOVE := ""
const I_TRENDING_UP := ""
const I_TRENDING_DOWN := ""
const I_SAD := ""
const I_HAPPY := ""
const I_TICKET := ""
const I_TOKEN := "\ue638"
const I_SHOP := "\ue8d1"
const I_PETS := "\ue91d"
const I_MAP := "\ue55b"
const I_FLAG := "\ue153"
const I_HOME := "\ue88a"
const I_REPLAY := "\ue042"
const I_NEXT := "\ue5c8"
const I_BACK := "\ue5c4"
const I_EVENT := "\ue878"
const I_IDEA := ""

static var _font: FontVariation
static var _bold: FontVariation
static var _icons: FontFile
static var _theme: Theme


static func font() -> Font:
	if _font == null:
		_font = _variation(500)
	return _font


static func font_bold() -> Font:
	if _bold == null:
		_bold = _variation(650)
	return _bold


static func icon_font() -> Font:
	if _icons == null:
		_icons = load(ICON_FONT_PATH)
	return _icons


static func _variation(weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(FONT_PATH)
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	return fv


static func box(bg: Color, radius := 14, border := Color.TRANSPARENT, border_w := 0, shadow := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.anti_aliasing = true
	return sb


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18

	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", box(Color(BG, 0.94), 18, BORDER, 2, 10))
	t.set_stylebox("panel", "Panel", box(Color(BG, 0.94), 18, BORDER, 2, 10))

	# Boutons
	var normal := box(BG_LIGHT, 12, BORDER, 2)
	var hover := box(BG_LIGHT.lightened(0.12), 12, ACCENT, 2)
	var pressed := box(ACCENT, 12, ACCENT_DARK, 2)
	var disabled := box(Color(BG_LIGHT, 0.5), 12, Color(BORDER, 0.4), 2)
	for st in [normal, hover, pressed, disabled]:
		st.content_margin_left = 12
		st.content_margin_right = 12
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", BG)
	t.set_color("font_hover_pressed_color", "Button", BG)
	t.set_color("font_disabled_color", "Button", Color(TEXT, 0.35))
	t.set_font("font", "Button", font_bold())

	# Barres de progression
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.35), 8))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 8))

	# Défilement : barres fines
	var grabber := box(Color(TEXT, 0.25), 4)
	t.set_stylebox("grabber", "HScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "HScrollBar", grabber)
	t.set_stylebox("scroll", "HScrollBar", box(Color(0, 0, 0, 0.15), 4))
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.15), 4))
	_theme = t
	return t


## Label d'icône (police MaterialIcons)
static func icon(code: String, size := 22, color := TEXT) -> Label:
	var l := Label.new()
	l.text = code
	l.add_theme_font_override("font", icon_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func label(text := "", size := 18, color := TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font_bold())
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Bouton avec icône seule (ou icône + texte)
static func icon_button(code: String, text := "", size := 22) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(48, 48)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 6)
	var ic := icon(code, size)
	row.add_child(ic)
	if text != "":
		var l := label(text, 17, TEXT, true)
		row.add_child(l)
		b.custom_minimum_size.x = 0
		# Le bouton doit être assez large pour son contenu
		b.custom_minimum_size.x = 28 + size + l.get_minimum_size().x
	b.add_child(row)
	return b


## Capsule (fond arrondi) pour les compteurs de la barre du haut
static func pill(bg := Color(BG, 0.88)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(bg, 22, Color(BORDER, 0.8), 2, 6)
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	p.add_theme_stylebox_override("panel", sb)
	return p


## Rangée d'étoiles (0..5 par demi-étoiles)
static func stars_text(value: float) -> String:
	var s := ""
	for i in 5:
		if value >= i + 1:
			s += I_STAR
		elif value >= i + 0.5:
			s += I_STAR_HALF
		else:
			s += I_STAR_EMPTY
	return s


static func money(v: int) -> String:
	var neg := v < 0
	var s := str(absi(v))
	var out := ""
	var sep := " " if TranslationServer.get_locale().begins_with("fr") else ","
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out + " $"
