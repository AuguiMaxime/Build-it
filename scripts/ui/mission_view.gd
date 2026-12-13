class_name MissionView
extends RefCounted
## Blocs d'interface communs au menu et à la partie : fiche de mission (briefing),
## étoiles, écran de fin.

const TERRAIN_ICONS := {
	"plaine": "", "foret": "", "lac": "", "montagne": "",
	"riviere": "", "cote": "", "ile": "", "savane": "",
}


## Trois étoiles de mission (pleines / vides)
static func stars_row(n: int, size := 30) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		row.add_child(UiTheme.icon(UiTheme.I_STAR if i < n else UiTheme.I_STAR_EMPTY, size,
			UiTheme.ACCENT if i < n else Color(UiTheme.MUTED, 0.5)))
	return row


static func chip(code: String, text: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiTheme.box(Color(color, 0.16), 14, Color(color, 0.6), 1)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	row.add_child(UiTheme.icon(code, 18, color))
	row.add_child(UiTheme.label(text, 15, UiTheme.TEXT))
	return p


## Fiche complète d'une mission
static func briefing(m: Dictionary, with_title := true) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	if with_title:
		var t := UiTheme.label(m.name, 28, UiTheme.TEXT, true)
		box.add_child(t)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	box.add_child(chips)
	chips.add_child(chip(UiTheme.I_MAP, m.place, Color("74b9ff")))
	chips.add_child(chip(TERRAIN_ICONS.get(m.terrain, UiTheme.I_MAP), Campaigns.TERRAIN_LABELS.get(m.terrain, m.terrain), Color("badc58")))
	chips.add_child(chip(UiTheme.I_EVENT, "%d jours" % int(m.days), Color("feca57")))
	chips.add_child(chip(UiTheme.I_MONEY, UiTheme.money(int(m.money)), UiTheme.MONEY))
	var desc := UiTheme.label(m.desc, 16, UiTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 300
	box.add_child(desc)

	box.add_child(_section(UiTheme.I_FLAG, "Objectifs"))
	for g in m.goals:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UiTheme.icon(UiTheme.I_CHECK, 20, UiTheme.ACCENT))
		row.add_child(UiTheme.label(Campaigns.goal_text(g), 17, UiTheme.TEXT))
		box.add_child(row)

	var mods := Campaigns.modifier_lines(m)
	if not mods.is_empty():
		box.add_child(_section(UiTheme.I_IDEA, "Bonus et malus"))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		box.add_child(flow)
		for line in mods:
			flow.add_child(chip(UiTheme.I_TRENDING_UP if line[1] else UiTheme.I_TRENDING_DOWN, line[0], UiTheme.GOOD if line[1] else UiTheme.BAD))

	box.add_child(_section(UiTheme.I_TROPHY, "Récompenses"))
	var rew := HFlowContainer.new()
	rew.add_theme_constant_override("h_separation", 6)
	rew.add_theme_constant_override("v_separation", 6)
	box.add_child(rew)
	rew.add_child(chip(UiTheme.I_TOKEN, "%d tickets d'or par étoile" % int(m.tokens), UiTheme.ACCENT))
	for id in m.get("unlocks", []):
		var ch := unlock_chip(String(id), "")
		if ch:
			rew.add_child(ch)
	var limit := int(m.days)
	box.add_child(UiTheme.label("3 étoiles avant le jour %d · 2 étoiles avant le jour %d" % [int(limit * 0.5), int(limit * 0.75)], 14, UiTheme.MUTED))
	return box


static func _section(code: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UiTheme.icon(code, 22, UiTheme.ACCENT))
	row.add_child(UiTheme.label(text, 19, UiTheme.TEXT, true))
	return row


## Puce d'un déblocage (bâtiment ou animal « animal_<id> »)
static func unlock_chip(id: String, prefix: String) -> PanelContainer:
	if id.begins_with("animal_"):
		var info := Animals.info(StringName(id.trim_prefix("animal_")))
		if info.is_empty():
			return null
		return chip(UiTheme.I_PETS, TranslationServer.translate(prefix) + TranslationServer.translate(info.name), Color("c8a165"))
	var d := Catalog.get_by_id(StringName(id))
	if d == null:
		return null
	return chip(d.icon, TranslationServer.translate(prefix) + TranslationServer.translate(d.display_name), d.category_color())


## Gros bouton coloré du style « jeu vidéo »
static func big_button(code: String, text: String, color: Color, dark_text := true) -> Button:
	var b := UiTheme.icon_button(code, text, 28)
	b.custom_minimum_size.y = 62
	b.add_theme_stylebox_override("normal", UiTheme.box(color, 16, color.darkened(0.35), 3, 8))
	b.add_theme_stylebox_override("hover", UiTheme.box(color.lightened(0.12), 16, Color.WHITE, 3, 8))
	b.add_theme_stylebox_override("pressed", UiTheme.box(color.darkened(0.12), 16, color.darkened(0.35), 3, 2))
	var lbl_col := UiTheme.BG if dark_text else UiTheme.TEXT
	for c in b.get_child(0).get_children():
		(c as Label).add_theme_color_override("font_color", lbl_col)
		(c as Label).add_theme_font_size_override("font_size", 22 if c.get_index() == 1 else 28)
	var tw := UiTheme.font_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	b.custom_minimum_size.x = tw + 28 + 6 + 56
	return b
