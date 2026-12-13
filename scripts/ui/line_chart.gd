class_name LineChart
extends Control
## Petit graphique pour le tableau de bord : une série par jour (courbe ou barres),
## avec la dernière valeur en gros et la plage min / max.

var title := ""
var color := Color("54a0ff")
var values: PackedFloat32Array = []
var days: PackedInt32Array = []
var bars := false ## barres (positives vertes / négatives rouges) plutôt qu'une courbe
var money := false


func _init(t: String, c: Color, as_bars := false, is_money := false) -> void:
	title = t
	color = c
	bars = as_bars
	money = is_money
	custom_minimum_size = Vector2(300, 180)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func set_data(v: PackedFloat32Array, d: PackedInt32Array) -> void:
	values = v
	days = d
	queue_redraw()


func _fmt(v: float) -> String:
	return UiTheme.money(int(v)) if money else str(int(round(v)))


func _draw() -> void:
	var font := UiTheme.font_bold()
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UiTheme.box(UiTheme.BG_LIGHT, 12, UiTheme.BORDER, 1, 0), r)
	draw_string(font, Vector2(12, 22), tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.MUTED)
	if values.is_empty():
		draw_string(font, Vector2(12, size.y * 0.55), tr("Données dès demain"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.MUTED)
		return
	var last := values[values.size() - 1]
	draw_string(font, Vector2(size.x - 12, 24), _fmt(last), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, 20,
		(UiTheme.GOOD if last >= 0 else UiTheme.BAD) if bars else color)
	var area := Rect2(12, 36, size.x - 24, size.y - 60)
	var lo := 0.0
	var hi := 0.0
	for v in values:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	if not bars:
		lo = values[0]
		for v in values:
			lo = minf(lo, v)
		lo = minf(lo, hi * 0.8) if hi > 0 else lo
	if is_equal_approx(hi, lo):
		hi = lo + 1.0
	var n := values.size()
	var y_of := func(v: float) -> float: return area.end.y - (v - lo) / (hi - lo) * area.size.y
	# Ligne du zéro
	if lo < 0.0 and hi > 0.0:
		var zy: float = y_of.call(0.0)
		draw_line(Vector2(area.position.x, zy), Vector2(area.end.x, zy), Color(UiTheme.MUTED, 0.4), 1.0)
	if bars:
		var w := area.size.x / n
		for i in n:
			var v := values[i]
			var y0: float = y_of.call(maxf(0.0, lo if lo > 0 else 0.0))
			var y1: float = y_of.call(v)
			var rect := Rect2(area.position.x + i * w + w * 0.15, minf(y0, y1), w * 0.7, maxf(1.0, absf(y1 - y0)))
			draw_rect(rect, UiTheme.GOOD if v >= 0 else UiTheme.BAD)
	else:
		var pts := PackedVector2Array()
		for i in n:
			var x := area.position.x + (area.size.x * i / maxf(1.0, n - 1))
			pts.append(Vector2(x, y_of.call(values[i])))
		if pts.size() >= 2:
			var fill := pts.duplicate()
			fill.append(Vector2(pts[pts.size() - 1].x, area.end.y))
			fill.append(Vector2(pts[0].x, area.end.y))
			draw_colored_polygon(fill, Color(color, 0.15))
			draw_polyline(pts, color, 2.5, true)
		draw_circle(pts[pts.size() - 1], 4.0, color)
	# Légende : jours couverts et plage
	draw_string(font, Vector2(12, size.y - 8), tr("J%d") % days[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.MUTED)
	draw_string(font, Vector2(size.x - 12, size.y - 8), tr("J%d") % days[days.size() - 1], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, 12, UiTheme.MUTED)
	draw_string(font, Vector2(size.x * 0.5, size.y - 8), tr("min %s · max %s") % [_fmt(lo if bars else lo), _fmt(hi)],
		HORIZONTAL_ALIGNMENT_CENTER, -1, 12, UiTheme.MUTED)
