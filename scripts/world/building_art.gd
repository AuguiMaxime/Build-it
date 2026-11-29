class_name BuildingArt
extends RefCounted
## Dessin procédural des bâtiments en isométrique, sans aucune image.
## Repère : (u, v) en cases sur l'emprise (0..size), h en pixels vers le haut.
## p(u, v, h) donne la position écran relative au nœud du bâtiment.
## Chaque style (BuildingData.art) a sa fonction ; t = temps d'animation.

const UX := Vector2(32, 16) ## +1 case sur u
const VY := Vector2(-32, 16) ## +1 case sur v
const RX := 45.25 ## demi-axe x écran d'un cercle de rayon 1 case
const RY := 22.63 ## demi-axe y écran

## Styles qui s'animent même à l'arrêt (eau...)
const ALWAYS_ANIMATED := [&"fountain", &"flume", &"pond", &"lamp"]

static var _ci: CanvasItem
static var _o: Vector2
static var _tint: Color
static var _t: float
static var _on: bool
static var _d: BuildingData
static var _sz: Vector2


## Dessine le bâtiment. Renvoie la hauteur (px) du sommet, pour placer les étiquettes.
static func draw(ci: CanvasItem, d: BuildingData, top_vertex: Vector2, tint: Color, t: float, running: bool, level: int) -> float:
	_ci = ci
	_o = top_vertex
	_tint = tint
	_t = t
	_on = running
	_d = d
	_sz = Vector2(d.size)
	# Ombre portée au sol
	poly([p(0, 0), p(_sz.x, 0), p(_sz.x, _sz.y), p(0, _sz.y)], Color(0, 0, 0, 0.18))
	var top := 40.0
	match d.art:
		&"carousel": top = _carousel()
		&"cups": top = _cups()
		&"bumper": top = _bumper()
		&"train": top = _train()
		&"wheel": top = _wheel()
		&"swings": top = _swings()
		&"castle": top = _castle()
		&"flume": top = _flume()
		&"ship": top = _ship()
		&"coaster": top = _coaster(false)
		&"looping": top = _coaster(true)
		&"tower": top = _tower()
		&"stall": top = _stall()
		&"house": top = _house()
		&"bench": top = _bench()
		&"gazebo": top = _gazebo()
		&"bin": top = _bin()
		&"tree": top = _tree()
		&"palm": top = _palm()
		&"hedge": top = _hedge()
		&"flowers": top = _flowers()
		&"lamp": top = _lamp()
		&"fountain": top = _fountain()
		&"arch": top = _arch()
		&"pond": top = _pond()
		&"statue": top = _statue()
		&"garden": top = _garden()
		_: top = _block()
	# Petits drapeaux dorés selon le niveau d'amélioration
	for i in level - 1:
		var fu := 0.25 + i * 0.35
		line(p(fu, _sz.y - 0.1, 0), p(fu, _sz.y - 0.1, 22), Color("dfe6e9"), 1.5)
		poly([p(fu, _sz.y - 0.1, 22), p(fu + 0.3, _sz.y - 0.1, 19), p(fu, _sz.y - 0.1, 16)], Color("feca57"))
	return top


# =====================================================================================
# Primitives
# =====================================================================================

static func p(u: float, v: float, h := 0.0) -> Vector2:
	return _o + UX * u + VY * v + Vector2(0, -h)


static func c(col: Color) -> Color:
	return col * _tint


static func poly(pts: Array, col: Color) -> void:
	var arr := PackedVector2Array(pts)
	if arr.size() >= 3:
		_ci.draw_colored_polygon(arr, c(col))


static func line(a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	_ci.draw_line(a, b, c(col), w, true)


static func outline(pts: Array, col: Color, w := 1.0) -> void:
	var arr := PackedVector2Array(pts)
	arr.append(arr[0])
	_ci.draw_polyline(arr, c(col), w, true)


## Pavé : faces visibles (avant-gauche v=v1, avant-droite u=u1, dessus)
static func box(u0: float, v0: float, u1: float, v1: float, h0: float, h1: float, col: Color, edge := true) -> void:
	poly([p(u0, v1, h0), p(u1, v1, h0), p(u1, v1, h1), p(u0, v1, h1)], col.darkened(0.18))
	poly([p(u1, v0, h0), p(u1, v1, h0), p(u1, v1, h1), p(u1, v0, h1)], col.darkened(0.38))
	var top := [p(u0, v0, h1), p(u1, v0, h1), p(u1, v1, h1), p(u0, v1, h1)]
	poly(top, col.lightened(0.06))
	if edge:
		outline(top, col.darkened(0.5), 1.0)


## Toit à deux pans, faîtage parallèle à u
static func gable(u0: float, v0: float, u1: float, v1: float, h0: float, h1: float, col: Color) -> void:
	var vm := (v0 + v1) * 0.5
	poly([p(u0, v0, h0), p(u1, v0, h0), p(u1, vm, h1), p(u0, vm, h1)], col.lightened(0.1))
	poly([p(u1, v0, h0), p(u1, v1, h0), p(u1, vm, h1)], col.darkened(0.3))
	poly([p(u0, vm, h1), p(u1, vm, h1), p(u1, v1, h0), p(u0, v1, h0)], col.darkened(0.08))
	line(p(u0, vm, h1), p(u1, vm, h1), col.lightened(0.3), 1.5)


## Toit en pyramide, avec rayures optionnelles (une face sur deux)
static func pyramid(u0: float, v0: float, u1: float, v1: float, h0: float, h1: float, col: Color, stripe := Color.TRANSPARENT) -> void:
	var apex := p((u0 + u1) * 0.5, (v0 + v1) * 0.5, h1)
	poly([p(u0, v0, h0), p(u1, v0, h0), apex], col.lightened(0.15))
	poly([p(u0, v0, h0), p(u0, v1, h0), apex], col.lightened(0.05))
	poly([p(u0, v1, h0), p(u1, v1, h0), apex], stripe.darkened(0.05) if stripe.a > 0 else col.darkened(0.08))
	poly([p(u1, v0, h0), p(u1, v1, h0), apex], col.darkened(0.3))


static func ellipse(cu: float, cv: float, r: float, h: float, a0 := 0.0, a1 := TAU, n := 24) -> PackedVector2Array:
	var ctr := p(cu, cv, h)
	var out := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(ctr + Vector2(cos(a) * RX * r, sin(a) * RY * r))
	return out


static func disc(cu: float, cv: float, r: float, h: float, col: Color) -> void:
	_ci.draw_colored_polygon(ellipse(cu, cv, r, h), c(col))


static func cylinder(cu: float, cv: float, r: float, h0: float, h1: float, col: Color) -> void:
	var side := ellipse(cu, cv, r, h0, 0.0, PI, 14)
	side.append_array(ellipse(cu, cv, r, h1, PI, 0.0, 14))
	_ci.draw_colored_polygon(side, c(col.darkened(0.22)))
	disc(cu, cv, r, h1, col.lightened(0.05))


## Cône (toit de manège), rayé, rayures qui tournent si spin != 0
static func cone(cu: float, cv: float, r: float, h0: float, h1: float, col: Color, col2: Color, spin := 0.0, n := 12) -> void:
	var apex := p(cu, cv, h1)
	var seg := TAU / n
	for i in n:
		var a0 := i * seg + spin
		var a1 := a0 + seg
		# Ne dessine que la moitié avant (visible)
		var am := fposmod((a0 + a1) * 0.5, TAU)
		if am > PI:
			continue
		var pa := ellipse(cu, cv, r, h0, a0, a1, 2)
		var col_i := col if i % 2 == 0 else col2
		col_i = col_i.darkened(0.25 * absf(cos(am)) * (1.0 if cos(am) > 0 else 0.4))
		poly([apex, pa[0], pa[1], pa[2]], col_i)
	line(apex, apex + Vector2(0, -6), Color("2d3436"), 1.5)
	_ci.draw_circle(apex + Vector2(0, -7), 2.5, c(col2))


## Petit panneau avec l'icône du bâtiment
static func sign_board(at: Vector2, size := 16) -> void:
	var font := UiTheme.icon_font()
	var w := font.get_string_size(_d.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var r := Rect2(at - Vector2(w * 0.5 + 3, size * 0.5 + 3), Vector2(w + 6, size + 6))
	_ci.draw_rect(r, c(Color.WHITE))
	_ci.draw_rect(r, c(_d.color.darkened(0.4)), false, 1.0)
	_ci.draw_string(font, Vector2(at.x - w * 0.5, at.y + size * 0.5 - 1), _d.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c(_d.color.darkened(0.35)))


static func person(at: Vector2, col: Color) -> void:
	_ci.draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 5)), c(col))
	_ci.draw_circle(at + Vector2(0, -9), 2.0, c(Color("f5cba7")))


# =====================================================================================
# Attractions
# =====================================================================================

static func _carousel() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var r := minf(_sz.x, _sz.y) * 0.45
	var spin := _t * 1.5 if _on else 0.0
	cylinder(cu, cv, r, 0, 6, _d.color.darkened(0.2))
	# Poteaux + chevaux qui tournent
	for i in 8:
		var a := spin + i * TAU / 8.0
		if sin(a) < -0.2:
			continue
		var bob := sin(_t * 4.0 + i) * 3.0 if _on else 0.0
		var pu := cu + cos(a) * r * 0.75
		var pv := cv + sin(a) * r * 0.75
		line(p(pu, pv, 6), p(pu, pv, 30), Color("dfe6e9"), 1.5)
		_ci.draw_rect(Rect2(p(pu, pv, 14 + bob) + Vector2(-4, -3), Vector2(8, 5)), c(Color.WHITE if i % 2 else _d.accent))
	cylinder(cu, cv, r * 0.3, 6, 30, _d.accent)
	cone(cu, cv, r * 1.05, 30, 52, _d.color, _d.accent, spin)
	return 60.0


static func _cups() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var r := minf(_sz.x, _sz.y) * 0.46
	cylinder(cu, cv, r, 0, 5, _d.accent.darkened(0.2))
	var spin := _t * 2.0 if _on else 0.0
	var cups := []
	for i in 4:
		var a := spin + i * TAU / 4.0
		cups.append([sin(a), a])
	cups.sort_custom(func(x, y): return x[0] < y[0])
	for cp in cups:
		var a: float = cp[1]
		var pu := cu + cos(a) * r * 0.55
		var pv := cv + sin(a) * r * 0.55
		var col := _d.color if int(round(a / (TAU / 4.0))) % 2 == 0 else _d.color.lightened(0.3)
		cylinder(pu, pv, 0.28, 5, 17, col)
		disc(pu, pv, 0.2, 17, col.darkened(0.45))
		person(p(pu, pv, 14), Color("74b9ff"))
	# Théière centrale
	cylinder(cu, cv, 0.25, 5, 22, Color.WHITE)
	cone(cu, cv, 0.3, 22, 32, _d.color, Color.WHITE)
	return 36.0


static func _bumper() -> float:
	# Piste + barrière
	box(0.1, 0.1, _sz.x - 0.1, _sz.y - 0.1, 0, 4, Color("2d3436"))
	# Voitures
	for i in 5:
		var k := float(i) * 1.7
		var ph := _t * (1.2 + i * 0.13) if _on else k
		var u := 0.5 + (sin(ph + k) * 0.5 + 0.5) * (_sz.x - 1.0)
		var v := 0.5 + (cos(ph * 1.3 + k) * 0.5 + 0.5) * (_sz.y - 1.0)
		var col: Color = [Color("e74c3c"), Color("f1c40f"), Color("2ecc71"), Color("9b59b6"), Color("ecf0f1")][i]
		box(u - 0.18, v - 0.14, u + 0.18, v + 0.14, 4, 10, col)
		line(p(u, v, 10), p(u, v, 30), Color("bdc3c7"), 1.0)
	# Poteaux d'angle + auvent rayé
	for corner in [Vector2(0.15, 0.15), Vector2(_sz.x - 0.15, 0.15), Vector2(_sz.x - 0.15, _sz.y - 0.15), Vector2(0.15, _sz.y - 0.15)]:
		line(p(corner.x, corner.y, 4), p(corner.x, corner.y, 30), Color("dfe6e9"), 2.0)
	box(0.05, 0.05, _sz.x - 0.05, _sz.y - 0.05, 30, 33, _d.color)
	pyramid(0.05, 0.05, _sz.x - 0.05, _sz.y - 0.05, 33, 46, _d.color, _d.accent)
	return 50.0


static func _train() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	# Herbe + voie ovale
	var ru := _sz.x * 0.42
	var rv := _sz.y * 0.36
	var track := PackedVector2Array()
	for i in 33:
		var a := i * TAU / 32.0
		track.append(p(cu + cos(a) * ru, cv + sin(a) * rv, 2))
	_ci.draw_polyline(track, c(Color("6d4c41")), 4.0, true)
	_ci.draw_polyline(track, c(Color("b2bec3")), 1.5, true)
	# Gare
	box(cu - 0.4, cv - 0.25, cu + 0.4, cv + 0.25, 0, 14, Color("ffeaa7"))
	gable(cu - 0.5, cv - 0.35, cu + 0.5, cv + 0.35, 14, 24, _d.accent)
	# Train (locomotive + wagons)
	var base := _t * 0.8 if _on else 0.6
	for i in 4:
		var a := base - i * 0.42
		var u := cu + cos(a) * ru
		var v := cv + sin(a) * rv
		var col := _d.accent if i == 0 else _d.color.lightened(0.1 * i)
		box(u - 0.17, v - 0.17, u + 0.17, v + 0.17, 2, 11 if i == 0 else 8, col)
		if i == 0:
			line(p(u, v, 11), p(u, v, 17), Color("2d3436"), 3.0)
	return 30.0


static func _wheel() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var scale := minf(_sz.x, _sz.y) / 3.0
	var R := 42.0 * scale
	var axle_h := R + 10.0
	var ctr := p(cu, cv, axle_h)
	var dir_u := UX.normalized()
	# Socle + pieds en A
	box(cu - 0.6, cv - 0.5, cu + 0.6, cv + 0.5, 0, 6, Color("95a5a6"))
	for s in [-1.0, 1.0]:
		line(p(cu + s * 0.9 * scale, cv - 0.25, 6), ctr, Color("7f8c8d"), 3.0)
		line(p(cu + s * 0.9 * scale, cv + 0.25, 6), ctr, Color("95a5a6"), 3.0)
	# Roue dans le plan (u, hauteur)
	var rot := _t * 0.4 if _on else 0.0
	var rim := PackedVector2Array()
	for i in 41:
		var a := i * TAU / 40.0
		rim.append(ctr + dir_u * cos(a) * R + Vector2(0, -sin(a) * R))
	for i in 12:
		var a := rot + i * TAU / 12.0
		line(ctr, ctr + dir_u * cos(a) * R + Vector2(0, -sin(a) * R), _d.color.lightened(0.3), 1.0)
	_ci.draw_polyline(rim, c(_d.color), 3.0, true)
	# Nacelles (toujours à l'horizontale)
	for i in 12:
		var a := rot + i * TAU / 12.0
		var pt := ctr + dir_u * cos(a) * R + Vector2(0, -sin(a) * R)
		var col: Color = [_d.accent, Color("ff7675"), Color("74b9ff"), Color("55efc4")][i % 4]
		_ci.draw_rect(Rect2(pt + Vector2(-4, 1), Vector2(8, 7)), c(col))
		_ci.draw_rect(Rect2(pt + Vector2(-5, 0), Vector2(10, 2)), c(col.darkened(0.3)))
	_ci.draw_circle(ctr, 4.0, c(Color("2d3436")))
	return axle_h + R + 6.0


static func _swings() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	cylinder(cu, cv, 0.5, 0, 6, Color("b2bec3"))
	cylinder(cu, cv, 0.12, 6, 60, Color("dfe6e9"))
	var spin := _t * 1.8 if _on else 0.0
	var spread := 1.25 if _on else 0.9
	var drop := 22.0 if _on else 34.0
	var top_h := 58.0
	for i in 12:
		var a := spin + i * TAU / 12.0
		var su := cu + cos(a) * 0.8
		var sv := cv + sin(a) * 0.8
		var tu := cu + cos(a) * spread
		var tv := cv + sin(a) * spread
		var seat := p(tu, tv, top_h - drop)
		line(p(su, sv, top_h), seat, Color("dfe6e9"), 1.0)
		_ci.draw_rect(Rect2(seat + Vector2(-3, -2), Vector2(6, 4)), c([_d.color, Color("fd79a8"), Color("fdcb6e")][i % 3]))
	cone(cu, cv, 0.9, top_h, top_h + 16, _d.color, _d.accent, spin)
	return top_h + 22.0


static func _castle() -> float:
	var h := 34.0 + _sz.x * 4.0
	var u0 := 0.25
	var v0 := 0.25
	var u1 := _sz.x - 0.25
	var v1 := _sz.y - 0.25
	box(u0, v0, u1, v1, 0, h, _d.color)
	# Créneaux
	var n := int(_sz.x * 3)
	for i in n:
		if i % 2 == 0:
			var a := u0 + (u1 - u0) * i / n
			box(a, v1 - 0.12, a + (u1 - u0) / n, v1, h, h + 6, _d.color)
	for i in int(_sz.y * 3):
		if i % 2 == 0:
			var b := v0 + (v1 - v0) * i / (_sz.y * 3)
			box(u1 - 0.12, b, u1, b + (v1 - v0) / (_sz.y * 3), h, h + 6, _d.color)
	# Porte + fenêtres
	var dm := (u0 + u1) * 0.5
	poly([p(dm - 0.25, v1, 0), p(dm + 0.25, v1, 0), p(dm + 0.25, v1, 18), p(dm, v1, 24), p(dm - 0.25, v1, 18)], Color("2d3436"))
	for i in 2:
		var wv := v0 + (v1 - v0) * (0.3 + 0.4 * i)
		poly([p(u1, wv - 0.1, h * 0.55), p(u1, wv + 0.1, h * 0.55), p(u1, wv + 0.1, h * 0.75), p(u1, wv - 0.1, h * 0.75)],
			Color("ffeaa7") if fmod(_t, 2.0) < 1.6 or not _on else Color("2d3436"))
	# Tours d'angle
	for corner in [Vector2(u0, v0), Vector2(u1, v0), Vector2(u0, v1), Vector2(u1, v1)]:
		cylinder(corner.x, corner.y, 0.28, 0, h + 14, _d.color.lightened(0.08))
		cone(corner.x, corner.y, 0.34, h + 14, h + 34, _d.accent, _d.accent.lightened(0.2))
	return h + 40.0


static func _flume() -> float:
	# Bassin d'eau + rivière ovale + colline avec descente
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	poly([p(0.1, 0.1), p(_sz.x - 0.1, 0.1), p(_sz.x - 0.1, _sz.y - 0.1), p(0.1, _sz.y - 0.1)], Color("27ae60").darkened(0.1))
	var ru := _sz.x * 0.4
	var rv := _sz.y * 0.36
	var river := PackedVector2Array()
	for i in 41:
		var a := i * TAU / 40.0
		river.append(p(cu + cos(a) * ru, cv + sin(a) * rv, 2))
	_ci.draw_polyline(river, c(Color("8d6e63")), 9.0, true)
	_ci.draw_polyline(river, c(_d.color.lightened(0.2)), 6.0, true)
	# Colline rocheuse
	box(cu - 0.6, cv - 0.5, cu + 0.6, cv + 0.5, 0, 26, Color("8d6e63"))
	pyramid(cu - 0.6, cv - 0.5, cu + 0.6, cv + 0.5, 26, 40, Color("6d4c41"))
	# Descente (toboggan)
	line(p(cu + 0.6, cv, 26), p(cu + ru, cv + rv * 0.3, 3), _d.color.lightened(0.3), 5.0)
	# Bûches
	for i in 3:
		var a := (_t * 0.6 if _on else 0.0) + i * TAU / 3.0
		var u := cu + cos(a) * ru
		var v := cv + sin(a) * rv
		box(u - 0.2, v - 0.1, u + 0.2, v + 0.1, 2, 7, _d.accent)
		person(p(u, v, 7), Color("ff7675"))
	# Éclaboussures
	if _on:
		for i in 5:
			var sp := p(cu + ru, cv + rv * 0.3, 4 + fmod(_t * 30.0 + i * 7.0, 14.0))
			_ci.draw_circle(sp + Vector2(i * 3 - 6, 0), 1.6, c(Color(1, 1, 1, 0.8)))
	return 48.0


static func _ship() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var pivot := p(cu, cv, 52)
	var dir_u := UX.normalized()
	# Portique
	for s in [-1.0, 1.0]:
		line(p(cu + s * 0.9, cv - 0.6, 0), pivot, Color("7f8c8d"), 3.0)
		line(p(cu + s * 0.9, cv + 0.6, 0), pivot, Color("95a5a6"), 3.0)
	var ang := sin(_t * 1.6) * 0.9 if _on else 0.0
	# Coque : forme de bateau dans le plan (u, hauteur), qui balance autour du pivot
	var pts := PackedVector2Array()
	var hull := [Vector2(-1.4, 28), Vector2(-1.1, 40), Vector2(1.1, 40), Vector2(1.4, 28), Vector2(0.9, 32), Vector2(-0.9, 32)]
	for q in hull:
		var x: float = q.x * 30.0
		var y: float = q.y
		var rx := x * cos(ang) - y * sin(ang)
		var ry := x * sin(ang) + y * cos(ang)
		pts.append(pivot + dir_u * rx + Vector2(0, ry))
	# Bras
	line(pivot, pts[1].lerp(pts[2], 0.25), Color("bdc3c7"), 2.0)
	line(pivot, pts[1].lerp(pts[2], 0.75), Color("bdc3c7"), 2.0)
	_ci.draw_colored_polygon(pts, c(_d.color))
	_ci.draw_polyline(PackedVector2Array([pts[0], pts[3]]), c(_d.color.darkened(0.4)), 2.0)
	# Voile / pavillon
	var mast_top := pivot + dir_u * (-18 * sin(ang)) + Vector2(0, 10)
	_ci.draw_circle(pivot, 3.0, c(Color("2d3436")))
	_ci.draw_colored_polygon(PackedVector2Array([mast_top, mast_top + Vector2(10, 4), mast_top + Vector2(0, 8)]), c(_d.accent))
	return 60.0


static func _coaster(loop: bool) -> float:
	var h_scale := _d.height / 40.0
	var n := 64
	var pts: Array[Vector2] = []
	var hs: Array[float] = []
	var mu := 0.35
	var mv := 0.35
	# Circuit en boucle autour de l'emprise, avec des bosses
	for i in n:
		var s := float(i) / n
		var a := s * TAU
		var u := _sz.x * 0.5 + cos(a) * (_sz.x * 0.5 - mu)
		var v := _sz.y * 0.5 + sin(a) * (_sz.y * 0.5 - mv)
		var h := 8.0 + maxf(0.0, sin(a * 2.0 + 0.6)) * 34.0 * h_scale + maxf(0.0, sin(a * 3.0 - 1.0)) * 14.0 * h_scale
		pts.append(Vector2(u, v))
		hs.append(h)
	# Supports (moitié arrière d'abord)
	for i in range(0, n, 3):
		var q := pts[i]
		line(p(q.x, q.y, 0), p(q.x, q.y, hs[i]), Color("7f8c8d").lerp(_d.accent, 0.3), 1.5)
	# Rails
	var rail := PackedVector2Array()
	var rail2 := PackedVector2Array()
	for i in n + 1:
		var q := pts[i % n]
		rail.append(p(q.x, q.y, hs[i % n]))
		rail2.append(p(q.x, q.y, hs[i % n] + 3))
	_ci.draw_polyline(rail, c(_d.color.darkened(0.2)), 3.0, true)
	_ci.draw_polyline(rail2, c(_d.color), 2.0, true)
	var top := 0.0
	for h in hs:
		top = maxf(top, h)
	# Looping vertical
	if loop:
		var lu := _sz.x * 0.5
		var lv := _sz.y - mv
		var R := 30.0
		var ctr := p(lu, lv, 8 + R)
		var dir_u := UX.normalized()
		var ring := PackedVector2Array()
		for i in 33:
			var a := i * TAU / 32.0
			ring.append(ctr + dir_u * cos(a) * R + Vector2(0, -sin(a) * R))
		_ci.draw_polyline(ring, c(_d.color.darkened(0.2)), 4.0, true)
		_ci.draw_polyline(ring, c(_d.color.lightened(0.1)), 2.0, true)
		line(p(lu, lv, 0), ctr + Vector2(0, R), Color("7f8c8d"), 2.0)
		top = maxf(top, 8 + 2 * R)
	# Gare
	box(0.15, _sz.y * 0.5 - 0.3, 0.75, _sz.y * 0.5 + 0.3, 0, 12, Color("dfe6e9"))
	gable(0.1, _sz.y * 0.5 - 0.4, 0.8, _sz.y * 0.5 + 0.4, 12, 20, _d.color)
	# Train
	var pos := (_t * 0.12) if _on else 0.5
	for k in 4:
		var f := fposmod(pos - k * 0.012, 1.0) * n
		var i0 := int(f) % n
		var i1 := (i0 + 1) % n
		var w := f - floorf(f)
		var q := pts[i0].lerp(pts[i1], w)
		var h := lerpf(hs[i0], hs[i1], w)
		var col := _d.accent if k == 0 else _d.accent.darkened(0.15)
		_ci.draw_rect(Rect2(p(q.x, q.y, h + 9) + Vector2(-5, -2), Vector2(10, 7)), c(col))
		person(p(q.x, q.y, h + 9), Color("ff7675"))
	return top + 12.0


static func _tower() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var H := 90.0 * _d.height / 40.0
	H = clampf(H, 90.0, 150.0)
	box(cu - 0.7, cv - 0.7, cu + 0.7, cv + 0.7, 0, 8, Color("b2bec3"))
	box(cu - 0.14, cv - 0.14, cu + 0.14, cv + 0.14, 8, H, _d.color)
	# Bandes de couleur sur la tour
	for i in 4:
		var hh := 20.0 + i * (H - 30.0) / 4.0
		box(cu - 0.16, cv - 0.16, cu + 0.16, cv + 0.16, hh, hh + 4, _d.accent, false)
	# Nacelle annulaire qui monte et chute
	var ride_h := 14.0
	if _on:
		var cycle := fmod(_t * 0.35, 1.0)
		ride_h = lerpf(14.0, H - 16.0, smoothstep(0.0, 0.7, cycle)) if cycle < 0.75 else lerpf(H - 16.0, 14.0, pow((cycle - 0.75) / 0.25, 2.0))
	cylinder(cu, cv, 0.42, ride_h, ride_h + 7, _d.accent)
	for i in 6:
		var a := i * TAU / 6.0
		if sin(a) > -0.2:
			person(p(cu + cos(a) * 0.42, cv + sin(a) * 0.42, ride_h + 2), Color("fdcb6e"))
	box(cu - 0.25, cv - 0.25, cu + 0.25, cv + 0.25, H, H + 8, _d.accent)
	_ci.draw_circle(p(cu, cv, H + 12), 3.0, c(Color("ff7675") if fmod(_t, 1.0) < 0.5 else Color("ffeaa7")))
	return H + 16.0


# =====================================================================================
# Commerces & services
# =====================================================================================

static func _stall() -> float:
	var u0 := 0.15
	var v0 := 0.15
	var u1 := _sz.x - 0.15
	var v1 := _sz.y - 0.15
	box(u0, v0, u1, v1, 0, 14, _d.color.lightened(0.15))
	# Comptoir sombre côté allée
	box(u0, v1 - 0.18, u1, v1, 0, 15, _d.color.darkened(0.2))
	# Poteaux + auvent rayé
	line(p(u0 + 0.05, v1, 15), p(u0 + 0.05, v1, 28), Color("dfe6e9"), 1.5)
	line(p(u1 - 0.05, v1, 15), p(u1 - 0.05, v1, 28), Color("dfe6e9"), 1.5)
	var n := int(_sz.x * 4)
	for i in n:
		var a := u0 + (u1 - u0) * i / n
		var b := u0 + (u1 - u0) * (i + 1) / n
		poly([p(a, v0, 32), p(b, v0, 32), p(b, v1 + 0.15, 25), p(a, v1 + 0.15, 25)], _d.accent if i % 2 == 0 else Color.WHITE)
	for i in int(_sz.y * 4):
		var a := v0 + (v1 + 0.15 - v0) * i / (_sz.y * 4)
		var b := v0 + (v1 + 0.15 - v0) * (i + 1) / (_sz.y * 4)
		var ha := lerpf(32.0, 25.0, (a - v0) / (v1 + 0.15 - v0))
		var hb := lerpf(32.0, 25.0, (b - v0) / (v1 + 0.15 - v0))
		poly([p(u1, a, ha), p(u1, b, hb), p(u1, b, hb - 3), p(u1, a, ha - 3)], (_d.accent if i % 2 == 0 else Color.WHITE).darkened(0.3))
	sign_board(p(_sz.x * 0.5, _sz.y * 0.5, 44), 14)
	return 54.0


static func _house() -> float:
	var u0 := 0.12
	var v0 := 0.12
	var u1 := _sz.x - 0.12
	var v1 := _sz.y - 0.12
	var wall_h := 20.0 + minf(_sz.x, _sz.y) * 4.0
	box(u0, v0, u1, v1, 0, wall_h, _d.color, false)
	# Porte + vitrines sur la façade avant-gauche
	var dm := (u0 + u1) * 0.5
	poly([p(dm - 0.15, v1, 0), p(dm + 0.15, v1, 0), p(dm + 0.15, v1, 13), p(dm - 0.15, v1, 13)], Color("5d4037"))
	for i in int(_sz.x):
		var wu := u0 + 0.2 + i
		if absf(wu + 0.15 - dm) < 0.3:
			continue
		if wu + 0.3 > u1:
			break
		poly([p(wu, v1, 7), p(wu + 0.3, v1, 7), p(wu + 0.3, v1, 15), p(wu, v1, 15)], Color("81ecec"))
	for i in int(_sz.y):
		var wv := v0 + 0.25 + i
		if wv + 0.3 > v1:
			break
		poly([p(u1, wv, 7), p(u1, wv + 0.3, 7), p(u1, wv + 0.3, 15), p(u1, wv, 15)], Color("74b9ff").darkened(0.2))
	# Auvent coloré au-dessus de la porte
	poly([p(dm - 0.3, v1, 16), p(dm + 0.3, v1, 16), p(dm + 0.3, v1 + 0.2, 12), p(dm - 0.3, v1 + 0.2, 12)], _d.accent)
	# Toit
	if _sz.x >= _sz.y:
		gable(u0 - 0.06, v0 - 0.06, u1 + 0.06, v1 + 0.06, wall_h, wall_h + 10 + _sz.y * 4, _d.accent)
	else:
		pyramid(u0 - 0.06, v0 - 0.06, u1 + 0.06, v1 + 0.06, wall_h, wall_h + 14, _d.accent)
	sign_board(p(_sz.x * 0.5, _sz.y * 0.5, wall_h + 16 + _sz.y * 4), 16)
	# Terrasse (parasols) pour les restaurants
	if _d.category == BuildingData.Category.FOOD and _sz.x >= 2 and _sz.y >= 2:
		pass
	return wall_h + 26.0 + _sz.y * 4


static func _bench() -> float:
	box(0.2, 0.42, 0.8, 0.62, 0, 6, _d.color)
	box(0.2, 0.3, 0.8, 0.38, 0, 14, _d.color.darkened(0.1))
	line(p(0.25, 0.6, 0), p(0.25, 0.6, 5), _d.accent, 2.0)
	line(p(0.75, 0.6, 0), p(0.75, 0.6, 5), _d.accent, 2.0)
	return 18.0


static func _gazebo() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	cylinder(cu, cv, 0.85, 0, 4, Color("dfe6e9"))
	for i in 6:
		var a := i * TAU / 6.0
		if sin(a) > -0.3:
			line(p(cu + cos(a) * 0.7, cv + sin(a) * 0.7, 4), p(cu + cos(a) * 0.7, cv + sin(a) * 0.7, 28), Color.WHITE, 2.0)
	box(cu - 0.3, cv - 0.1, cu + 0.3, cv + 0.1, 4, 9, Color("a0522d"))
	cone(cu, cv, 0.95, 28, 44, _d.accent, _d.accent.lightened(0.25))
	return 48.0


static func _bin() -> float:
	cylinder(0.5, 0.5, 0.16, 0, 12, _d.color)
	disc(0.5, 0.5, 0.17, 13, _d.accent)
	if _d.bin_radius > 3:
		cylinder(0.2, 0.75, 0.12, 0, 10, Color("fdcb6e"))
		cylinder(0.78, 0.25, 0.12, 0, 10, Color("e74c3c"))
	return 18.0


# =====================================================================================
# Décor
# =====================================================================================

static func _tree() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	box(cu - 0.06, cv - 0.06, cu + 0.06, cv + 0.06, 0, 14, _d.accent, false)
	var sway := sin(_t * 0.8 + _o.x * 0.01) * 1.0
	for layer in [[16.0, 0.38, 0.0], [26.0, 0.3, 0.1], [34.0, 0.2, 0.25]]:
		var ctr := p(cu, cv, layer[0]) + Vector2(sway, 0)
		_ci.draw_circle(ctr, 18.0 * layer[1] / 0.38 * 0.9, c(_d.color.darkened(0.15).lightened(layer[2])))
	_ci.draw_circle(p(cu, cv, 30) + Vector2(-4 + sway, -2), 4.0, c(_d.color.lightened(0.35)))
	return 46.0


static func _palm() -> float:
	var cu := 0.5
	var cv := 0.5
	var top := p(cu, cv, 40) + Vector2(4, 0)
	_ci.draw_polyline(PackedVector2Array([p(cu, cv, 0), p(cu, cv, 20) + Vector2(2, 0), top]), c(_d.accent), 4.0, true)
	for i in 7:
		var a := i * TAU / 7.0 + sin(_t + i) * 0.05
		var tip := top + Vector2(cos(a) * 18.0, sin(a) * 7.0 + 6.0)
		var mid := top + Vector2(cos(a) * 10.0, sin(a) * 4.0 - 3.0)
		_ci.draw_polyline(PackedVector2Array([top, mid, tip]), c(_d.color.darkened(0.1 * (i % 2))), 4.0, true)
	_ci.draw_circle(top, 3.0, c(Color("6d4c41")))
	return 48.0


static func _hedge() -> float:
	box(0.1, 0.1, 0.9, 0.9, 0, 14, _d.color)
	for i in 4:
		_ci.draw_circle(p(0.25 + 0.17 * i, 0.5, 15), 4.0, c(_d.color.lightened(0.12)))
	return 18.0


static func _flowers() -> float:
	box(0.12, 0.12, 0.88, 0.88, 0, 4, Color("6d4c41"))
	var cols := [_d.color, _d.accent, Color.WHITE, Color("a29bfe")]
	for i in 14:
		var u := 0.2 + fmod(i * 0.37, 0.6)
		var v := 0.2 + fmod(i * 0.61, 0.6)
		_ci.draw_circle(p(u, v, 6), 2.4, c(cols[i % 4]))
		_ci.draw_circle(p(u, v, 6), 0.9, c(Color("feca57")))
	return 10.0


static func _lamp() -> float:
	line(p(0.5, 0.5, 0), p(0.5, 0.5, 34), _d.color, 2.0)
	box(0.42, 0.42, 0.58, 0.58, 0, 3, _d.color)
	_ci.draw_circle(p(0.5, 0.5, 36), 6.0, c(Color(_d.accent, 0.35)))
	_ci.draw_circle(p(0.5, 0.5, 36), 3.0, c(_d.accent))
	return 42.0


static func _fountain() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var r := minf(_sz.x, _sz.y) * 0.45
	cylinder(cu, cv, r, 0, 7, _d.color)
	disc(cu, cv, r * 0.85, 7, _d.accent.darkened(0.1))
	# Reflets
	for i in 3:
		var a := _t * 0.7 + i * 2.1
		_ci.draw_circle(p(cu + cos(a) * r * 0.5, cv + sin(a) * r * 0.5, 7), 2.0, c(Color(1, 1, 1, 0.5)))
	cylinder(cu, cv, r * 0.25, 7, 18, _d.color.lightened(0.1))
	var jet_h := 26.0 + r * 10.0
	# Jets d'eau animés
	for i in 10:
		var ph := fmod(_t * 1.2 + i * 0.1, 1.0)
		var a := i * TAU / 10.0
		var dist := ph * r * 0.7
		var hh := 18.0 + sin(ph * PI) * jet_h
		_ci.draw_circle(p(cu + cos(a) * dist, cv + sin(a) * dist, hh), 1.8, c(Color(_d.accent.lightened(0.4), 0.9)))
	line(p(cu, cv, 18), p(cu, cv, 18 + jet_h), Color(1, 1, 1, 0.7), 2.0)
	return 22.0 + jet_h


static func _arch() -> float:
	for u in [0.25, _sz.x - 0.25]:
		box(u - 0.08, 0.42, u + 0.08, 0.58, 0, 30, _d.color)
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		var u := lerpf(0.25, _sz.x - 0.25, 0.5 - cos(a) * 0.5)
		pts.append(p(u, 0.5, 30 + sin(a) * 14))
	_ci.draw_polyline(pts, c(Color("27ae60")), 6.0, true)
	for i in range(0, 17, 2):
		_ci.draw_circle(pts[i], 3.0, c(_d.accent if i % 4 == 0 else Color.WHITE))
	return 50.0


static func _pond() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	var r := minf(_sz.x, _sz.y) * 0.46
	_ci.draw_colored_polygon(ellipse(cu, cv, r, 0), c(_d.accent))
	_ci.draw_colored_polygon(ellipse(cu, cv, r * 0.9, 1), c(_d.color))
	for i in 4:
		var a := _t * 0.4 + i * 1.6
		var ctr := p(cu + cos(a) * r * 0.45, cv + sin(a * 1.3) * r * 0.4, 1)
		_ci.draw_arc(ctr, 6.0, 0, PI, 8, c(Color(1, 1, 1, 0.45)), 1.0)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		_ci.draw_circle(p(cu + cos(a) * r * 0.95, cv + sin(a) * r * 0.95, 2), 4.0, c(_d.accent.lightened(0.1 * (i % 2))))
	# Nénuphars
	_ci.draw_circle(p(cu - 0.4, cv + 0.2, 2), 3.5, c(Color("27ae60")))
	_ci.draw_circle(p(cu - 0.4, cv + 0.2, 3), 1.5, c(Color("fd79a8")))
	return 12.0


static func _statue() -> float:
	var cu := _sz.x * 0.5
	var cv := _sz.y * 0.5
	box(cu - 0.7, cv - 0.7, cu + 0.7, cv + 0.7, 0, 8, Color("95a5a6"))
	box(cu - 0.4, cv - 0.4, cu + 0.4, cv + 0.4, 8, 24, _d.color)
	cylinder(cu, cv, 0.2, 24, 60, _d.accent)
	_ci.draw_circle(p(cu, cv, 68), 7.0, c(_d.accent.lightened(0.1)))
	line(p(cu, cv, 54), p(cu + 0.5, cv - 0.2, 80), _d.accent, 4.0)
	_ci.draw_circle(p(cu + 0.5, cv - 0.2, 82), 4.0, c(Color("feca57")))
	return 90.0


static func _garden() -> float:
	poly([p(0.05, 0.05), p(_sz.x - 0.05, 0.05), p(_sz.x - 0.05, _sz.y - 0.05), p(0.05, _sz.y - 0.05)], Color("dfe6e9"))
	# Sable ratissé
	for i in 6:
		var v := 0.3 + i * (_sz.y - 0.6) / 5.0
		line(p(0.2, v, 0), p(_sz.x * 0.55, v, 0), Color("b2bec3"), 1.0)
	_ci.draw_colored_polygon(ellipse(_sz.x * 0.7, _sz.y * 0.6, 0.7, 1), c(Color("0abde3")))
	# Pont rouge
	var pts := PackedVector2Array()
	for i in 9:
		var a := PI * i / 8.0
		pts.append(p(_sz.x * 0.7, lerpf(_sz.y * 0.6 - 0.8, _sz.y * 0.6 + 0.8, i / 8.0), 2 + sin(a) * 10))
	_ci.draw_polyline(pts, c(_d.accent), 4.0, true)
	# Rochers + arbres taillés
	for q in [Vector2(0.5, 0.6), Vector2(1.2, 1.6)]:
		_ci.draw_circle(p(q.x, q.y, 3), 5.0, c(Color("636e72")))
	for q in [Vector2(0.5, _sz.y - 0.5), Vector2(_sz.x - 0.5, 0.5)]:
		box(q.x - 0.05, q.y - 0.05, q.x + 0.05, q.y + 0.05, 0, 10, Color("6d4c41"), false)
		_ci.draw_circle(p(q.x, q.y, 16), 9.0, c(Color("e84393").lightened(0.2)))
		_ci.draw_circle(p(q.x, q.y, 20), 6.0, c(Color("fd79a8")))
	# Lanterne
	box(_sz.x * 0.3 - 0.1, 0.4, _sz.x * 0.3 + 0.1, 0.6, 0, 18, Color("95a5a6"))
	pyramid(_sz.x * 0.3 - 0.18, 0.32, _sz.x * 0.3 + 0.18, 0.68, 18, 26, Color("7f8c8d"))
	return 30.0


static func _block() -> float:
	box(0.1, 0.1, _sz.x - 0.1, _sz.y - 0.1, 0, _d.height, _d.color)
	sign_board(p(_sz.x * 0.5, _sz.y * 0.5, _d.height + 12), 16)
	return _d.height + 20.0
