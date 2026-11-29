class_name BuildingArt
extends RefCounted
## Dessin procédural et animé des bâtiments en isométrique, sans aucune image.
##
## Deux repères :
## - "monde" (u, v) en cases sur l'emprise posée, h en pixels vers le haut ;
## - "local" (a, b) : a = largeur, b = profondeur, la FAÇADE est en b = profondeur.
##   L'orientation du bâtiment (0..3) fait tourner le repère local, donc chaque
##   style se dessine une seule fois, façade "devant", et s'oriente tout seul.
## Seules les faces visibles depuis la caméra (+u et +v) reçoivent des détails.

const UX := Vector2(32, 16) ## +1 case sur u
const VY := Vector2(-32, 16) ## +1 case sur v
const RX := 45.25 ## demi-axe x écran d'un cercle de rayon 1 case
const RY := 22.63 ## demi-axe y écran

## Styles qui s'animent même à l'arrêt (eau, lumières...)
const ALWAYS_ANIMATED := [&"fountain", &"flume", &"pond", &"lamp", &"boats", &"slides", &"cinema"]

static var _ci: CanvasItem
static var _o: Vector2
static var _tint: Color
static var _t: float
static var _on: bool
static var _d: BuildingData
static var _rot: int
static var _w: float ## largeur locale (a)
static var _dp: float ## profondeur locale (b)


## Dessine le bâtiment. Renvoie la hauteur (px) du sommet, pour placer les étiquettes.
static func draw(ci: CanvasItem, d: BuildingData, top_vertex: Vector2, tint: Color, t: float, running: bool, level: int, rot := 0) -> float:
	_ci = ci
	_o = top_vertex
	_tint = tint
	_t = t
	_on = running
	_d = d
	_rot = posmod(rot, 4)
	_w = d.size.x
	_dp = d.size.y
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
		&"observation": top = _observation()
		&"balloons_ride": top = _balloons_ride()
		&"boats": top = _boats()
		&"slides": top = _slides()
		&"cinema": top = _cinema()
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
	# Fanions dorés selon le niveau d'amélioration (sur la façade)
	for i in level - 1:
		var fa := 0.25 + i * 0.35
		var base := lp(fa, _dp - 0.08, 0)
		line(base, base + Vector2(0, -24), Color("dfe6e9"), 1.5)
		poly([base + Vector2(0, -24), base + Vector2(10, -21), base + Vector2(0, -17)], Color("feca57"))
	return top


# =====================================================================================
# Repères
# =====================================================================================

## Monde -> écran
static func p(u: float, v: float, h := 0.0) -> Vector2:
	return _o + UX * u + VY * v + Vector2(0, -h)


## Local -> monde (u, v)
static func lw(a: float, b: float) -> Vector2:
	match _rot:
		0: return Vector2(a, b)
		1: return Vector2(b, _w - a)
		2: return Vector2(_w - a, _dp - b)
		_: return Vector2(_dp - b, a)


## Local -> écran
static func lp(a: float, b: float, h := 0.0) -> Vector2:
	var q := lw(a, b)
	return p(q.x, q.y, h)


## Une face locale (normale +b = façade, +a = côté droit...) est-elle visible ?
static func face_visible(n: Vector2i) -> bool:
	var wn: Vector2i
	match _rot:
		0: wn = n
		1: wn = Vector2i(n.y, -n.x)
		2: wn = -n
		_: wn = Vector2i(-n.y, n.x)
	return wn == Vector2i(1, 0) or wn == Vector2i(0, 1)


## Direction écran (normalisée) de l'axe local a
static func dir_a() -> Vector2:
	return (lp(1, 0) - lp(0, 0)).normalized()


# =====================================================================================
# Primitives
# =====================================================================================

static func c(col: Color) -> Color:
	return col * _tint


static func poly(pts: Array, col: Color) -> void:
	var arr := PackedVector2Array(pts)
	if arr.size() >= 3:
		_ci.draw_colored_polygon(arr, c(col))


## Polygone en dégradé vertical (haut clair -> bas foncé)
static func gpoly(pts: Array, top_col: Color, bottom_col: Color) -> void:
	var arr := PackedVector2Array(pts)
	if arr.size() < 3:
		return
	var y0 := INF
	var y1 := -INF
	for q in arr:
		y0 = minf(y0, q.y)
		y1 = maxf(y1, q.y)
	var cols := PackedColorArray()
	for q in arr:
		var k := 0.0 if y1 <= y0 else (q.y - y0) / (y1 - y0)
		cols.append(c(top_col.lerp(bottom_col, k)))
	_ci.draw_polygon(arr, cols)


static func line(a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	_ci.draw_line(a, b, c(col), w, true)


static func outline(pts: Array, col: Color, w := 1.0) -> void:
	var arr := PackedVector2Array(pts)
	arr.append(arr[0])
	_ci.draw_polyline(arr, c(col), w, true)


static func dot(at: Vector2, r: float, col: Color) -> void:
	_ci.draw_circle(at, r, c(col))


## Pavé en coordonnées MONDE : faces visibles (v=v1, u=u1, dessus), en dégradé
static func wbox(u0: float, v0: float, u1: float, v1: float, h0: float, h1: float, col: Color, edge := true) -> void:
	gpoly([p(u0, v1, h0), p(u1, v1, h0), p(u1, v1, h1), p(u0, v1, h1)], col.darkened(0.1), col.darkened(0.3))
	gpoly([p(u1, v0, h0), p(u1, v1, h0), p(u1, v1, h1), p(u1, v0, h1)], col.darkened(0.32), col.darkened(0.5))
	var top := [p(u0, v0, h1), p(u1, v0, h1), p(u1, v1, h1), p(u0, v1, h1)]
	poly(top, col.lightened(0.08))
	if edge:
		outline(top, col.darkened(0.45), 1.0)
		line(p(u1, v1, h0), p(u1, v1, h1), col.darkened(0.45), 1.0)


## Pavé en coordonnées LOCALES
static func box(a0: float, b0: float, a1: float, b1: float, h0: float, h1: float, col: Color, edge := true) -> void:
	var q0 := lw(a0, b0)
	var q1 := lw(a1, b1)
	wbox(minf(q0.x, q1.x), minf(q0.y, q1.y), maxf(q0.x, q1.x), maxf(q0.y, q1.y), h0, h1, col, edge)


## Quadrilatère sur une face locale verticale b = cst (de a0 à a1, de h0 à h1)
static func face_b(b: float, a0: float, a1: float, h0: float, h1: float, col: Color) -> void:
	poly([lp(a0, b, h0), lp(a1, b, h0), lp(a1, b, h1), lp(a0, b, h1)], col)


## Quadrilatère sur une face locale verticale a = cst (de b0 à b1)
static func face_a(a: float, b0: float, b1: float, h0: float, h1: float, col: Color) -> void:
	poly([lp(a, b0, h0), lp(a, b1, h0), lp(a, b1, h1), lp(a, b0, h1)], col)


## Toit à deux pans, faîtage le long de l'axe local a, avec lignes de tuiles
static func gable(a0: float, b0: float, a1: float, b1: float, h0: float, h1: float, col: Color) -> void:
	var bm := (b0 + b1) * 0.5
	# Pans : on dessine d'abord celui qui est derrière
	var back := [lp(a0, b0, h0), lp(a1, b0, h0), lp(a1, bm, h1), lp(a0, bm, h1)]
	var front := [lp(a0, bm, h1), lp(a1, bm, h1), lp(a1, b1, h0), lp(a0, b1, h0)]
	var front_vis := face_visible(Vector2i(0, 1))
	poly(front if not front_vis else back, col.lightened(0.12))
	# Pignons
	for side in [[a0, Vector2i(-1, 0)], [a1, Vector2i(1, 0)]]:
		if face_visible(side[1]):
			poly([lp(side[0], b0, h0), lp(side[0], b1, h0), lp(side[0], bm, h1)], col.darkened(0.35))
	poly(back if not front_vis else front, col.darkened(0.05))
	# Tuiles : lignes parallèles au faîtage sur le pan visible
	var vis_b := b1 if front_vis else b0
	for i in range(1, 4):
		var k := i / 4.0
		var hb := lerpf(h1, h0, k)
		var bb := lerpf(bm, vis_b, k)
		line(lp(a0, bb, hb), lp(a1, bb, hb), col.darkened(0.25), 1.0)
	line(lp(a0, bm, h1), lp(a1, bm, h1), col.lightened(0.35), 2.0)


## Toit en pyramide (monde), rayures optionnelles
static func pyramid(a0: float, b0: float, a1: float, b1: float, h0: float, h1: float, col: Color, stripe := Color.TRANSPARENT) -> void:
	var q0 := lw(a0, b0)
	var q1 := lw(a1, b1)
	var u0 := minf(q0.x, q1.x)
	var u1 := maxf(q0.x, q1.x)
	var v0 := minf(q0.y, q1.y)
	var v1 := maxf(q0.y, q1.y)
	var apex := p((u0 + u1) * 0.5, (v0 + v1) * 0.5, h1)
	poly([p(u0, v0, h0), p(u1, v0, h0), apex], col.lightened(0.15))
	poly([p(u0, v0, h0), p(u0, v1, h0), apex], col.lightened(0.05))
	poly([p(u0, v1, h0), p(u1, v1, h0), apex], stripe if stripe.a > 0 else col.darkened(0.05))
	poly([p(u1, v0, h0), p(u1, v1, h0), apex], (stripe if stripe.a > 0 else col).darkened(0.28))
	outline([p(u0, v1, h0), p(u1, v1, h0), p(u1, v0, h0)], col.darkened(0.4), 1.0)


static func ellipse_w(cu: float, cv: float, r: float, h: float, a0 := 0.0, a1 := TAU, n := 24) -> PackedVector2Array:
	var ctr := p(cu, cv, h)
	var out := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(ctr + Vector2(cos(a) * RX * r, sin(a) * RY * r))
	return out


## Cercle au sol centré sur un point LOCAL
static func ellipse(ca: float, cb: float, r: float, h: float, a0 := 0.0, a1 := TAU, n := 24) -> PackedVector2Array:
	var q := lw(ca, cb)
	return ellipse_w(q.x, q.y, r, h, a0, a1, n)


static func disc(ca: float, cb: float, r: float, h: float, col: Color) -> void:
	_ci.draw_colored_polygon(ellipse(ca, cb, r, h), c(col))


static func ring(ca: float, cb: float, r: float, h: float, col: Color, w := 1.5) -> void:
	_ci.draw_polyline(ellipse(ca, cb, r, h, 0, TAU, 32), c(col), w, true)


static func cylinder(ca: float, cb: float, r: float, h0: float, h1: float, col: Color) -> void:
	var side := ellipse(ca, cb, r, h0, 0.0, PI, 16)
	side.append_array(ellipse(ca, cb, r, h1, PI, 0.0, 16))
	# Dégradé horizontal : plus clair à gauche
	var cols := PackedColorArray()
	var ctr := lp(ca, cb, 0).x
	for q in side:
		var k := clampf((q.x - ctr) / (RX * r) * 0.5 + 0.5, 0.0, 1.0)
		cols.append(c(col.darkened(0.1).lerp(col.darkened(0.45), k)))
	_ci.draw_polygon(side, cols)
	disc(ca, cb, r, h1, col.lightened(0.06))


## Cône rayé (toit de manège) ; rayures qui tournent avec spin ; festons et ampoules
static func cone(ca: float, cb: float, r: float, h0: float, h1: float, col: Color, col2: Color, spin := 0.0, n := 12, bulbs := false) -> void:
	var apex := lp(ca, cb, h1)
	var seg := TAU / n
	for i in n:
		var a0 := i * seg + spin
		var a1 := a0 + seg
		var am := fposmod((a0 + a1) * 0.5, TAU)
		if am > PI:
			continue
		var pa := ellipse(ca, cb, r, h0, a0, a1, 3)
		var col_i := col if i % 2 == 0 else col2
		col_i = col_i.darkened(clampf(cos(am) * 0.3, 0.0, 0.3))
		poly([apex, pa[0], pa[1], pa[2], pa[3]], col_i)
		# Feston sous la bordure
		var mid := pa[1].lerp(pa[2], 0.5)
		_ci.draw_circle(mid + Vector2(0, 2), RX * r * seg * 0.22, c(col_i.darkened(0.1)))
	if bulbs:
		for i in 16:
			var a := i * TAU / 16.0
			if sin(a) < -0.1:
				continue
			var lit := not _on or int(_t * 4.0 + i) % 2 == 0
			dot(ellipse(ca, cb, r, h0, a, a, 1)[0], 1.6, Color("fff59d") if lit else Color("f39c12"))
	line(apex, apex + Vector2(0, -7), Color("2d3436"), 1.5)
	poly([apex + Vector2(0, -7), apex + Vector2(9, -5), apex + Vector2(0, -2)], col2)


## Panneau-enseigne avec l'icône du bâtiment
static func sign_board(at: Vector2, size := 16) -> void:
	var font := UiTheme.icon_font()
	var w := font.get_string_size(_d.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var r := Rect2(at - Vector2(w * 0.5 + 4, size * 0.5 + 3), Vector2(w + 8, size + 6))
	_ci.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), c(Color(0, 0, 0, 0.25)))
	_ci.draw_rect(r, c(Color("fffaf0")))
	_ci.draw_rect(r, c(_d.color.darkened(0.45)), false, 1.5)
	_ci.draw_string(font, Vector2(at.x - w * 0.5, at.y + size * 0.5 - 1), _d.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c(_d.color.darkened(0.3)))


static func person(at: Vector2, col: Color) -> void:
	_ci.draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 5)), c(col))
	_ci.draw_circle(at + Vector2(0, -9), 2.0, c(Color("f5cba7")))


## Dallage sous les attractions et commerces (donne une base cohérente)
static func plaza(col := Color("d9d2c3")) -> void:
	var W := _d.footprint(_rot)
	poly([p(0, 0), p(W.x, 0), p(W.x, W.y), p(0, W.y)], col)
	for i in range(1, W.x * 2):
		line(p(i * 0.5, 0, 0), p(i * 0.5, W.y, 0), col.darkened(0.1), 1.0)
	for j in range(1, W.y * 2):
		line(p(0, j * 0.5, 0), p(W.x, j * 0.5, 0), col.darkened(0.1), 1.0)
	outline([p(0, 0), p(W.x, 0), p(W.x, W.y), p(0, W.y)], col.darkened(0.25), 1.5)


## Barrière basse le long des bords visibles
static func fence(h := 7.0, col := Color("ecf0f1")) -> void:
	var edges := [[Vector2(0, _dp), Vector2(_w, _dp), Vector2i(0, 1)], [Vector2(_w, 0), Vector2(_w, _dp), Vector2i(1, 0)],
		[Vector2(0, 0), Vector2(0, _dp), Vector2i(-1, 0)], [Vector2(0, 0), Vector2(_w, 0), Vector2i(0, -1)]]
	for e in edges:
		if not face_visible(e[2]):
			continue
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := int(a.distance_to(b) * 3)
		for i in n + 1:
			var q := a.lerp(b, float(i) / n)
			line(lp(q.x, q.y, 0), lp(q.x, q.y, h), col.darkened(0.25), 1.0)
		line(lp(a.x, a.y, h), lp(b.x, b.y, h), col, 1.5)


## Guirlande d'ampoules qui clignotent entre deux points
static func bulbs(a: Vector2, b: Vector2, n: int, sag := 3.0) -> void:
	for i in n + 1:
		var k := float(i) / n
		var q := a.lerp(b, k) + Vector2(0, sin(k * PI) * sag)
		var lit := int(_t * 3.0 + i) % 3 != 0
		dot(q, 1.5, Color("fff59d") if lit else Color("e67e22"))


## Fenêtre encadrée sur la façade avant (b = cst)
static func window_b(b: float, a: float, h0: float, w := 0.3, hh := 9.0, glass := Color("a8e6ef")) -> void:
	face_b(b, a - 0.03, a + w + 0.03, h0 - 1.5, h0 + hh + 1.5, Color("fdfdfd"))
	face_b(b, a, a + w, h0, h0 + hh, glass)
	line(lp(a + w * 0.5, b, h0), lp(a + w * 0.5, b, h0 + hh), Color("fdfdfd"), 1.0)
	face_b(b, a - 0.05, a + w + 0.05, h0 - 2.5, h0 - 1.0, Color("bdc3c7"))


static func window_a(a: float, b: float, h0: float, w := 0.3, hh := 9.0, glass := Color("74b9ff")) -> void:
	face_a(a, b - 0.03, b + w + 0.03, h0 - 1.5, h0 + hh + 1.5, Color("ecf0f1"))
	face_a(a, b, b + w, h0, h0 + hh, glass.darkened(0.15))
	line(lp(a, b + w * 0.5, h0), lp(a, b + w * 0.5, h0 + hh), Color("ecf0f1"), 1.0)


# =====================================================================================
# Attractions
# =====================================================================================

static func _carousel() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var r := minf(_w, _dp) * 0.46
	var spin := _t * 1.2 if _on else 0.0
	cylinder(ca, cb, r, 0, 7, _d.color.darkened(0.15))
	ring(ca, cb, r, 7, Color("f1c40f"), 2.0)
	disc(ca, cb, r * 0.92, 7.5, Color("fdebd0"))
	# Chevaux sur leurs barres, de l'arrière vers l'avant
	var items := []
	for i in 10:
		var a := spin + i * TAU / 10.0
		items.append([sin(a), a, i])
	items.sort_custom(func(x, y): return x[0] < y[0])
	cylinder(ca, cb, r * 0.32, 7, 34, _d.accent)
	for k in 6:
		var a := k * TAU / 6.0 + 0.3
		if sin(a) > 0:
			var q0 := ellipse(ca, cb, r * 0.32, 12, a, a, 1)[0]
			_ci.draw_rect(Rect2(q0 + Vector2(-2, -18), Vector2(4, 14)), c(Color("f8c471")))
	for it in items:
		var a: float = it[1]
		var i: int = it[2]
		var bob := sin(_t * 4.0 + i) * 3.0 if _on else 0.0
		var rr := r * 0.75
		var base := ellipse(ca, cb, rr, 8, a, a, 1)[0]
		var topp := ellipse(ca, cb, rr, 36, a, a, 1)[0]
		line(base, topp, Color("f1c40f"), 1.5)
		var hp := base + Vector2(0, -10 - bob)
		var hc := Color.WHITE if i % 2 else _d.color.lightened(0.3)
		_ci.draw_rect(Rect2(hp + Vector2(-5, -3), Vector2(10, 5)), c(hc))
		_ci.draw_rect(Rect2(hp + Vector2(3, -7), Vector2(3, 5)), c(hc))
		line(hp + Vector2(-4, 2), hp + Vector2(-4, 5), hc.darkened(0.3), 1.0)
		line(hp + Vector2(4, 2), hp + Vector2(4, 5), hc.darkened(0.3), 1.0)
	cone(ca, cb, r * 1.06, 36, 58, _d.color, _d.accent, spin, 16, true)
	return 66.0


static func _cups() -> float:
	plaza(Color("dfe6e9"))
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var r := minf(_w, _dp) * 0.46
	cylinder(ca, cb, r, 0, 5, _d.accent.darkened(0.25))
	ring(ca, cb, r * 0.7, 5, _d.accent.lightened(0.2), 2.0)
	var spin := _t * (2.6 if _d.id == &"twister" else 1.6) if _on else 0.0
	var cups := []
	for i in 5:
		var a := spin + i * TAU / 5.0
		cups.append([sin(a), a, i])
	cups.sort_custom(func(x, y): return x[0] < y[0])
	for cp in cups:
		var a: float = cp[1]
		var i: int = cp[2]
		var pa := ca + cos(a) * r * 0.58
		var pb := cb + sin(a) * r * 0.58
		var col := _d.color if i % 2 == 0 else _d.color.lightened(0.35)
		disc(pa, pb, 0.34, 5.5, Color.WHITE)
		cylinder(pa, pb, 0.27, 6, 17, col)
		disc(pa, pb, 0.21, 17, col.darkened(0.5))
		ring(pa, pb, 0.27, 17, Color.WHITE, 1.5)
		var hq := ellipse(pa, pb, 0.27, 12, 0, 0, 1)[0]
		_ci.draw_arc(hq + Vector2(3, 0), 3.0, -PI / 2, PI / 2, 6, c(col.darkened(0.2)), 2.0)
		person(lp(pa, pb, 15), [Color("74b9ff"), Color("ff7675"), Color("55efc4")][i % 3])
	cylinder(ca, cb, 0.24, 5, 22, Color.WHITE)
	cone(ca, cb, 0.32, 22, 34, _d.color, Color.WHITE, spin * 0.5, 8)
	return 38.0


static func _bumper() -> float:
	plaza(Color("bdc3c7"))
	box(0.1, 0.1, _w - 0.1, _dp - 0.1, 0, 3, Color("34495e"), false)
	# Damier sur la piste
	for i in int(_w * 2) - 1:
		for j in int(_dp * 2) - 1:
			if (i + j) % 2 == 0:
				var a := 0.15 + i * 0.5
				var b := 0.15 + j * 0.5
				poly([lp(a, b, 3), lp(a + 0.45, b, 3), lp(a + 0.45, b + 0.45, 3), lp(a, b + 0.45, 3)], Color("3d566e"))
	# Voitures (triées pour le recouvrement)
	var cars := []
	for i in 6:
		var k := float(i) * 1.7
		var ph := _t * (1.1 + i * 0.13) if _on else k
		var a := 0.5 + (sin(ph + k) * 0.5 + 0.5) * (_w - 1.0)
		var b := 0.5 + (cos(ph * 1.3 + k) * 0.5 + 0.5) * (_dp - 1.0)
		var q := lw(a, b)
		cars.append([q.x + q.y, a, b, i])
	cars.sort_custom(func(x, y): return x[0] < y[0])
	for car in cars:
		var a: float = car[1]
		var b: float = car[2]
		var i: int = car[3]
		var col: Color = [Color("e74c3c"), Color("f1c40f"), Color("2ecc71"), Color("9b59b6"), Color("ecf0f1"), Color("fd79a8")][i]
		box(a - 0.22, b - 0.17, a + 0.22, b + 0.17, 3, 6, Color("2d3436"), false)
		box(a - 0.19, b - 0.14, a + 0.19, b + 0.14, 6, 11, col)
		person(lp(a, b, 11), Color("74b9ff"))
		var pole_top := lp(a, b, 34)
		line(lp(a, b, 11), pole_top, Color("bdc3c7"), 1.0)
		if _on and int(_t * 8.0 + i) % 4 == 0:
			dot(pole_top, 2.0, Color("fff59d"))
	fence(8.0, _d.accent)
	# Poteaux d'angle + auvent
	for q in [Vector2(0.12, 0.12), Vector2(_w - 0.12, 0.12), Vector2(_w - 0.12, _dp - 0.12), Vector2(0.12, _dp - 0.12)]:
		line(lp(q.x, q.y, 3), lp(q.x, q.y, 34), Color("dfe6e9"), 2.5)
	box(0.0, 0.0, _w, _dp, 34, 37, _d.color)
	pyramid(0.0, 0.0, _w, _dp, 37, 50, _d.color, _d.accent)
	bulbs(lp(0, _dp, 34), lp(_w, _dp, 34), int(_w * 5))
	return 54.0


static func _train() -> float:
	poly([lp(0, 0), lp(_w, 0), lp(_w, _dp), lp(0, _dp)], Color("6ab04c"))
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var ra := _w * 0.42
	var rb := _dp * 0.36
	# Ballast, traverses, rails
	var track := PackedVector2Array()
	for i in 49:
		var a := i * TAU / 48.0
		track.append(lp(ca + cos(a) * ra, cb + sin(a) * rb, 1))
	_ci.draw_polyline(track, c(Color("a1887f")), 7.0, true)
	for i in 48:
		var a := i * TAU / 48.0
		var n := Vector2(cos(a) * 0.08, sin(a) * 0.08)
		line(lp(ca + cos(a) * ra - n.x, cb + sin(a) * rb - n.y, 1.5), lp(ca + cos(a) * ra + n.x, cb + sin(a) * rb + n.y, 1.5), Color("5d4037"), 2.0)
	_ci.draw_polyline(track, c(Color("b2bec3")), 1.2, true)
	# Gare avec quai
	box(ca - 0.55, cb - 0.32, ca + 0.55, cb + 0.32, 0, 4, Color("bdc3c7"))
	box(ca - 0.42, cb - 0.25, ca + 0.42, cb + 0.1, 4, 16, Color("ffeaa7"))
	if face_visible(Vector2i(0, 1)):
		window_b(cb + 0.1, ca - 0.3, 8, 0.2, 5)
		window_b(cb + 0.1, ca + 0.1, 8, 0.2, 5)
	for k in [-0.45, 0.45]:
		line(lp(ca + k, cb + 0.28, 4), lp(ca + k, cb + 0.28, 18), Color("ecf0f1"), 1.5)
	gable(ca - 0.6, cb - 0.38, ca + 0.6, cb + 0.38, 17, 27, _d.accent)
	# Train
	var base := _t * 0.7 if _on else 0.9
	var cars := []
	for i in 4:
		var a := base - i * 0.4
		var a2 := ca + cos(a) * ra
		var b2 := cb + sin(a) * rb
		var q := lw(a2, b2)
		cars.append([q.x + q.y, a2, b2, i])
	cars.sort_custom(func(x, y): return x[0] < y[0])
	for car in cars:
		var a2: float = car[1]
		var b2: float = car[2]
		var i: int = car[3]
		if i == 0:
			box(a2 - 0.2, b2 - 0.17, a2 + 0.2, b2 + 0.17, 2, 12, _d.accent)
			cylinder(a2, b2, 0.06, 12, 19, Color("2d3436"))
			if _on:
				for s in 3:
					var ph := fmod(_t * 1.5 + s * 0.33, 1.0)
					dot(lp(a2, b2, 21 + ph * 14) + Vector2(-ph * 6, 0), 2.0 + ph * 3.0, Color(1, 1, 1, 0.7 - ph * 0.6))
		else:
			box(a2 - 0.18, b2 - 0.16, a2 + 0.18, b2 + 0.16, 2, 8, _d.color.lightened(0.12 * i))
			person(lp(a2, b2, 8), Color("fdcb6e"))
	return 32.0


static func _wheel() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var scale := minf(_w, _dp) / 3.0
	var R := 40.0 * scale
	var axle_h := R + 12.0
	var da := dir_a()
	var perp := (lp(0, 1) - lp(0, 0)).normalized() * 6.0
	var ctr := lp(ca, cb, axle_h)
	box(ca - 0.7, cb - 0.5, ca + 0.7, cb + 0.5, 0, 6, Color("95a5a6"))
	# Pieds en A (deux plans)
	for off in [-perp, perp]:
		for s in [-1.0, 1.0]:
			line(lp(ca + s * 0.95 * scale, cb, 6) + off, ctr + off, Color("7f8c8d") if off == -perp else Color("b2bec3"), 3.0)
	var rot := _t * 0.35 if _on else 0.0
	# Jante double + rayons + ampoules
	for off in [-perp * 0.6, perp * 0.6]:
		var rim := PackedVector2Array()
		for i in 49:
			var a := i * TAU / 48.0
			rim.append(ctr + off + da * cos(a) * R + Vector2(0, -sin(a) * R))
		_ci.draw_polyline(rim, c(_d.color if off == perp * 0.6 else _d.color.darkened(0.3)), 2.5, true)
	for i in 16:
		var a := rot + i * TAU / 16.0
		line(ctr, ctr + da * cos(a) * R + Vector2(0, -sin(a) * R), _d.color.lightened(0.35), 1.0)
		var lit := int(_t * 4.0 + i) % 2 == 0
		dot(ctr + perp * 0.6 + da * cos(a + 0.2) * R + Vector2(0, -sin(a + 0.2) * R), 1.4, Color("fff59d") if lit else Color.WHITE)
	# Nacelles
	for i in 12:
		var a := rot + i * TAU / 12.0
		var pt := ctr + da * cos(a) * R + Vector2(0, -sin(a) * R)
		var col: Color = [_d.accent, Color("ff7675"), Color("74b9ff"), Color("55efc4")][i % 4]
		line(pt, pt + Vector2(0, 3), Color("636e72"), 1.0)
		_ci.draw_rect(Rect2(pt + Vector2(-5, 3), Vector2(10, 8)), c(col))
		_ci.draw_rect(Rect2(pt + Vector2(-4, 5), Vector2(8, 3)), c(Color("dff9fb")))
		poly([pt + Vector2(-6, 3), pt + Vector2(6, 3), pt + Vector2(0, -1)], col.darkened(0.3))
	dot(ctr, 5.0, Color("2d3436"))
	dot(ctr, 2.5, _d.accent)
	return axle_h + R + 8.0


static func _swings() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	cylinder(ca, cb, 0.55, 0, 6, Color("b2bec3"))
	ring(ca, cb, 0.55, 6, _d.accent, 2.0)
	cylinder(ca, cb, 0.13, 6, 62, Color("dfe6e9"))
	var spin := _t * 1.6 if _on else 0.0
	var spread := 1.3 if _on else 0.85
	var drop := 20.0 if _on else 34.0
	var top_h := 58.0
	var seats := []
	for i in 14:
		var a := spin + i * TAU / 14.0
		seats.append([sin(a), a, i])
	seats.sort_custom(func(x, y): return x[0] < y[0])
	for st in seats:
		var a: float = st[1]
		var i: int = st[2]
		var s0 := ellipse(ca, cb, 0.85, top_h, a, a, 1)[0]
		var s1 := ellipse(ca, cb, spread, top_h - drop, a, a, 1)[0]
		line(s0, s1, Color("dfe6e9"), 1.0)
		_ci.draw_rect(Rect2(s1 + Vector2(-3, -2), Vector2(6, 4)), c([_d.color, Color("fd79a8"), Color("fdcb6e")][i % 3]))
		person(s1 + Vector2(0, -1), Color("74b9ff"))
	cone(ca, cb, 0.95, top_h, top_h + 18, _d.color, _d.accent, spin, 14, true)
	return top_h + 26.0


static func _castle() -> float:
	var h := 32.0 + _w * 4.0
	var a0 := 0.3
	var b0 := 0.3
	var a1 := _w - 0.3
	var b1 := _dp - 0.3
	box(a0, b0, a1, b1, 0, h, _d.color, false)
	# Briques sur les faces visibles
	for i in range(1, int(h / 6.0)):
		var hh := i * 6.0
		if face_visible(Vector2i(0, 1)):
			line(lp(a0, b1, hh), lp(a1, b1, hh), _d.color.darkened(0.3), 1.0)
		if face_visible(Vector2i(1, 0)):
			line(lp(a1, b0, hh), lp(a1, b1, hh), _d.color.darkened(0.45), 1.0)
		if face_visible(Vector2i(-1, 0)):
			line(lp(a0, b0, hh), lp(a0, b1, hh), _d.color.darkened(0.45), 1.0)
	# Créneaux sur tout le pourtour (dessinés en boîtes)
	var n := int(_w * 3)
	for i in n:
		if i % 2 == 0:
			var a := a0 + (a1 - a0) * i / n
			box(a, b1 - 0.12, a + (a1 - a0) / n, b1, h, h + 6, _d.color)
			box(a, b0, a + (a1 - a0) / n, b0 + 0.12, h, h + 6, _d.color)
	var m := int(_dp * 3)
	for i in m:
		if i % 2 == 0:
			var b := b0 + (b1 - b0) * i / m
			box(a1 - 0.12, b, a1, b + (b1 - b0) / m, h, h + 6, _d.color)
			box(a0, b, a0 + 0.12, b + (b1 - b0) / m, h, h + 6, _d.color)
	# Porte à herse sur la façade + fenêtres qui s'allument
	if face_visible(Vector2i(0, 1)):
		var dm := (a0 + a1) * 0.5
		poly([lp(dm - 0.3, b1, 0), lp(dm + 0.3, b1, 0), lp(dm + 0.3, b1, 20), lp(dm, b1, 27), lp(dm - 0.3, b1, 20)], Color("2d3436"))
		for k in 4:
			var aa := dm - 0.22 + k * 0.15
			line(lp(aa, b1, 1), lp(aa, b1, 22), Color("7f8c8d"), 1.0)
		for k in 2:
			var aa := a0 + 0.3 + k * (a1 - a0 - 0.9)
			window_b(b1, aa, h * 0.55, 0.25, 8, Color("ffeaa7") if fmod(_t + k, 3.0) < 2.4 or not _on else Color("2d3436"))
	if face_visible(Vector2i(1, 0)):
		for k in 2:
			var bb := b0 + 0.3 + k * (b1 - b0 - 0.8)
			window_a(a1, bb, h * 0.55, 0.25, 8, Color("ffeaa7"))
	# Tours d'angle, de l'arrière vers l'avant, avec bannières
	var corners := []
	for q in [Vector2(a0, b0), Vector2(a1, b0), Vector2(a0, b1), Vector2(a1, b1)]:
		var w := lw(q.x, q.y)
		corners.append([w.x + w.y, q])
	corners.sort_custom(func(x, y): return x[0] < y[0])
	for cr in corners:
		var q: Vector2 = cr[1]
		cylinder(q.x, q.y, 0.3, 0, h + 16, _d.color.lightened(0.08))
		ring(q.x, q.y, 0.3, h + 16, _d.color.darkened(0.3), 1.0)
		cone(q.x, q.y, 0.36, h + 16, h + 38, _d.accent, _d.accent.lightened(0.25))
		var flag := lp(q.x, q.y, h + 45)
		poly([flag, flag + Vector2(9 + sin(_t * 3.0) * 2.0, 2), flag + Vector2(0, 5)], Color("e74c3c"))
	return h + 48.0


static func _flume() -> float:
	poly([lp(0, 0), lp(_w, 0), lp(_w, _dp), lp(0, _dp)], Color("6ab04c"))
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var ra := _w * 0.4
	var rb := _dp * 0.36
	var river := PackedVector2Array()
	for i in 49:
		var a := i * TAU / 48.0
		river.append(lp(ca + cos(a) * ra, cb + sin(a) * rb, 2))
	_ci.draw_polyline(river, c(Color("795548")), 11.0, true)
	_ci.draw_polyline(river, c(_d.color.lightened(0.15)), 7.0, true)
	# Reflets qui défilent
	for i in 8:
		var a := fmod(i * TAU / 8.0 + _t * 0.5, TAU)
		dot(lp(ca + cos(a) * ra, cb + sin(a) * rb, 3), 1.2, Color(1, 1, 1, 0.8))
	# Montagne rocheuse avec tunnel
	box(ca - 0.7, cb - 0.55, ca + 0.7, cb + 0.55, 0, 22, Color("8d6e63"), false)
	pyramid(ca - 0.75, cb - 0.6, ca + 0.75, cb + 0.6, 22, 44, Color("6d4c41"))
	for k in 3:
		dot(lp(ca - 0.3 + k * 0.3, cb + 0.5, 18 + k * 4), 4.0, Color("2ecc71").darkened(0.2))
	if face_visible(Vector2i(0, 1)):
		poly([lp(ca - 0.2, cb + 0.55, 2), lp(ca + 0.2, cb + 0.55, 2), lp(ca + 0.2, cb + 0.55, 12), lp(ca, cb + 0.55, 16), lp(ca - 0.2, cb + 0.55, 12)], Color("2d3436"))
	# Toboggan de descente
	line(lp(ca + 0.7, cb, 24), lp(ca + ra, cb + rb * 0.3, 3), Color("795548"), 7.0)
	line(lp(ca + 0.7, cb, 24), lp(ca + ra, cb + rb * 0.3, 3), _d.color.lightened(0.3), 4.0)
	# Bûches
	for i in 3:
		var a := (_t * 0.5 if _on else 0.0) + i * TAU / 3.0
		var a2 := ca + cos(a) * ra
		var b2 := cb + sin(a) * rb
		box(a2 - 0.22, b2 - 0.11, a2 + 0.22, b2 + 0.11, 2, 7, _d.accent)
		person(lp(a2, b2, 7), Color("ff7675"))
	for i in 6:
		var sp := lp(ca + ra, cb + rb * 0.3, 4 + fmod(_t * 25.0 + i * 7.0, 16.0))
		dot(sp + Vector2(i * 3 - 8, 0), 1.6, Color(1, 1, 1, 0.8))
	return 50.0


static func _ship() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var pivot := lp(ca, cb, 54)
	var da := dir_a()
	var perp := (lp(0, 1) - lp(0, 0)).normalized() * 7.0
	for off in [-perp, perp]:
		for s in [-1.0, 1.0]:
			line(lp(ca + s * 1.1, cb, 0) + off, pivot + off, Color("7f8c8d") if off == -perp else Color("b2bec3"), 3.5)
	var ang := sin(_t * 1.5) * 0.95 if _on else 0.0
	var tf := func(x: float, y: float) -> Vector2:
		var rx := x * cos(ang) - y * sin(ang)
		var ry := x * sin(ang) + y * cos(ang)
		return pivot + da * rx + Vector2(0, ry)
	# Coque avec bordages
	var hull := [Vector2(-46, 26), Vector2(-36, 40), Vector2(36, 40), Vector2(46, 26), Vector2(30, 31), Vector2(-30, 31)]
	var pts := PackedVector2Array()
	for q in hull:
		pts.append(tf.call(q.x, q.y))
	line(pivot, tf.call(-14, 31), Color("bdc3c7"), 2.0)
	line(pivot, tf.call(14, 31), Color("bdc3c7"), 2.0)
	_ci.draw_colored_polygon(pts, c(_d.color))
	for k in 3:
		var y := 31.0 + k * 3.0
		line(tf.call(-36 + k * 2, y), tf.call(36 - k * 2, y), _d.color.darkened(0.3), 1.0)
	line(tf.call(-46, 26), tf.call(46, 26), _d.accent, 2.0)
	for k in 7:
		person(tf.call(-27 + k * 9.0, 30), [Color("74b9ff"), Color("ff7675"), Color("fdcb6e")][k % 3])
	# Mât et voile
	var mast_base: Vector2 = tf.call(0, 30)
	var mast_top: Vector2 = tf.call(0, -2)
	line(mast_base, mast_top, Color("5d4037"), 2.0)
	poly([mast_top, tf.call(16, 8), tf.call(0, 22)], _d.accent)
	poly([mast_top, mast_top + Vector2(-8, -2), mast_top + Vector2(0, 4)], Color("2d3436"))
	dot(pivot, 3.5, Color("2d3436"))
	return 64.0


static func _coaster(loop: bool) -> float:
	var h_scale := _d.height / 40.0
	var n := 72
	var pts: Array[Vector2] = []
	var hs: Array[float] = []
	var ma := 0.35
	var mb := 0.35
	for i in n:
		var a := float(i) / n * TAU
		var la := _w * 0.5 + cos(a) * (_w * 0.5 - ma)
		var lb := _dp * 0.5 + sin(a) * (_dp * 0.5 - mb)
		var h := 9.0 + maxf(0.0, sin(a * 2.0 + 0.6)) * 34.0 * h_scale + maxf(0.0, sin(a * 3.0 - 1.0)) * 14.0 * h_scale
		pts.append(Vector2(la, lb))
		hs.append(h)
	# Supports en treillis
	for i in range(0, n, 3):
		var q := pts[i]
		var b0 := lp(q.x, q.y, 0)
		var b1 := lp(q.x, q.y, hs[i])
		var off := Vector2(2.5, 0)
		line(b0 - off, b1 - off, Color("95a5a6"), 1.2)
		line(b0 + off, b1 + off, Color("7f8c8d"), 1.2)
		var steps := int(hs[i] / 10.0)
		for s in steps:
			var y0 := b0.lerp(b1, float(s) / maxf(1, steps))
			var y1 := b0.lerp(b1, float(s + 1) / maxf(1, steps))
			line(y0 - off, y1 + off, Color("95a5a6"), 0.8)
	# Traverses + rails
	var rail := PackedVector2Array()
	var rail2 := PackedVector2Array()
	for i in n + 1:
		var q := pts[i % n]
		rail.append(lp(q.x, q.y, hs[i % n]))
		rail2.append(lp(q.x, q.y, hs[i % n] + 3.5))
	for i in range(0, n, 2):
		line(rail[i], rail2[i], _d.color.darkened(0.4), 1.5)
	_ci.draw_polyline(rail, c(_d.color.darkened(0.25)), 3.0, true)
	_ci.draw_polyline(rail2, c(_d.color), 2.5, true)
	var top := 0.0
	for h in hs:
		top = maxf(top, h)
	if loop:
		var la := _w * 0.5
		var lb := _dp - mb
		var R := 30.0
		var ctr := lp(la, lb, 9 + R)
		var da := dir_a()
		var ring_pts := PackedVector2Array()
		for i in 41:
			var a := i * TAU / 40.0
			ring_pts.append(ctr + da * cos(a) * R + Vector2(0, -sin(a) * R))
		line(lp(la - 0.3, lb, 0), ctr + Vector2(-8, R * 0.3), Color("7f8c8d"), 2.5)
		line(lp(la + 0.3, lb, 0), ctr + Vector2(8, R * 0.3), Color("7f8c8d"), 2.5)
		_ci.draw_polyline(ring_pts, c(_d.color.darkened(0.25)), 5.0, true)
		_ci.draw_polyline(ring_pts, c(_d.color.lightened(0.1)), 2.5, true)
		top = maxf(top, 9 + 2 * R)
	# Gare sur la façade
	box(_w * 0.5 - 0.5, _dp - 0.75, _w * 0.5 + 0.5, _dp - 0.1, 0, 12, Color("dfe6e9"))
	gable(_w * 0.5 - 0.6, _dp - 0.85, _w * 0.5 + 0.6, _dp, 12, 21, _d.color)
	sign_board(lp(_w * 0.5, _dp - 0.4, 30), 12)
	# Train
	var pos := (_t * 0.1) if _on else 0.22
	for k in 5:
		var f := fposmod(pos - k * 0.011, 1.0) * n
		var i0 := int(f) % n
		var i1 := (i0 + 1) % n
		var w := f - floorf(f)
		var q := pts[i0].lerp(pts[i1], w)
		var h := lerpf(hs[i0], hs[i1], w)
		var col := _d.accent if k == 0 else _d.accent.darkened(0.12)
		var at := lp(q.x, q.y, h + 10)
		_ci.draw_rect(Rect2(at + Vector2(-5, -2), Vector2(10, 7)), c(col))
		_ci.draw_rect(Rect2(at + Vector2(-5, 3), Vector2(10, 2)), c(col.darkened(0.4)))
		person(at, [Color("ff7675"), Color("74b9ff")][k % 2])
	return top + 14.0


static func _tower() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var H := clampf(90.0 * _d.height / 40.0, 90.0, 150.0)
	box(ca - 0.75, cb - 0.75, ca + 0.75, cb + 0.75, 0, 7, Color("b2bec3"))
	fence(6.0, _d.accent)
	# Mât en treillis
	var base := lp(ca, cb, 7)
	var tip := lp(ca, cb, H)
	for off in [Vector2(-5, 0), Vector2(5, 0)]:
		line(base + off, tip + off * 0.6, _d.color.darkened(0.2), 3.0)
	var steps := int(H / 9.0)
	for s in steps:
		var k0 := float(s) / steps
		var k1 := float(s + 1) / steps
		var p0 := base.lerp(tip, k0)
		var p1 := base.lerp(tip, k1)
		var w0 := lerpf(5.0, 3.0, k0)
		var w1 := lerpf(5.0, 3.0, k1)
		line(p0 + Vector2(-w0, 0), p1 + Vector2(w1, 0), _d.color, 1.0)
		line(p0 + Vector2(w0, 0), p1 + Vector2(-w1, 0), _d.color.darkened(0.15), 1.0)
	# Nacelle annulaire
	var ride_h := 14.0
	if _on:
		var cycle := fmod(_t * 0.33, 1.0)
		ride_h = lerpf(14.0, H - 18.0, smoothstep(0.0, 0.7, cycle)) if cycle < 0.75 else lerpf(H - 18.0, 14.0, pow((cycle - 0.75) / 0.25, 2.0))
	cylinder(ca, cb, 0.48, ride_h, ride_h + 8, _d.accent)
	for i in 8:
		var a := i * TAU / 8.0
		if sin(a) > -0.2:
			person(ellipse(ca, cb, 0.48, ride_h + 2, a, a, 1)[0], Color("fdcb6e"))
	box(ca - 0.3, cb - 0.3, ca + 0.3, cb + 0.3, H, H + 10, _d.accent)
	dot(lp(ca, cb, H + 15), 3.0, Color("ff7675") if fmod(_t, 1.0) < 0.5 else Color("ffeaa7"))
	return H + 20.0


static func _observation() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var H := 120.0
	cylinder(ca, cb, 0.6, 0, 8, Color("b2bec3"))
	cylinder(ca, cb, 0.16, 8, H, Color("ecf0f1"))
	for i in 6:
		ring(ca, cb, 0.17, 20 + i * 16, _d.color, 1.5)
	# Cabine vitrée qui tourne et monte
	var ride_h := 12.0
	if _on:
		ride_h = lerpf(12.0, H - 20.0, 0.5 - 0.5 * cos(_t * 0.4))
	cylinder(ca, cb, 0.55, ride_h, ride_h + 4, _d.color)
	var glass := ellipse(ca, cb, 0.5, ride_h + 4, 0, PI, 16)
	glass.append_array(ellipse(ca, cb, 0.5, ride_h + 14, PI, 0, 16))
	_ci.draw_colored_polygon(glass, c(Color(0.7, 0.9, 1.0, 0.7)))
	for i in 6:
		var a := i * TAU / 6.0 + _t * 0.3
		if sin(a) > 0:
			person(ellipse(ca, cb, 0.38, ride_h + 6, a, a, 1)[0], Color("ff7675"))
	disc(ca, cb, 0.55, ride_h + 14, _d.color.lightened(0.1))
	cone(ca, cb, 0.3, H, H + 14, _d.color, _d.accent)
	return H + 18.0


static func _balloons_ride() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	cylinder(ca, cb, 0.7, 0, 5, _d.accent.darkened(0.2))
	cylinder(ca, cb, 0.12, 5, 50, Color("dfe6e9"))
	var spin := _t * 0.8 if _on else 0.0
	var lift := 8.0 * sin(_t * 1.5) if _on else 0.0
	var items := []
	for i in 5:
		var a := spin + i * TAU / 5.0
		items.append([sin(a), a, i])
	items.sort_custom(func(x, y): return x[0] < y[0])
	for it in items:
		var a: float = it[1]
		var i: int = it[2]
		var arm := ellipse(ca, cb, 1.1, 42, a, a, 1)[0]
		line(lp(ca, cb, 46), arm, Color("bdc3c7"), 1.5)
		var basket := arm + Vector2(0, 16 - lift * (1.0 if i % 2 else -1.0))
		var col: Color = [Color("e74c3c"), Color("f1c40f"), Color("3498db"), Color("2ecc71"), Color("9b59b6")][i]
		_ci.draw_circle(basket + Vector2(0, -24), 10.0, c(col))
		_ci.draw_circle(basket + Vector2(-3, -27), 3.0, c(col.lightened(0.4)))
		line(basket + Vector2(-6, -18), basket + Vector2(-3, -3), Color("7f8c8d"), 0.8)
		line(basket + Vector2(6, -18), basket + Vector2(3, -3), Color("7f8c8d"), 0.8)
		_ci.draw_rect(Rect2(basket + Vector2(-4, -4), Vector2(8, 6)), c(Color("a0522d")))
	cone(ca, cb, 0.35, 50, 62, _d.color, _d.accent)
	return 70.0


static func _boats() -> float:
	var ca := _w * 0.5
	var cb := _dp * 0.5
	plaza(Color("bdc3c7"))
	box(0.1, 0.1, _w - 0.1, _dp - 0.1, 0, 3, Color("95a5a6"), false)
	poly([lp(0.25, 0.25, 3), lp(_w - 0.25, 0.25, 3), lp(_w - 0.25, _dp - 0.25, 3), lp(0.25, _dp - 0.25, 3)], Color("0abde3"))
	for i in 6:
		var a := _t * 0.6 + i
		dot(lp(ca + cos(a) * _w * 0.3, cb + sin(a * 1.2) * _dp * 0.3, 3), 1.2, Color(1, 1, 1, 0.6))
	var boats := []
	for i in 5:
		var k := float(i) * 1.3
		var ph := _t * (0.7 + i * 0.1) if _on else k
		var a := 0.7 + (sin(ph + k) * 0.5 + 0.5) * (_w - 1.4)
		var b := 0.7 + (cos(ph * 1.2 + k) * 0.5 + 0.5) * (_dp - 1.4)
		var q := lw(a, b)
		boats.append([q.x + q.y, a, b, i])
	boats.sort_custom(func(x, y): return x[0] < y[0])
	for bt in boats:
		var col: Color = [Color("e74c3c"), Color("f1c40f"), Color("2ecc71"), Color("fd79a8"), Color("ecf0f1")][bt[3]]
		cylinder(bt[1], bt[2], 0.26, 3, 7, Color("2d3436"))
		cylinder(bt[1], bt[2], 0.2, 7, 9, col)
		person(lp(bt[1], bt[2], 9), Color("74b9ff"))
	fence(6.0, _d.accent)
	return 20.0


static func _slides() -> float:
	plaza(Color("dfe6e9"))
	# Piscine d'arrivée sur la façade
	box(0.1, _dp - 1.3, _w - 0.1, _dp - 0.1, 0, 4, Color("ecf0f1"), false)
	poly([lp(0.25, _dp - 1.15, 4), lp(_w - 0.25, _dp - 1.15, 4), lp(_w - 0.25, _dp - 0.25, 4), lp(0.25, _dp - 0.25, 4)], Color("48dbfb"))
	for i in 5:
		dot(lp(0.5 + fmod(i * 0.7 + _t * 0.3, _w - 1.0), _dp - 0.7, 4), 1.4, Color(1, 1, 1, 0.7))
	# Tour de départ
	var ta := 0.7
	var tb := 0.7
	box(ta - 0.5, tb - 0.5, ta + 0.5, tb + 0.5, 0, 56, Color("dfe6e9"))
	for k in 4:
		box(ta - 0.55, tb - 0.55, ta + 0.55, tb + 0.55, 12 + k * 14, 14 + k * 14, _d.accent, false)
	# Trois toboggans colorés qui serpentent vers la piscine
	var cols := [Color("e74c3c"), Color("f1c40f"), Color("2ecc71")]
	for s in 3:
		var tube := PackedVector2Array()
		for i in 21:
			var k := i / 20.0
			var a := lerpf(ta + 0.3, 0.6 + s * (_w - 1.2) / 2.0, k) + sin(k * PI * (2 + s)) * 0.5
			var b := lerpf(tb + 0.3, _dp - 0.9, k)
			tube.append(lp(a, b, lerpf(54.0 - s * 6, 6, k)))
		_ci.draw_polyline(tube, c(cols[s].darkened(0.3)), 7.0, true)
		_ci.draw_polyline(tube, c(cols[s]), 4.0, true)
		if _on:
			var kk := fmod(_t * 0.4 + s * 0.33, 1.0)
			person(tube[int(kk * 20)], Color("f5cba7"))
	return 64.0


static func _cinema() -> float:
	var r := _house()
	# Marquise lumineuse au-dessus de l'entrée
	if face_visible(Vector2i(0, 1)):
		var a0 := _w * 0.5 - 0.7
		var a1 := _w * 0.5 + 0.7
		var hh := 22.0
		poly([lp(a0, _dp + 0.05, hh), lp(a1, _dp + 0.05, hh), lp(a1, _dp + 0.05, hh + 8), lp(a0, _dp + 0.05, hh + 8)], Color("2d3436"))
		bulbs(lp(a0, _dp + 0.05, hh + 9), lp(a1, _dp + 0.05, hh + 9), 10, 0.0)
		bulbs(lp(a0, _dp + 0.05, hh - 1), lp(a1, _dp + 0.05, hh - 1), 10, 0.0)
		var font := UiTheme.font_bold()
		var at := lp(_w * 0.5, _dp + 0.05, hh + 1)
		_ci.draw_string(font, at + Vector2(-9, 0), "4D", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, c(Color("feca57")))
	return r


# =====================================================================================
# Commerces & services
# =====================================================================================

static func _stall() -> float:
	plaza()
	var a0 := 0.15
	var b0 := 0.15
	var a1 := _w - 0.15
	var b1 := _dp - 0.2
	box(a0, b0, a1, b1, 0, 14, _d.color.lightened(0.2))
	if face_visible(Vector2i(0, 1)):
		# Panneau du comptoir à rayures + produits sur le comptoir
		for i in int((a1 - a0) / 0.1):
			var aa := a0 + i * 0.1
			face_b(b1, aa, aa + 0.05, 1, 12, _d.color.darkened(0.15))
		box(a0 - 0.02, b1 - 0.12, a1 + 0.02, b1 + 0.04, 13, 15, Color("ecf0f1"))
		for i in int(_w * 3):
			dot(lp(a0 + 0.15 + i * 0.28, b1 - 0.04, 17), 2.0, [_d.accent, Color("fdcb6e"), Color("ff7675")][i % 3])
	if face_visible(Vector2i(1, 0)):
		# Ardoise du menu sur le côté
		face_a(a1 + 0.01, b0 + 0.2, b0 + 0.55, 4, 12, Color("2d3436"))
		for k in 3:
			line(lp(a1 + 0.01, b0 + 0.25, 10 - k * 2), lp(a1 + 0.01, b0 + 0.5, 10 - k * 2), Color.WHITE, 0.7)
	# Poteaux + auvent rayé à festons
	line(lp(a0 + 0.04, b1 + 0.15, 0), lp(a0 + 0.04, b1 + 0.15, 28), Color("dfe6e9"), 1.5)
	line(lp(a1 - 0.04, b1 + 0.15, 0), lp(a1 - 0.04, b1 + 0.15, 28), Color("dfe6e9"), 1.5)
	var n := int(_w * 5)
	for i in n:
		var a := a0 - 0.05 + (a1 - a0 + 0.1) * i / n
		var b := a0 - 0.05 + (a1 - a0 + 0.1) * (i + 1) / n
		var col := _d.accent if i % 2 == 0 else Color.WHITE
		poly([lp(a, b0, 33), lp(b, b0, 33), lp(b, b1 + 0.3, 25), lp(a, b1 + 0.3, 25)], col)
		if face_visible(Vector2i(0, 1)):
			var m := lp((a + b) * 0.5, b1 + 0.3, 25)
			_ci.draw_circle(m + Vector2(0, 1), 2.6, c(col.darkened(0.1)))
	# Enseigne sur mât
	var sp := lp(_w * 0.5, b0 + 0.2, 33)
	line(sp, sp + Vector2(0, -8), Color("7f8c8d"), 1.5)
	sign_board(sp + Vector2(0, -16), 13)
	return 52.0


static func _house() -> float:
	plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.15
	var wall_h := 20.0 + minf(_w, _dp) * 4.0
	box(a0, b0, a1, b1, 0, wall_h, _d.color, false)
	# Soubassement
	box(a0 - 0.02, b0 - 0.02, a1 + 0.02, b1 + 0.02, 0, 3, _d.color.darkened(0.35), false)
	var dm := (a0 + a1) * 0.5
	if face_visible(Vector2i(0, 1)):
		# Porte avec encadrement et marche
		face_b(b1 + 0.01, dm - 0.2, dm + 0.2, 0, 15, Color("fdfdfd"))
		face_b(b1 + 0.02, dm - 0.16, dm + 0.16, 0, 13, Color("6d4c41"))
		line(lp(dm, b1 + 0.02, 0), lp(dm, b1 + 0.02, 13), Color("4e342e"), 1.0)
		dot(lp(dm + 0.1, b1 + 0.02, 6), 1.0, Color("f1c40f"))
		box(dm - 0.25, b1, dm + 0.25, b1 + 0.15, 0, 1.5, Color("bdc3c7"), false)
		# Vitrines
		for i in int(_w):
			var wa := a0 + 0.18 + i
			if absf(wa + 0.15 - dm) < 0.35 or wa + 0.3 > a1:
				continue
			window_b(b1 + 0.01, wa, 6, 0.32, 9)
		# Auvent au-dessus de la porte + pots de fleurs
		poly([lp(dm - 0.32, b1, 17), lp(dm + 0.32, b1, 17), lp(dm + 0.32, b1 + 0.22, 13), lp(dm - 0.32, b1 + 0.22, 13)], _d.accent)
		for s in [-1.0, 1.0]:
			var fp := lp(dm + s * 0.3, b1 + 0.08, 0)
			_ci.draw_rect(Rect2(fp + Vector2(-2, -4), Vector2(4, 4)), c(Color("a0522d")))
			dot(fp + Vector2(0, -6), 2.5, Color("e84393"))
	if face_visible(Vector2i(1, 0)):
		for i in int(_dp):
			var wb := b0 + 0.25 + i
			if wb + 0.3 > b1:
				break
			window_a(a1 + 0.01, wb, 7, 0.3, 8)
	if face_visible(Vector2i(-1, 0)):
		for i in int(_dp):
			var wb := b0 + 0.25 + i
			if wb + 0.3 > b1:
				break
			window_a(a0 - 0.01, wb, 7, 0.3, 8)
	# Toit à deux pans (faîtage parallèle à la façade) + cheminée + enseigne
	var roof_h := 10.0 + _dp * 4.0
	box(a1 - 0.45, b0 + 0.2, a1 - 0.25, b0 + 0.4, wall_h, wall_h + roof_h + 4, Color("8d6e63"))
	gable(a0 - 0.08, b0 - 0.08, a1 + 0.08, b1 + 0.08, wall_h, wall_h + roof_h, _d.accent)
	sign_board(lp(dm, b1 + 0.05, wall_h + 8), 15)
	return wall_h + roof_h + 10.0


static func _bench() -> float:
	box(0.2, 0.5, 0.8, 0.66, 4, 6, _d.color)
	for k in 3:
		box(0.2, 0.34 + k * 0.001, 0.8, 0.38, 8 + k * 3, 10 + k * 3, _d.color.darkened(0.08 * k))
	for a in [0.24, 0.76]:
		line(lp(a, 0.64, 0), lp(a, 0.64, 5), _d.accent, 2.0)
		line(lp(a, 0.36, 0), lp(a, 0.36, 16), _d.accent, 2.0)
	return 20.0


static func _gazebo() -> float:
	var ca := _w * 0.5
	var cb := _dp * 0.5
	cylinder(ca, cb, 0.9, 0, 5, Color("dfe6e9"))
	ring(ca, cb, 0.9, 5, Color("b2bec3"), 1.5)
	# Bancs circulaires
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		if sin(a) > -0.2:
			var q := ellipse(ca, cb, 0.55, 8, a, a, 1)[0]
			_ci.draw_rect(Rect2(q + Vector2(-5, -2), Vector2(10, 3)), c(Color("a0522d")))
	if _d.id == &"bandstand":
		for i in 4:
			var a := i * TAU / 4.0 + 0.3
			person(ellipse(ca, cb, 0.35, 5, a, a, 1)[0], Color("e74c3c"))
			var note := ellipse(ca, cb, 0.35, 22 + fmod(_t * 10.0 + i * 5, 14.0), a, a, 1)[0]
			_ci.draw_string(UiTheme.icon_font(), note, "", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, c(Color(0.2, 0.2, 0.2, 0.7)))
	for i in 8:
		var a := i * TAU / 8.0
		if sin(a) > -0.3:
			var b0 := ellipse(ca, cb, 0.82, 5, a, a, 1)[0]
			line(b0, b0 + Vector2(0, -26), Color.WHITE, 2.0)
	cone(ca, cb, 1.0, 31, 48, _d.accent, _d.accent.lightened(0.3), 0.0, 8, true)
	return 52.0


static func _bin() -> float:
	if _d.bin_radius > 3:
		var cols := [Color("fdcb6e"), _d.color, Color("e74c3c")]
		for i in 3:
			var a := 0.25 + i * 0.25
			cylinder(a, 0.5, 0.12, 0, 13, cols[i])
			disc(a, 0.5, 0.13, 14, cols[i].darkened(0.3))
		return 18.0
	cylinder(0.5, 0.5, 0.16, 0, 13, _d.color)
	ring(0.5, 0.5, 0.16, 6, _d.color.darkened(0.3), 1.0)
	disc(0.5, 0.5, 0.18, 14, _d.accent)
	dot(lp(0.5, 0.5, 17), 2.0, Color("7f8c8d"))
	return 20.0


# =====================================================================================
# Décor
# =====================================================================================

static func _tree() -> float:
	var ca := 0.5
	var cb := 0.5
	disc(ca, cb, 0.35, 0, Color(0, 0, 0, 0.15))
	box(ca - 0.06, cb - 0.06, ca + 0.06, cb + 0.06, 0, 16, _d.accent, false)
	var sway := sin(_t * 0.8 + _o.x * 0.01) * 1.0
	var g := _d.color
	var blobs := [[-6.0, 22.0, 9.0, 0.12], [6.0, 22.0, 9.0, 0.2], [0.0, 25.0, 11.0, 0.05], [-4.0, 32.0, 8.0, -0.05], [4.0, 33.0, 7.0, -0.1], [0.0, 39.0, 6.0, -0.15]]
	var base := lp(ca, cb, 0)
	for bl in blobs:
		var at: Vector2 = base + Vector2(bl[0] + sway * bl[1] / 40.0, -bl[1])
		dot(at, bl[2], g.darkened(bl[3]) if bl[3] > 0 else g.lightened(-bl[3]))
	dot(base + Vector2(-3 + sway, -36), 3.0, g.lightened(0.35))
	return 46.0


static func _palm() -> float:
	var base := lp(0.5, 0.5, 0)
	disc(0.5, 0.5, 0.3, 0, Color(0, 0, 0, 0.15))
	var trunk := PackedVector2Array()
	for i in 9:
		var k := i / 8.0
		trunk.append(base + Vector2(sin(k * 1.6) * 7.0, -k * 42.0))
	_ci.draw_polyline(trunk, c(_d.accent), 4.5, true)
	for i in range(1, 8):
		line(trunk[i] + Vector2(-2.5, 0), trunk[i] + Vector2(2.5, 0), _d.accent.darkened(0.3), 1.0)
	var top := trunk[8]
	for i in 8:
		var a := i * TAU / 8.0 + sin(_t + i) * 0.06
		var tip := top + Vector2(cos(a) * 20.0, sin(a) * 8.0 + 8.0)
		var mid := top + Vector2(cos(a) * 11.0, sin(a) * 4.0 - 3.0)
		_ci.draw_polyline(PackedVector2Array([top, mid, tip]), c(_d.color.darkened(0.12 * (i % 2))), 3.0, true)
		for k in 3:
			var q := top.lerp(tip, 0.4 + k * 0.2) + Vector2(0, -1)
			line(q, q + Vector2(cos(a + 0.8) * 4.0, 3.0), _d.color.lightened(0.1), 1.0)
	dot(top + Vector2(2, 3), 2.5, Color("6d4c41"))
	dot(top + Vector2(-2, 3), 2.5, Color("6d4c41"))
	return 50.0


static func _hedge() -> float:
	box(0.08, 0.08, 0.92, 0.92, 0, 13, _d.color, false)
	for i in 4:
		dot(lp(0.18 + 0.21 * i, 0.9, 13), 4.5, _d.color.lightened(0.08))
		dot(lp(0.9, 0.18 + 0.21 * i, 13), 4.5, _d.color.darkened(0.05))
	for i in 3:
		dot(lp(0.3 + 0.2 * i, 0.4 + 0.15 * i, 15), 3.5, _d.color.lightened(0.18))
	return 20.0


static func _flowers() -> float:
	box(0.1, 0.1, 0.9, 0.9, 0, 4, Color("bdc3c7"), false)
	poly([lp(0.16, 0.16, 4), lp(0.84, 0.16, 4), lp(0.84, 0.84, 4), lp(0.16, 0.84, 4)], Color("6d4c41"))
	var cols := [_d.color, _d.accent, Color.WHITE, Color("a29bfe")]
	for i in 12:
		var a := 0.22 + fmod(i * 0.37, 0.56)
		var b := 0.22 + fmod(i * 0.61, 0.56)
		var at := lp(a, b, 5)
		line(at, at + Vector2(0, -3), Color("27ae60"), 1.0)
		for k in 4:
			var ang := k * PI / 2.0
			dot(at + Vector2(cos(ang) * 1.8, -4 + sin(ang) * 1.2), 1.4, cols[i % 4])
		dot(at + Vector2(0, -4), 0.9, Color("feca57"))
	return 12.0


static func _lamp() -> float:
	box(0.4, 0.4, 0.6, 0.6, 0, 3, _d.color)
	var base := lp(0.5, 0.5, 3)
	line(base, base + Vector2(0, -30), _d.color, 2.5)
	line(base + Vector2(0, -30), base + Vector2(5, -33), _d.color, 1.5)
	line(base + Vector2(0, -30), base + Vector2(-5, -33), _d.color, 1.5)
	var flick := 0.85 + 0.15 * sin(_t * 9.0)
	for s in [-1.0, 1.0]:
		var lamp_at := base + Vector2(5 * s, -35)
		dot(lamp_at, 7.0, Color(_d.accent, 0.25 * flick))
		dot(lamp_at, 3.0, _d.accent)
		_ci.draw_rect(Rect2(lamp_at + Vector2(-3, -5), Vector2(6, 2)), c(_d.color))
	return 44.0


static func _fountain() -> float:
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var r := minf(_w, _dp) * 0.46
	plaza(Color("e5e0d5"))
	cylinder(ca, cb, r, 0, 7, _d.color)
	ring(ca, cb, r, 7, _d.color.lightened(0.3), 2.0)
	disc(ca, cb, r * 0.86, 7, _d.accent.darkened(0.15))
	for i in 4:
		var a := _t * 0.7 + i * 1.6
		_ci.draw_arc(lp(ca + cos(a) * r * 0.4, cb + sin(a) * r * 0.4, 7), 4.0 + fmod(_t * 3 + i, 3.0), 0, TAU, 12, c(Color(1, 1, 1, 0.35)), 1.0)
	# Vasque intermédiaire
	cylinder(ca, cb, r * 0.18, 7, 20, _d.color.lightened(0.1))
	cylinder(ca, cb, r * 0.42, 20, 24, _d.color)
	disc(ca, cb, r * 0.36, 24, _d.accent)
	cylinder(ca, cb, r * 0.08, 24, 32, _d.color.lightened(0.1))
	var jet_h := 18.0 + r * 9.0
	# Gerbes d'eau en arc
	for i in 12:
		var a := i * TAU / 12.0
		for k in 4:
			var ph := fmod(_t * 1.1 + i * 0.07 + k * 0.25, 1.0)
			var dist := 0.08 + ph * r * 0.55
			var hh := 32.0 + sin(ph * PI) * jet_h * 0.5 - ph * 22.0
			dot(ellipse(ca, cb, dist, hh, a, a, 1)[0], 1.5, Color(_d.accent.lightened(0.45), 0.9 - ph * 0.5))
	line(lp(ca, cb, 32), lp(ca, cb, 32 + jet_h), Color(1, 1, 1, 0.75), 2.0)
	return 36.0 + jet_h


static func _arch() -> float:
	var posts := [0.25, _w - 0.25]
	for a in posts:
		box(a - 0.08, 0.42, a + 0.08, 0.58, 0, 30, _d.color)
	var pts := PackedVector2Array()
	for i in 21:
		var k := PI * i / 20.0
		var a := lerpf(0.25, _w - 0.25, 0.5 - cos(k) * 0.5)
		pts.append(lp(a, 0.5, 30 + sin(k) * 16))
	_ci.draw_polyline(pts, c(Color.WHITE), 4.0, true)
	_ci.draw_polyline(pts, c(Color("27ae60")), 3.0, true)
	for i in 21:
		var q := pts[i]
		dot(q + Vector2(sin(i * 1.7) * 3.0, cos(i) * 2.0), 2.2, Color("27ae60").darkened(0.1))
		if i % 2 == 0:
			dot(q + Vector2(0, -2), 2.2, _d.accent if i % 4 == 0 else Color.WHITE)
	for a in posts:
		for k in 4:
			dot(lp(a, 0.5, 5 + k * 7) + Vector2(3, 0), 1.8, _d.accent)
	return 52.0


static func _pond() -> float:
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var r := minf(_w, _dp) * 0.47
	_ci.draw_colored_polygon(ellipse(ca, cb, r, 0), c(_d.accent))
	var water := ellipse(ca, cb, r * 0.88, 1, 0, TAU, 32)
	var cols := PackedColorArray()
	var ctr := lp(ca, cb, 1)
	for q in water:
		cols.append(c(_d.color.lerp(_d.color.darkened(0.35), clampf((q.y - ctr.y) / (RY * r) * 0.5 + 0.5, 0, 1))))
	_ci.draw_polygon(water, cols)
	for i in 4:
		var a := _t * 0.4 + i * 1.6
		_ci.draw_arc(lp(ca + cos(a) * r * 0.4, cb + sin(a * 1.3) * r * 0.35, 1), 5.0 + fmod(_t * 2 + i, 3.0), 0, PI, 8, c(Color(1, 1, 1, 0.45)), 1.0)
	for i in 10:
		var a := i * TAU / 10.0 + 0.3
		dot(ellipse(ca, cb, r * 0.94, 2, a, a, 1)[0], 4.0 + (i % 3), _d.accent.lightened(0.08 * (i % 3)))
	for q in [Vector2(-0.4, 0.2), Vector2(0.3, -0.3), Vector2(0.5, 0.4)]:
		dot(lp(ca + q.x, cb + q.y, 2), 4.0, Color("27ae60"))
		dot(lp(ca + q.x, cb + q.y, 3), 1.6, Color("fd79a8"))
	# Roseaux
	for k in 5:
		var at := lp(ca - r * 0.7, cb + r * 0.5, 1) + Vector2(k * 2.5, 0)
		line(at, at + Vector2(sin(_t + k) * 1.5, -12 - k), Color("27ae60").darkened(0.2), 1.2)
	return 16.0


static func _statue() -> float:
	var ca := _w * 0.5
	var cb := _dp * 0.5
	plaza(Color("e5e0d5"))
	box(ca - 0.7, cb - 0.7, ca + 0.7, cb + 0.7, 0, 6, Color("95a5a6"))
	box(ca - 0.45, cb - 0.45, ca + 0.45, cb + 0.45, 6, 26, _d.color)
	if face_visible(Vector2i(0, 1)):
		face_b(cb + 0.46, ca - 0.25, ca + 0.25, 12, 19, _d.accent.darkened(0.2))
	var base := lp(ca, cb, 26)
	# Personnage : jambes, corps, bras levé tenant une torche
	line(base + Vector2(-3, 0), base + Vector2(-3, -16), _d.accent.darkened(0.15), 4.0)
	line(base + Vector2(3, 0), base + Vector2(3, -16), _d.accent.darkened(0.25), 4.0)
	poly([base + Vector2(-7, -14), base + Vector2(7, -14), base + Vector2(5, -34), base + Vector2(-5, -34)], _d.accent)
	dot(base + Vector2(0, -40), 6.0, _d.accent.lightened(0.1))
	line(base + Vector2(5, -32), base + Vector2(14, -54), _d.accent, 3.5)
	line(base + Vector2(-5, -30), base + Vector2(-10, -18), _d.accent.darkened(0.1), 3.0)
	dot(base + Vector2(15, -58), 4.0 + sin(_t * 6.0), Color("feca57"))
	dot(base + Vector2(15, -60), 2.0, Color("fff59d"))
	return 92.0


static func _garden() -> float:
	poly([lp(0.05, 0.05), lp(_w - 0.05, 0.05), lp(_w - 0.05, _dp - 0.05), lp(0.05, _dp - 0.05)], Color("ecf0f1"))
	outline([lp(0.05, 0.05), lp(_w - 0.05, 0.05), lp(_w - 0.05, _dp - 0.05), lp(0.05, _dp - 0.05)], Color("6d4c41"), 2.0)
	for i in 7:
		var b := 0.3 + i * (_dp - 0.6) / 6.0
		line(lp(0.2, b, 0), lp(_w * 0.5, b, 0), Color("bdc3c7"), 1.0)
	_ci.draw_colored_polygon(ellipse(_w * 0.72, _dp * 0.6, 0.75, 1), c(Color("0abde3")))
	ring(_w * 0.72, _dp * 0.6, 0.75, 1, Color("7f8c8d"), 2.0)
	var pts := PackedVector2Array()
	for i in 11:
		var k := PI * i / 10.0
		pts.append(lp(_w * 0.72, lerpf(_dp * 0.6 - 0.85, _dp * 0.6 + 0.85, i / 10.0), 2 + sin(k) * 11))
	_ci.draw_polyline(pts, c(_d.accent.darkened(0.3)), 5.0, true)
	_ci.draw_polyline(pts, c(_d.accent), 3.0, true)
	for q in [Vector2(0.5, 0.6), Vector2(1.2, 1.6), Vector2(0.8, 2.3)]:
		dot(lp(q.x, q.y, 3), 5.0, Color("636e72"))
		dot(lp(q.x, q.y, 4) + Vector2(-1, -1), 2.0, Color("95a5a6"))
	for q in [Vector2(0.5, _dp - 0.5), Vector2(_w - 0.5, 0.5)]:
		box(q.x - 0.05, q.y - 0.05, q.x + 0.05, q.y + 0.05, 0, 12, Color("6d4c41"), false)
		dot(lp(q.x, q.y, 18), 10.0, Color("e84393").lightened(0.25))
		dot(lp(q.x, q.y, 22) + Vector2(-3, 0), 7.0, Color("fd79a8"))
		dot(lp(q.x, q.y, 25) + Vector2(2, -1), 4.0, Color("ffcce7"))
	box(_w * 0.3 - 0.1, 0.4, _w * 0.3 + 0.1, 0.6, 0, 18, Color("95a5a6"))
	pyramid(_w * 0.3 - 0.2, 0.3, _w * 0.3 + 0.2, 0.7, 18, 27, Color("7f8c8d"))
	dot(lp(_w * 0.3, 0.5, 15), 2.5, Color("feca57"))
	return 32.0


static func _block() -> float:
	box(0.1, 0.1, _w - 0.1, _dp - 0.1, 0, _d.height, _d.color)
	sign_board(lp(_w * 0.5, _dp * 0.5, _d.height + 12), 16)
	return _d.height + 20.0
