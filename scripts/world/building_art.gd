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
const ALWAYS_ANIMATED := [&"fountain", &"flume", &"pond", &"lamp", &"boats", &"slides", &"cinema", &"enclosure"]

static var _ci: CanvasItem
static var _o: Vector2
static var _tint: Color
static var _t: float
static var _on: bool
static var _d: BuildingData
static var _rot: int
static var _w: float ## largeur locale (a)
static var _dp: float ## profondeur locale (b)


## Bâtiments en 3D low-poly : images pré-rendues par tools/render_3d_sprites.gd et
## décrites dans assets/sprites3d/manifest.json (animation, recadrage, véhicules...).
## Un bâtiment absent du manifeste garde son dessin en code.
static var use_3d_sprites := true
static var _manifest3d: Dictionary = {}
static var _manifest_loaded := false
static var _tex3d := {}
static var _tracks3d := {}
const SPRITES_3D := "res://assets/sprites3d/"


static func _entry3d(id: StringName) -> Dictionary:
	if not _manifest_loaded:
		_manifest_loaded = true
		var path := SPRITES_3D + "manifest.json"
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is JSON and (res as JSON).data is Dictionary:
				_manifest3d = (res as JSON).data
	return _manifest3d.get(String(id), {})


static func _tex(name: String) -> Texture2D:
	if not _tex3d.has(name):
		var path := SPRITES_3D + name + ".png"
		_tex3d[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex3d[name]


## Dessine le bâtiment à partir de ses images 3D. Renvoie la hauteur du sommet, ou -1.
static func _draw_3d(e: Dictionary, top_vertex: Vector2, tint: Color, t: float, running: bool) -> float:
	var r: int = int(e.rots[_rot])
	var frames: int = int(e.frames)
	var name := "%s_%d_" % [_d.id, r]
	if bool(e.get("variants", false)):
		# Images = variantes (arbres, massifs) : une par emplacement, stable
		name += str(_seed() % frames)
	elif frames > 1 and running:
		name += str(int(t * float(e.fps)) % frames)
	elif bool(e.get("idle", false)):
		name += "idle"
	else:
		name += "0"
	var tex := _tex(name)
	if tex == null:
		return -1.0
	if _ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR:
		_ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sc: float = e.scale
	var canvas := Vector2(e.canvas[0], e.canvas[1])
	var off: Array = e.off[str(r)]
	var fp := _d.footprint(_rot)
	var bottom := p(fp.x, fp.y)
	var origin := bottom + (Vector2(off[0], off[1]) - Vector2(canvas.x * 0.5, canvas.y - float(e.anchor))) * sc
	_ci.draw_texture_rect(tex, Rect2(origin, tex.get_size() * sc), false, tint)
	var over := _tex(name + "_over") if bool(e.get("over", false)) else null
	if e.has("vehicle"):
		var vs := _vehicles_3d(e, t, running)
		var od: Array = e.get("over_depth", [_w * 0.5, _dp * 0.5])
		var q := lw(od[0], od[1])
		var depth := q.x + q.y
		for v in vs:
			if v[0] < depth:
				_draw_vehicle(e, v, tint)
		if over:
			_ci.draw_texture_rect(over, Rect2(origin, over.get_size() * sc), false, tint)
		for v in vs:
			if v[0] >= depth:
				_draw_vehicle(e, v, tint)
	elif over:
		_ci.draw_texture_rect(over, Rect2(origin, over.get_size() * sc), false, tint)
	if e.has("sign"):
		var s: Array = e.sign
		# Pastille sur la façade, ou sur le toit quand la façade est cachée
		if s.size() >= 6 and not face_visible(Vector2i(0, 1)):
			sign_board(lp(s[0], s[4], s[5]), int(float(s[3]) * 0.85))
		else:
			sign_board(lp(s[0], s[1], s[2]), int(float(s[3]) * 0.85))
	return float(e.top)


## Véhicules à poser sur l'image : [profondeur, position écran, direction locale (a, b), tête ?]
static func _vehicles_3d(e: Dictionary, t: float, on: bool) -> Array:
	var out := []
	match String(e.vehicle):
		"coaster":
			var key := String(_d.id)
			if not _tracks3d.has(key):
				var tr := RidePaths.coaster(_d.id, _w, _dp, _d.height)
				var length := 0.0
				var pts: Array[Vector2] = tr.pts
				for i in pts.size():
					length += pts[i].distance_to(pts[(i + 1) % pts.size()])
				tr["length"] = length
				_tracks3d[key] = tr
			var track: Dictionary = _tracks3d[key]
			var pos := t * 0.1 if on else 0.22
			for i in 5:
				var at := RidePaths.coaster_at(track, pos - i * 0.3 / float(track.length))
				out.append(_veh(at[0], at[1] + 4.0, at[2], i == 0))
		"train":
			var base := t * 0.7 if on else 0.9
			for i in 4:
				var ang := base - i * 0.42
				var q := RidePaths.train_at(_w, _dp, ang)
				out.append(_veh(q, 3.5, RidePaths.train_at(_w, _dp, ang + 0.05) - q, i == 0))
		"flume":
			for i in 3:
				var ang := (t * 0.5 if on else 0.0) + i * TAU / 3.0
				var q := RidePaths.flume_at(_w, _dp, ang)
				out.append(_veh(q, 3.0, RidePaths.flume_at(_w, _dp, ang + 0.05) - q, false))
		"bumper":
			for i in 6:
				var q := RidePaths.bumper_at(_w, _dp, i, t, on)
				var q2 := RidePaths.bumper_at(_w, _dp, i, t + 0.05, on)
				out.append(_veh(q, 4.4, q2 - q if on else Vector2(cos(i * 1.3), sin(i * 1.3)), false))
		"boats":
			for i in 5:
				out.append(_veh(RidePaths.boat_at(_w, _dp, i, t, on), 3.5, Vector2.RIGHT, false))
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out


static func _veh(q: Vector2, h: float, dir: Vector2, lead: bool) -> Array:
	var wq := lw(q.x, q.y)
	# Direction monde : même rotation que les positions
	var wd := lw(q.x + dir.x, q.y + dir.y) - wq
	return [wq.x + wq.y, lp(q.x, q.y, h), wd, lead]


static func _draw_vehicle(e: Dictionary, v: Array, tint: Color) -> void:
	var wd: Vector2 = v[2]
	var k := 0
	if wd.length_squared() > 0.000001:
		k = posmod(int(round(atan2(wd.y, wd.x) / (PI / 4.0))), 8)
	var tex: Texture2D = null
	if v[3]:
		tex = _tex("veh_%s_lead_%d" % [_d.id, k])
	if tex == null:
		tex = _tex("veh_%s_%d" % [_d.id, k])
	if tex == null:
		return
	var sc: float = e.get("veh_scale", 0.5)
	var sz := tex.get_size() * sc
	_ci.draw_texture_rect(tex, Rect2(v[1] - sz * 0.5, sz), false, tint)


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
	if use_3d_sprites:
		var e := _entry3d(d.id)
		if not e.is_empty():
			var top3 := _draw_3d(e, top_vertex, tint, t, running)
			if top3 >= 0.0:
				_level_flags(level)
				return top3
	_cast_shadow()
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
		&"th_mast": top = _th_mast()
		&"th_treasure": top = _th_treasure()
		&"th_cactus": top = _th_cactus()
		&"th_wagon": top = _th_wagon()
		&"th_rocket": top = _th_rocket()
		&"th_planet": top = _th_planet()
		&"th_mushroom": top = _th_mushroom()
		&"th_tower": top = _th_tower()
		&"fountain": top = _fountain()
		&"arch": top = _arch()
		&"pond": top = _pond()
		&"statue": top = _statue()
		&"garden": top = _garden()
		&"enclosure": top = _enclosure()
		&"rocks": top = _rocks()
		_: top = _block()
	_level_flags(level)
	return top


## Fanions dorés selon le niveau d'amélioration (sur la façade)
static func _level_flags(level: int) -> void:
	for i in level - 1:
		var fa := 0.25 + i * 0.35
		var base := lp(fa, _dp - 0.08, 0)
		line(base, base + Vector2(0, -24), Color("dfe6e9"), 1.5)
		poly([base + Vector2(0, -24), base + Vector2(10, -21), base + Vector2(0, -17)], Color("feca57"))


## Pas d'ombre portée générique pour ces styles (plats, ou qui dessinent la leur)
const NO_CAST_SHADOW := [&"tree", &"palm", &"hedge", &"flowers", &"pond", &"garden", &"enclosure", &"rocks", &"boats", &"train", &"flume", &"bench", &"bin"]


## Ombre portée douce au sol, vers la droite (lumière venant de la gauche).
## Dessinée avant le bâtiment : seule la partie qui dépasse de l'emprise se voit.
static func _cast_shadow() -> void:
	if _d.art in NO_CAST_SHADOW:
		if _d.art == &"bench" or _d.art == &"bin":
			ground_shadow(0.5, 0.5, 0.25, Vector2(5, 2), 0.18)
		return
	var W := _d.footprint(_rot)
	var hs := clampf(_d.height * 0.6, 10.0, 34.0) + minf(W.x, W.y) * 4.0
	var i := 0.12
	for k in 3:
		var s := Vector2(1.0, 0.22) * hs * (1.0 - k * 0.18)
		var e := i - k * 0.05
		var p00 := p(e, e)
		var pw0 := p(W.x - e, e)
		var pwh := p(W.x - e, W.y - e)
		var p0h := p(e, W.y - e)
		poly([p00, p00 + s, pw0 + s, pwh + s, pwh, p0h], Color(0.05, 0.08, 0.14, 0.13))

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
	var wn := world_normal(n)
	return wn == Vector2i(1, 0) or wn == Vector2i(0, 1)


## Normale monde d'une face locale
static func world_normal(n: Vector2i) -> Vector2i:
	match _rot:
		0: return n
		1: return Vector2i(n.y, -n.x)
		2: return -n
		_: return Vector2i(-n.y, n.x)


## Assombrissement d'une face verticale locale, selon la lumière (comme wbox)
static func face_dark(n: Vector2i) -> float:
	return 0.4 if world_normal(n) == Vector2i(1, 0) else 0.2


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
	gpoly([p(u0, v1, h0), p(u1, v1, h0), p(u1, v1, h1), p(u0, v1, h1)], col.darkened(0.03), col.darkened(0.2))
	gpoly([p(u1, v0, h0), p(u1, v1, h0), p(u1, v1, h1), p(u1, v0, h1)], col.darkened(0.3), col.darkened(0.42))
	var top := [p(u0, v0, h1), p(u1, v0, h1), p(u1, v1, h1), p(u0, v1, h1)]
	poly(top, col.lightened(0.12))
	if edge:
		# Arêtes avant du dessus éclairées, arête verticale d'angle
		line(p(u0, v1, h1), p(u1, v1, h1), col.lightened(0.32), 1.0)
		line(p(u1, v1, h1), p(u1, v0, h1), col.lightened(0.12), 1.0)
		line(p(u1, v1, h0), p(u1, v1, h1), col.darkened(0.5), 1.0)
		# Contour de la silhouette pour les volumes assez grands (style dessin animé)
		if (u1 - u0) + (v1 - v0) > 0.6 and h1 - h0 > 5.0:
			var ol := col.darkened(0.62)
			_ci.draw_polyline(PackedVector2Array([p(u0, v1, h0), p(u0, v1, h1), p(u0, v0, h1), p(u1, v0, h1), p(u1, v0, h0), p(u1, v1, h0), p(u0, v1, h0)]), c(ol), 1.3, true)
		else:
			outline(top, col.darkened(0.45), 1.0)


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
	frustum(ca, cb, r, r, h0, h1, col)


## Tronc de cône (gobelet, pot...) : rayon r0 en bas, r1 en haut ; cap = disque du dessus
static func frustum(ca: float, cb: float, r0: float, r1: float, h0: float, h1: float, col: Color, cap := true) -> void:
	var side := ellipse(ca, cb, r0, h0, 0.0, PI, 16)
	side.append_array(ellipse(ca, cb, r1, h1, PI, 0.0, 16))
	# Dégradé horizontal : plus clair à gauche
	var cols := PackedColorArray()
	var ctr := lp(ca, cb, 0).x
	var rm := maxf(r0, r1)
	for q in side:
		var k := clampf((q.x - ctr) / (RX * rm) * 0.5 + 0.5, 0.0, 1.0)
		cols.append(c(col.darkened(0.1).lerp(col.darkened(0.45), k)))
	_ci.draw_polygon(side, cols)
	if cap:
		disc(ca, cb, r1, h1, col.lightened(0.06))


## Dôme posé sur un cercle local (rayon r, à la hauteur h), qui monte de dh px
static func dome(ca: float, cb: float, r: float, h: float, dh: float, col: Color) -> void:
	var ctr := lp(ca, cb, h)
	var pts := ellipse(ca, cb, r, h, 0.0, PI, 12)
	for i in 13:
		var t := PI - PI * i / 12.0
		pts.append(ctr + Vector2(cos(t) * RX * r, -sin(t) * (RY * r + dh)))
	gpoly(Array(pts), col.lightened(0.15), col.darkened(0.2))
	dot(ctr + Vector2(-RX * r * 0.35, -(RY * r + dh) * 0.6), maxf(1.2, r * 4.0), Color(1, 1, 1, 0.35))


## Étoile à 5 branches, face à la caméra
static func star(at: Vector2, r: float, col: Color) -> void:
	var pts := []
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(at + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	poly(pts, col)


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
	# Pastille arrondie dans la couleur du bâtiment, icône blanche, contour sombre
	var fill := _d.color
	if fill.get_luminance() > 0.62:
		fill = _d.accent if _d.accent.get_luminance() < 0.62 else Color("34495e")
	fill = fill.darkened(0.08)
	var r := Rect2(at - Vector2(w * 0.5 + 5, size * 0.5 + 4), Vector2(w + 10, size + 8))
	var rad := minf(6.0, r.size.y * 0.5)
	rrect(Rect2(r.position + Vector2(1.5, 2.5), r.size), rad, Color(0.05, 0.05, 0.1, 0.3))
	rrect(r.grow(1.3), rad + 1.3, fill.darkened(0.55))
	rrect(r, rad, fill)
	rrect(Rect2(r.position + Vector2(2, 1.5), Vector2(r.size.x - 4, r.size.y * 0.38)), rad * 0.7, fill.lightened(0.18))
	_ci.draw_string(font, Vector2(at.x - w * 0.5, at.y + size * 0.5 - 1), _d.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c(Color("fffdf5")))


## Rectangle aux coins arrondis
static func rrect(r: Rect2, rad: float, col: Color) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var cc := c(col)
	_ci.draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(r.size.x - rad * 2, r.size.y)), cc)
	_ci.draw_rect(Rect2(r.position + Vector2(0, rad), Vector2(r.size.x, r.size.y - rad * 2)), cc)
	for q in [r.position + Vector2(rad, rad), r.position + Vector2(r.size.x - rad, rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]:
		_ci.draw_circle(q, rad, cc)


static func person(at: Vector2, col: Color) -> void:
	_ci.draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 5)), c(col))
	_ci.draw_circle(at + Vector2(0, -9), 2.0, c(Color("f5cba7")))


## Dallage sous les attractions et commerces (donne une base cohérente)
static func plaza(col := Color("ddcfb4")) -> void:
	var W := _d.footprint(_rot)
	poly([p(0, 0), p(W.x, 0), p(W.x, W.y), p(0, W.y)], col)
	for i in range(1, W.x * 2):
		line(p(i * 0.5, 0, 0), p(i * 0.5, W.y, 0), col.darkened(0.08), 1.0)
	for j in range(1, W.y * 2):
		line(p(0, j * 0.5, 0), p(W.x, j * 0.5, 0), col.darkened(0.08), 1.0)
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
	if _d.id == &"haunted_house":
		return _haunted()
	var kids := _d.id == &"kids_kingdom"
	var fv := face_visible(Vector2i(0, 1))
	var h := 32.0 + _w * 4.0
	var a0 := 0.3
	var b0 := 0.3
	var a1 := _w - 0.3
	var b1 := _dp - 0.3
	if kids and not fv:
		_kids_slide(a0, a1, b1, h)
	box(a0, b0, a1, b1, 0, h, _d.color, false)
	var brick := _d.color.darkened(0.12) if kids else _d.color.darkened(0.3)
	# Briques sur les faces visibles
	for i in range(1, int(h / 6.0)):
		var hh := i * 6.0
		if face_visible(Vector2i(0, 1)):
			line(lp(a0, b1, hh), lp(a1, b1, hh), brick, 1.0)
		if face_visible(Vector2i(1, 0)):
			line(lp(a1, b0, hh), lp(a1, b1, hh), brick.darkened(0.2), 1.0)
		if face_visible(Vector2i(-1, 0)):
			line(lp(a0, b0, hh), lp(a0, b1, hh), brick.darkened(0.2), 1.0)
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
		if kids:
			# Arc-en-ciel au-dessus de la porte
			var cols := [Color("ff7675"), Color("fdcb6e"), Color("55efc4"), Color("74b9ff")]
			for k in 4:
				var arc := PackedVector2Array()
				var r := 0.48 - k * 0.06
				for i in 13:
					var tt := PI * i / 12.0
					arc.append(lp(dm + cos(tt) * r, b1 + 0.01, 20 + sin(tt) * r * 30.0))
				_ci.draw_polyline(arc, c(cols[k]), 2.5, true)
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
		var ci: int = corners.find(cr)
		var roof: Color = [_d.accent, Color("74b9ff"), Color("55efc4"), Color("a29bfe")][ci] if kids else _d.accent
		cone(q.x, q.y, 0.36, h + 16, h + 38, roof, roof.lightened(0.3) if kids else _d.accent.lightened(0.25))
		var flag := lp(q.x, q.y, h + 45)
		var fc: Color = [Color("e74c3c"), Color("fdcb6e"), Color("0984e3"), Color("00b894")][ci] if kids else Color("e74c3c")
		poly([flag, flag + Vector2(9 + sin(_t * 3.0) * 2.0, 2), flag + Vector2(0, 5)], fc)
	if kids:
		# Guirlande de fanions entre les tours de façade
		if fv:
			var n2 := 10
			for i in n2:
				var p0 := lp(lerpf(a0, a1, float(i) / n2), b1, h + 12 - sin(PI * i / n2) * 6.0)
				var p1 := lp(lerpf(a0, a1, float(i + 1) / n2), b1, h + 12 - sin(PI * (i + 1) / n2) * 6.0)
				poly([p0, p1, (p0 + p1) * 0.5 + Vector2(0, 6)], [Color("ff7675"), Color("fdcb6e"), Color("74b9ff"), Color("55efc4")][i % 4])
			_kids_slide(a0, a1, b1, h)
	return h + 48.0

## Toboggan jaune qui descend du rempart, côté façade
static func _kids_slide(a0: float, a1: float, b1: float, h: float) -> void:
	var tube := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		tube.append(lp(lerpf(a1 - 0.5, a1 - 0.05, k) + sin(k * PI) * 0.12, lerpf(b1, b1 + 0.28, k), lerpf(h - 4, 2, k)))
	_ci.draw_polyline(tube, c(Color("e17055")), 7.0, true)
	_ci.draw_polyline(tube, c(Color("fdcb6e")), 4.0, true)
	if _on:
		person(tube[int(fmod(_t * 0.6, 1.0) * 12)], Color("74b9ff"))


## Maison hantée : manoir de travers, arbre mort, tombes, chauves-souris
static func _haunted() -> float:
	var fv := face_visible(Vector2i(0, 1))
	var ground := [lp(0, 0), lp(_w, 0), lp(_w, _dp), lp(0, _dp)]
	poly(ground, Color("4b5320"))
	# Tombes et arbre mort à l'avant gauche : derrière si la façade est cachée
	if not fv:
		_haunted_yard()
	var a0 := 0.4
	var b0 := 0.3
	var a1 := _w - 0.5
	var b1 := _dp - 0.9
	var wh := 34.0
	var wall := _d.color
	box(a0, b0, a1, b1, 0, wh, wall)
	# Planches
	for i in range(1, 6):
		var hh := i * wh / 6.0
		if fv:
			line(lp(a0, b1, hh), lp(a1, b1, hh), wall.darkened(0.35), 1.0)
		if face_visible(Vector2i(1, 0)):
			line(lp(a1, b0, hh), lp(a1, b1, hh), wall.darkened(0.55), 1.0)
	var flick := func(k: int) -> Color:
		if not _on:
			return Color("2d3436")
		return Color("f9e79f") if fmod(_t * 1.7 + k * 1.3, 2.0) < 1.1 else Color("6c5ce7")
	if fv:
		var dm := (a0 + a1) * 0.5
		# Porte en ogive
		poly([lp(dm - 0.2, b1 + 0.01, 0), lp(dm + 0.2, b1 + 0.01, 0), lp(dm + 0.2, b1 + 0.01, 13), lp(dm, b1 + 0.01, 18), lp(dm - 0.2, b1 + 0.01, 13)], Color("1e1e1e"))
		box(dm - 0.3, b1, dm + 0.3, b1 + 0.2, 0, 2, Color("636e72"), false)
		for k in 3:
			var aa := lerpf(a0 + 0.2, a1 - 0.45, k / 2.0)
			if absf(aa + 0.12 - dm) < 0.3:
				continue
			var gc: Color = flick.call(k)
			window_b(b1 + 0.01, aa, 18, 0.24, 9, gc)
			window_b(b1 + 0.01, aa, 5, 0.24, 7, gc.darkened(0.3))
			# Planche clouée en travers
			line(lp(aa - 0.04, b1 + 0.02, 6), lp(aa + 0.28, b1 + 0.02, 11), Color("8d6e63"), 2.0)
	if face_visible(Vector2i(1, 0)):
		var gc2: Color = flick.call(5)
		window_a(a1 + 0.01, (b0 + b1) * 0.5 - 0.15, 18, 0.3, 9, gc2)
	# Toit pentu de travers + tour avec flèche
	gable(a0 - 0.1, b0 - 0.1, a1 + 0.1, b1 + 0.1, wh, wh + 26, _d.accent.darkened(0.45))
	var ta := a1 - 0.05
	var tb := b0 + 0.35
	cylinder(ta, tb, 0.32, 0, wh + 22, wall.lightened(0.05))
	var tg: Color = flick.call(7)
	dot(lp(ta, tb, wh + 12) + Vector2(-2, 0), 2.5, tg)
	cone(ta, tb, 0.4, wh + 22, wh + 52, _d.accent.darkened(0.35), _d.accent.darkened(0.5), 0.0, 8)
	if fv:
		_haunted_yard()
	# Chauves-souris qui tournent autour de la tour
	if _on:
		for k in 3:
			var ang := _t * 1.3 + k * TAU / 3.0
			var bp := lp(ta, tb, wh + 40 + sin(_t * 3.0 + k) * 4.0) + Vector2(cos(ang) * 22.0, sin(ang) * 8.0)
			var flap := 3.0 * sin(_t * 14.0 + k)
			poly([bp, bp + Vector2(-6, -2 - flap), bp + Vector2(-3, 1)], Color("1e1e1e"))
			poly([bp, bp + Vector2(6, -2 - flap), bp + Vector2(3, 1)], Color("1e1e1e"))
			dot(bp, 1.4, Color("1e1e1e"))
	# Brume au sol
	for k in 3:
		var fx := fmod(_t * 0.15 + k * 0.33, 1.0)
		dot(lp(0.3 + fx * (_w - 0.6), _dp - 0.3, 2), 7.0, Color(1, 1, 1, 0.12))
	return wh + 56.0


static func _haunted_yard() -> void:
	# Arbre mort (coin avant gauche)
	var root := lp(0.25, _dp - 0.3, 0)
	line(root, root + Vector2(1, -26), Color("3e2723"), 3.0)
	line(root + Vector2(1, -16), root + Vector2(-9, -26), Color("3e2723"), 2.0)
	line(root + Vector2(1, -22), root + Vector2(9, -34), Color("3e2723"), 1.8)
	line(root + Vector2(-5, -22), root + Vector2(-7, -31), Color("3e2723"), 1.2)
	line(root + Vector2(6, -30), root + Vector2(12, -31), Color("3e2723"), 1.2)
	# Tombes
	for k in 3:
		var g := lp(0.8 + k * 0.55, _dp - 0.35 + (k % 2) * 0.12, 0)
		_ci.draw_rect(Rect2(g + Vector2(-3, -8), Vector2(6, 8)), c(Color("95a5a6")))
		_ci.draw_circle(g + Vector2(0, -8), 3.0, c(Color("95a5a6")))
		line(g + Vector2(-1.5, -6), g + Vector2(1.5, -6), Color("636e72"), 0.8)
	# Grille en fer forgé le long de l'avant
	for i in 13:
		var a := lerpf(0.1, _w - 0.1, i / 12.0)
		line(lp(a, _dp - 0.05, 0), lp(a, _dp - 0.05, 9), Color("2d3436"), 1.0)
	line(lp(0.1, _dp - 0.05, 7), lp(_w - 0.1, _dp - 0.05, 7), Color("2d3436"), 1.0)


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
		var rr := 1.0
		var h := 9.0 + maxf(0.0, sin(a * 2.0 + 0.6)) * 34.0 * h_scale + maxf(0.0, sin(a * 3.0 - 1.0)) * 14.0 * h_scale
		if _d.id == &"wild_mouse":
			# Virages en épingle : tracé en fleur, plateau surélevé
			rr = 1.0 - 0.22 * (0.5 + 0.5 * cos(a * 4.0))
			h = 9.0 + clampf(sin(a + 0.3) * 2.5, 0.0, 1.0) * 26.0 * h_scale
		elif _d.id == &"hyper_coaster":
			# Une seule très grande chute, puis des bosses
			h = 9.0 + pow(maxf(0.0, sin(a + 0.5)), 3.0) * 48.0 * h_scale + maxf(0.0, sin(a * 4.0 + 1.0)) * 8.0 * h_scale
		var la := _w * 0.5 + cos(a) * (_w * 0.5 - ma) * rr
		var lb := _dp * 0.5 + sin(a) * (_dp * 0.5 - mb) * rr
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
	# Poutre colorée + traverses + deux rails en acier
	_ci.draw_polyline(rail, c(_d.color.darkened(0.3)), 4.0, true)
	for i in range(0, n, 2):
		line(rail[i], rail2[i], _d.color.darkened(0.45), 1.5)
	_ci.draw_polyline(rail2, c(Color("7f8c8d")), 2.5, true)
	_ci.draw_polyline(rail2, c(Color("ecf0f1")), 1.0, true)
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
	var sa := _w * 0.5
	box(sa - 0.6, _dp - 0.75, sa + 0.6, _dp - 0.1, 0, 4, Color("bdc3c7"))
	box(sa - 0.45, _dp - 0.7, sa + 0.45, _dp - 0.45, 4, 13, Color("dfe6e9"))
	if face_visible(Vector2i(0, 1)):
		face_b(_dp - 0.45 + 0.01, sa - 0.4, sa + 0.4, 6, 11, Color("a8e6ef"))
	for s in [-0.55, 0.55]:
		line(lp(sa + s, _dp - 0.15, 4), lp(sa + s, _dp - 0.15, 14), Color("7f8c8d"), 1.5)
	box(sa - 0.65, _dp - 0.85, sa + 0.65, _dp, 14, 17, _d.color)
	if face_visible(Vector2i(0, 1)):
		for k in 6:
			if k % 2 == 0:
				face_b(_dp + 0.005, sa - 0.65 + k * 0.2167, sa - 0.65 + (k + 1) * 0.2167, 14, 17, _d.accent)
	gable(sa - 0.6, _dp - 0.85, sa + 0.6, _dp, 17, 24, _d.color)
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
		var at := lp(q.x, q.y, h + 9)
		var nq := pts[i1]
		var dir := (lp(nq.x, nq.y, hs[i1]) - lp(q.x, q.y, h)).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		# Caisse, siège sombre, passager ; nez arrondi sur la voiture de tête
		_ci.draw_rect(Rect2(at + Vector2(-5, -1), Vector2(10, 6)), c(col))
		_ci.draw_rect(Rect2(at + Vector2(-5, 4), Vector2(10, 1.5)), c(Color("2d3436")))
		_ci.draw_rect(Rect2(at + Vector2(-3, -3), Vector2(6, 2.5)), c(Color("2d3436")))
		if k == 0:
			dot(at + Vector2(dir.x * 5.0, 2 + dir.y * 3.0), 3.2, col.lightened(0.1))
			dot(at + Vector2(dir.x * 6.5, 1.5 + dir.y * 3.0), 1.0, Color("fff59d"))
		person(at + Vector2(0, -1), [Color("ff7675"), Color("74b9ff")][k % 2])
	return top + 14.0


## Catapulte : deux pylônes en treillis, élastiques en V, pod sphérique propulsé
static func _catapult() -> float:
	plaza()
	var ca := _w * 0.5
	var cb := _dp * 0.5
	var H := 120.0
	box(ca - 0.45, cb - 0.45, ca + 0.45, cb + 0.45, 0, 5, Color("b2bec3"))
	fence(6.0, _d.accent)
	# Pylônes le long de l'axe a, de l'arrière vers l'avant
	var feet := [Vector2(0.35, cb), Vector2(_w - 0.35, cb)]
	feet.sort_custom(func(x, y): return lw(x.x, x.y).x + lw(x.x, x.y).y < lw(y.x, y.y).x + lw(y.x, y.y).y)
	var tops := []
	for q: Vector2 in feet:
		var base := lp(q.x, q.y, 0)
		var lean := (lp(ca, cb, 0) - base) * 0.25
		var tip := base + lean + Vector2(0, -H)
		tops.append(tip)
		for s in [-3.5, 3.5]:
			line(base + Vector2(s, 0), tip + Vector2(s * 0.5, 0), _d.color.darkened(0.2), 2.5)
		var steps := 12
		for k in steps:
			var p0 := base.lerp(tip, float(k) / steps)
			var p1 := base.lerp(tip, float(k + 1) / steps)
			var w0 := lerpf(3.5, 1.75, float(k) / steps)
			var w1 := lerpf(3.5, 1.75, float(k + 1) / steps)
			line(p0 + Vector2(-w0, 0), p1 + Vector2(w1, 0), _d.color, 1.0)
		dot(tip + Vector2(0, -3), 2.5, Color("ff7675") if fmod(_t, 1.0) < 0.5 else Color("ffeaa7"))
	# Pod : au repos dans son berceau ; en marche, tiré puis propulsé et qui rebondit
	var ph := fmod(_t * 0.25, 1.0) if _on else 0.0
	var ride_h := 10.0
	if _on:
		if ph < 0.15:
			ride_h = 10.0
		else:
			var k := (ph - 0.15) / 0.85
			ride_h = 10.0 + (H - 30.0) * absf(sin(k * PI * 2.5)) * exp(-k * 2.2)
	var pod := lp(ca, cb, ride_h + 9)
	var t0: Vector2 = tops[0]
	var t1: Vector2 = tops[1]
	line(t0, pod, Color("2d3436"), 1.2)
	line(t1, pod, Color("2d3436"), 1.2)
	# Berceau de départ
	cylinder(ca, cb, 0.3, 5, 9, Color("636e72"))
	_ci.draw_circle(pod, 10.0, c(_d.accent.darkened(0.3)))
	_ci.draw_circle(pod, 9.0, c(_d.accent))
	_ci.draw_rect(Rect2(pod + Vector2(-6, -3), Vector2(12, 5)), c(Color("dff9fb")))
	person(pod + Vector2(-2.5, 2), Color("fdcb6e"))
	person(pod + Vector2(2.5, 2), Color("74b9ff"))
	_ci.draw_circle(pod + Vector2(-3, -5), 2.0, c(Color(1, 1, 1, 0.5)))
	return H + 12.0

static func _tower() -> float:
	if _d.id == &"catapult":
		return _catapult()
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
	var fv := face_visible(Vector2i(0, 1))
	if not fv:
		_stall_extra(a0, b0, a1, b1) # derrière le stand : dessiné avant lui
	box(a0, b0, a1, b1, 0, 14, _d.color.lightened(0.2))
	if fv:
		# Panneau du comptoir à rayures + produits sur le comptoir
		for i in int((a1 - a0) / 0.1):
			var aa := a0 + i * 0.1
			face_b(b1, aa, aa + 0.05, 1, 12, _d.color.darkened(0.15))
		box(a0 - 0.02, b1 - 0.12, a1 + 0.02, b1 + 0.04, 13, 15, Color("ecf0f1"))
		_stall_goods(a0, a1, b1 - 0.04, 15.0)
	if face_visible(Vector2i(1, 0)):
		# Ardoise du menu sur le côté
		face_a(a1 + 0.01, b0 + 0.2, b0 + 0.55, 4, 12, Color("2d3436"))
		for k in 3:
			line(lp(a1 + 0.01, b0 + 0.25, 10 - k * 2), lp(a1 + 0.01, b0 + 0.5, 10 - k * 2), Color.WHITE, 0.7)
	# Poteaux + auvent rayé à festons
	line(lp(a0 + 0.04, b1 + 0.15, 0), lp(a0 + 0.04, b1 + 0.15, 32), Color("dfe6e9"), 1.5)
	line(lp(a1 - 0.04, b1 + 0.15, 0), lp(a1 - 0.04, b1 + 0.15, 32), Color("dfe6e9"), 1.5)
	# Rayures : couleur d'accent, ou couleur principale si l'accent est blanc
	var stripe := _d.accent if _d.accent.get_luminance() < 0.85 else _d.color
	var n := int(_w * 5)
	for i in n:
		var a := a0 - 0.05 + (a1 - a0 + 0.1) * i / n
		var b := a0 - 0.05 + (a1 - a0 + 0.1) * (i + 1) / n
		var col := stripe if i % 2 == 0 else Color.WHITE
		poly([lp(a, b0, 37), lp(b, b0, 37), lp(b, b1 + 0.3, 29), lp(a, b1 + 0.3, 29)], col)
		if face_visible(Vector2i(0, 1)):
			var m := lp((a + b) * 0.5, b1 + 0.3, 29)
			_ci.draw_circle(m + Vector2(0, 1), 2.6, c(col.darkened(0.1)))
	# Enseigne sur mât
	var sp := lp(_w * 0.5, b0 + 0.2, 37)
	line(sp, sp + Vector2(0, -8), Color("7f8c8d"), 1.5)
	sign_board(sp + Vector2(0, -16), 13)
	if fv:
		_stall_extra(a0, b0, a1, b1)
	_stall_top(a0, b0, a1, b1)
	return 56.0


## Produits posés sur le comptoir (le long de a, à la profondeur b, hauteur h)
static func _stall_goods(a0: float, a1: float, b: float, h: float) -> void:
	var count := int(_w * 3)
	for i in count:
		var a := lerpf(a0 + 0.1, a1 - 0.1, (i + 0.5) / count)
		var q := lp(a, b, h)
		match _d.id:
			&"hotdog":
				if i == 1:
					_ci.draw_rect(Rect2(q + Vector2(-4, -6), Vector2(3, 6)), c(Color("e74c3c")))
					_ci.draw_rect(Rect2(q + Vector2(1, -6), Vector2(3, 6)), c(Color("f9ca24")))
				else:
					_ci.draw_rect(Rect2(q + Vector2(-4.5, -3), Vector2(9, 3)), c(Color("e1a95f")))
					_ci.draw_rect(Rect2(q + Vector2(-5.5, -4.2), Vector2(11, 2)), c(Color("b33939")))
					line(q + Vector2(-3.5, -4.5), q + Vector2(3.5, -4.5), Color("f9ca24"), 0.8)
			&"pizza":
				if i == 1:
					for k in 3:
						_ci.draw_rect(Rect2(q + Vector2(-5, -2 - k * 2.2), Vector2(10, 2)), c(Color("fdfdfd").darkened(k * 0.06)))
				else:
					_ci.draw_colored_polygon(ellipse(a, b, 0.12, h + 0.5), c(Color("e1a95f")))
					_ci.draw_colored_polygon(ellipse(a, b, 0.095, h + 0.7), c(Color("d35400")))
					for k in 3:
						dot(q + Vector2(-2.5 + k * 2.5, -0.5 + (k % 2) * 1.2), 0.9, Color("f9ca24") if k != 1 else Color("8e2c1f"))
			&"icecream":
				var scoop: Color = [Color("ff9ff3"), Color("fdfdfd"), Color("8d6e63"), Color("55efc4")][i % 4]
				poly([q + Vector2(-2.2, -4), q + Vector2(2.2, -4), q + Vector2(0, 1)], Color("e1a95f"))
				dot(q + Vector2(0, -5.5), 2.6, scoop)
			&"crepes":
				if i % 2 == 0:
					_ci.draw_colored_polygon(ellipse(a, b, 0.12, h + 0.5), c(Color("f3c98b")))
					dot(q + Vector2(1, -0.3), 1.0, Color("d4a373"))
					poly([q + Vector2(-3, -1), q + Vector2(1, -1), q + Vector2(-1, -4)], Color("6d4c41"))
				else:
					_ci.draw_rect(Rect2(q + Vector2(-2.5, -6), Vector2(5, 6)), c(Color("5d4037")))
					_ci.draw_rect(Rect2(q + Vector2(-2.5, -7.5), Vector2(5, 1.8)), c(Color("fdfdfd")))
			&"drinks":
				for k in 2:
					var bc: Color = [Color("e74c3c"), Color("f39c12"), Color("27ae60")][(i + k) % 3]
					var bq := q + Vector2(-3 + k * 4, 0)
					_ci.draw_rect(Rect2(bq + Vector2(-1.3, -6), Vector2(2.6, 6)), c(bc))
					_ci.draw_rect(Rect2(bq + Vector2(-0.7, -8), Vector2(1.4, 2)), c(bc.darkened(0.3)))
			&"coffee":
				if i == 0:
					_ci.draw_rect(Rect2(q + Vector2(-4, -9), Vector2(8, 9)), c(Color("636e72")))
					_ci.draw_rect(Rect2(q + Vector2(-2, -4), Vector2(4, 1)), c(Color("2d3436")))
					dot(q + Vector2(2.5, -7.5), 0.8, Color("e74c3c"))
				else:
					_ci.draw_rect(Rect2(q + Vector2(-2, -4), Vector2(4, 4)), c(Color("fdfdfd")))
					_ci.draw_rect(Rect2(q + Vector2(-2, -4.5), Vector2(4, 1)), c(Color("6d4c41")))
					_ci.draw_arc(q + Vector2(2.4, -2), 1.3, -PI / 2, PI / 2, 5, c(Color("fdfdfd")), 1.0)
					line(q + Vector2(-0.5, -6), q + Vector2(0.5, -9), Color(1, 1, 1, 0.6), 1.0)
					line(q + Vector2(0.5, -9), q + Vector2(-0.5, -12), Color(1, 1, 1, 0.4), 1.0)
			&"smoothie":
				var fruit: Color = [Color("e84393"), Color("f39c12"), Color("2ecc71")][i % 3]
				if i % 2 == 0:
					_ci.draw_rect(Rect2(q + Vector2(-2, -9), Vector2(4, 7)), c(Color(1, 1, 1, 0.6)))
					_ci.draw_rect(Rect2(q + Vector2(-2, -5), Vector2(4, 3)), c(fruit))
					_ci.draw_rect(Rect2(q + Vector2(-2.5, -2), Vector2(5, 2)), c(Color("2d3436")))
				else:
					dot(q + Vector2(-2, -1.5), 1.8, fruit)
					dot(q + Vector2(1.5, -1.5), 1.8, Color("f9ca24"))
					dot(q + Vector2(0, -3.5), 1.8, Color("e74c3c"))
			&"balloons":
				_ci.draw_rect(Rect2(q + Vector2(-2, -8), Vector2(4, 8)), c(Color("95a5a6")))
				dot(q + Vector2(0, -8), 1.2, Color("7f8c8d"))
			&"souvenirs":
				var sc: Color = [_d.color, Color("0984e3"), Color("f9ca24")][i % 3]
				if i % 2 == 0:
					dot(q + Vector2(0, -3), 3.0, Color("b9773e")) # peluche
					dot(q + Vector2(0, -7), 2.2, Color("b9773e"))
					dot(q + Vector2(-1.8, -8.8), 1.0, Color("b9773e"))
					dot(q + Vector2(1.8, -8.8), 1.0, Color("b9773e"))
				else:
					_ci.draw_rect(Rect2(q + Vector2(-2.5, -5), Vector2(5, 5)), c(sc))
					_ci.draw_arc(q + Vector2(2.8, -2.5), 1.4, -PI / 2, PI / 2, 5, c(sc), 1.0)
			&"candy":
				if i == 1:
					dot(q + Vector2(0, -9), 3.6, Color("ffcce7"))
					dot(q + Vector2(-2, -7.5), 2.6, Color("ff9ff3"))
					line(q + Vector2(0, -6), q, Color("fdfdfd"), 1.0)
				else:
					_ci.draw_rect(Rect2(q + Vector2(-3, -8), Vector2(6, 8)), c(Color(1, 1, 1, 0.45)))
					for k in 4:
						dot(q + Vector2(-1.5 + (k % 2) * 3, -2 - (k >> 1) * 3), 1.1, [Color("e74c3c"), Color("f9ca24"), Color("0984e3"), Color("2ecc71")][(k + i) % 4])
			&"photo":
				_ci.draw_rect(Rect2(q + Vector2(-3, -6), Vector2(6, 6)), c(Color("fdfdfd")))
				_ci.draw_rect(Rect2(q + Vector2(-2.2, -5.2), Vector2(4.4, 3)), c(Color("74b9ff")))
				_ci.draw_rect(Rect2(q + Vector2(-2.2, -2.6), Vector2(4.4, 1.2)), c(Color("6ab04c")))
			_:
				dot(lp(a, b, h + 2), 2.0, [_d.accent, Color("fdcb6e"), Color("ff7675")][i % 3])


## Élément signature posé au sol devant le stand (coin avant droit)
static func _stall_extra(a0: float, b0: float, a1: float, b1: float) -> void:
	var g := lp(a1 + 0.05, b1 + 0.12, 0)
	match _d.id:
		&"icecream":
			# Cornet géant sur socle
			_ci.draw_rect(Rect2(g + Vector2(-4, -3), Vector2(8, 3)), c(Color("b2bec3")))
			poly([g + Vector2(-6, -18), g + Vector2(6, -18), g + Vector2(0, -3)], Color("e1a95f"))
			line(g + Vector2(-4, -15), g + Vector2(2, -6), Color("c68642"), 1.0)
			line(g + Vector2(4, -15), g + Vector2(-2, -6), Color("c68642"), 1.0)
			dot(g + Vector2(0, -21), 6.0, _d.accent)
			dot(g + Vector2(0, -27), 4.8, Color("fdfdfd"))
			dot(g + Vector2(-1.5, -29), 1.6, Color(1, 1, 1, 0.8))
			dot(g + Vector2(1, -32), 1.6, Color("e74c3c"))
		&"candy":
			# Sucette géante
			line(g, g + Vector2(0, -26), Color("fdfdfd"), 2.0)
			dot(g + Vector2(0, -32), 7.5, _d.color)
			for k in 3:
				_ci.draw_arc(g + Vector2(0, -32), 1.8 + k * 2.0, k * 1.2, k * 1.2 + PI * 1.3, 8, c(Color("fdfdfd")), 1.2)
		&"photo":
			# Appareil photo sur trépied
			var top := g + Vector2(0, -16)
			for s in [-4.0, 0.5, 4.0]:
				line(top, g + Vector2(s, 0), Color("2d3436"), 1.0)
			_ci.draw_rect(Rect2(top + Vector2(-5, -6), Vector2(10, 6)), c(Color("2d3436")))
			_ci.draw_rect(Rect2(top + Vector2(-3, -8), Vector2(4, 2)), c(Color("2d3436")))
			dot(top + Vector2(1, -3), 2.3, Color("636e72"))
			dot(top + Vector2(1, -3), 1.2, Color("74b9ff"))
			dot(top + Vector2(-3.5, -4.5), 0.9, Color("fdfdfd"))
		&"coffee":
			# Chevalet ardoise
			poly([g + Vector2(-4, 0), g + Vector2(-2, -12), g + Vector2(2, -12), g + Vector2(4, 0)], Color("6d4c41"))
			poly([g + Vector2(-3, -1), g + Vector2(-1.7, -11), g + Vector2(1.7, -11), g + Vector2(3, -1)], Color("2d3436"))
			for k in 3:
				line(g + Vector2(-1.5, -9 + k * 2.5), g + Vector2(1.5, -9 + k * 2.5), Color("fdfdfd"), 0.7)
		&"drinks":
			# Glacière remplie de bouteilles
			var ga := a1 + 0.05
			var gb := b1 + 0.12
			cylinder(ga, gb, 0.13, 0, 8, Color("0984e3"))
			disc(ga, gb, 0.1, 8, Color("dff9fb"))
			for k in 3:
				var bq := lp(ga, gb, 8) + Vector2(-2.5 + k * 2.5, 0)
				_ci.draw_rect(Rect2(bq + Vector2(-0.8, -4), Vector2(1.6, 4)), c([Color("e74c3c"), Color("f39c12"), Color("27ae60")][k]))
		&"hotdog":
			# Roues de charrette sur le côté
			for s in [[a1 + 0.01, Vector2i(1, 0)], [a0 - 0.01, Vector2i(-1, 0)]]:
				var n: Vector2i = s[1]
				if face_visible(n):
					var w := lp(s[0], b1 - 0.14, 5)
					_ci.draw_circle(w, 5.0, c(Color("2d3436")))
					_ci.draw_circle(w, 3.4, c(Color("e74c3c")))
					_ci.draw_circle(w, 1.2, c(Color("2d3436")))
		&"crepes":
			# Crêpe géante pliée sur un mât
			line(g, g + Vector2(0, -16), Color("7f8c8d"), 1.5)
			poly([g + Vector2(-8, -16), g + Vector2(8, -16), g + Vector2(0, -30)], Color("f3c98b"))
			poly([g + Vector2(-8, -16), g + Vector2(0, -16), g + Vector2(-4, -23)], Color("e1a95f"))
			line(g + Vector2(-4, -21), g + Vector2(4, -24), Color("6d4c41"), 1.5)
			line(g + Vector2(-2, -18), g + Vector2(5, -20), Color("6d4c41"), 1.5)
		&"smoothie":
			# Cageot de fruits
			box(a1 - 0.25, b1 + 0.03, a1 + 0.05, b1 + 0.22, 0, 5, Color("c8a27a"), false)
			for k in 4:
				dot(lp(a1 - 0.2 + k * 0.07, b1 + 0.12, 6), 1.8, [Color("f39c12"), Color("f9ca24"), Color("e74c3c"), Color("2ecc71")][k])


## Ce qui dépasse au-dessus de l'auvent (toujours visible)
static func _stall_top(a0: float, b0: float, a1: float, b1: float) -> void:
	match _d.id:
		&"balloons":
			# Grappe de ballons qui flottent au-dessus du stand
			var anchor := lp(a1 - 0.1, (b0 + b1) * 0.5, 34)
			var cols := [Color("e74c3c"), Color("74b9ff"), Color("f9ca24"), Color("2ecc71"), Color("e84393"), Color("a29bfe"), Color("ff7675")]
			var offs := [Vector2(1, -34), Vector2(10, -40), Vector2(19, -35), Vector2(6, -28), Vector2(16, -27), Vector2(-3, -26), Vector2(23, -28)]
			for k in 7:
				var o: Vector2 = offs[k]
				var sway := sin(_t * 1.5 + k) * 1.5
				var bp := anchor + o + Vector2(sway, 0)
				line(anchor, bp + Vector2(0, 5), Color(1, 1, 1, 0.7), 0.6)
				var col: Color = cols[k]
				_ci.draw_circle(bp, 5.0, c(col))
				_ci.draw_circle(bp + Vector2(-1.6, -1.8), 1.4, c(col.lightened(0.5)))
				poly([bp + Vector2(-1, 4.5), bp + Vector2(1, 4.5), bp + Vector2(0, 6)], col.darkened(0.2))
		&"souvenirs":
			# Guirlande de fanions sous l'auvent
			if face_visible(Vector2i(0, 1)):
				var n := 6
				for k in n:
					var x0 := lerpf(a0, a1, float(k) / n)
					var x1 := lerpf(a0, a1, float(k + 1) / n)
					var p0 := lp(x0, b1 + 0.28, 27)
					var p1 := lp(x1, b1 + 0.28, 27)
					poly([p0, p1, (p0 + p1) * 0.5 + Vector2(0, 5)], [Color("e74c3c"), Color("0984e3"), Color("f9ca24")][k % 3])
		&"pizza":
			# Cheminée du four à bois, qui fume
			var ca := a1 - 0.15
			var cb := b0 + 0.15
			box(ca - 0.07, cb - 0.07, ca + 0.07, cb + 0.07, 36, 46, Color("a0522d"))
			for k in 3:
				var ph := fmod(_t * 0.6 + k * 0.33, 1.0)
				dot(lp(ca, cb, 48 + ph * 12) + Vector2(ph * 5, 0), 2.0 + ph * 2.5, Color(0.9, 0.9, 0.9, 0.6 - ph * 0.5))

## Bâtiments "house" : chaque commerce a sa propre identité (par _d.id)
static func _house() -> float:
	plaza()
	match _d.id:
		&"burger": return _burger()
		&"restaurant": return _restaurant()
		&"food_court": return _food_court()
		&"gastro": return _gastro()
		&"lounge": return _lounge()
		&"mega_drinks": return _mega_drinks()
		&"toy_store": return _toy_store()
		&"official_store": return _official_store()
		&"mall": return _mall()
		&"toilets": return _toilets()
		&"restrooms": return _restrooms()
		&"first_aid": return _first_aid()
	return _house_classic()


# --- Outils communs aux bâtiments ---------------------------------------------------

## Murs + soubassement
static func walls(a0: float, b0: float, a1: float, b1: float, h: float, col: Color) -> void:
	box(a0, b0, a1, b1, 0, h, col)
	box(a0 - 0.02, b0 - 0.02, a1 + 0.02, b1 + 0.02, 0, 3, col.darkened(0.35), false)


## Toit plat : acrotère (rebord) et gravier
static func flat_roof(a0: float, b0: float, a1: float, b1: float, h: float, col: Color, rim := 3.0) -> void:
	box(a0, b0, a1, b1, h, h + rim, col)
	var k := 0.07
	poly([lp(a0 + k, b0 + k, h + rim), lp(a1 - k, b0 + k, h + rim), lp(a1 - k, b1 - k, h + rim), lp(a0 + k, b1 - k, h + rim)], Color("a4abb0"))


## Toit monopente, haut côté arrière (b0), bas côté façade (b1)
static func shed_roof(a0: float, b0: float, a1: float, b1: float, h: float, rise: float, wall_col: Color, roof_col: Color) -> void:
	if face_visible(Vector2i(0, -1)):
		face_b(b0, a0, a1, h, h + rise, wall_col.darkened(face_dark(Vector2i(0, -1))))
	for s in [[a0, Vector2i(-1, 0)], [a1, Vector2i(1, 0)]]:
		var n: Vector2i = s[1]
		if face_visible(n):
			var aa: float = s[0]
			poly([lp(aa, b0, h), lp(aa, b1, h), lp(aa, b0, h + rise)], wall_col.darkened(face_dark(n)))
	var o := 0.07
	var roof := [lp(a0 - o, b0 - o, h + rise + 0.6), lp(a1 + o, b0 - o, h + rise + 0.6), lp(a1 + o, b1 + o + 0.05, h - 1.5), lp(a0 - o, b1 + o + 0.05, h - 1.5)]
	poly(roof, roof_col)
	for k in range(1, 3):
		var bb := lerpf(b0 - o, b1 + o + 0.05, k / 3.0)
		var hh := lerpf(h + rise + 0.6, h - 1.5, k / 3.0)
		line(lp(a0 - o, bb, hh), lp(a1 + o, bb, hh), roof_col.darkened(0.2), 1.0)
	outline(roof, roof_col.darkened(0.45), 1.0)


## Porte sur la façade b (centrée en am), avec encadrement et marche
static func door_b(b: float, am: float, w := 0.32, hh := 13.0, col := Color("6d4c41"), glass := false) -> void:
	face_b(b + 0.01, am - w * 0.5 - 0.04, am + w * 0.5 + 0.04, 0, hh + 2, Color("fdfdfd"))
	face_b(b + 0.02, am - w * 0.5, am + w * 0.5, 0, hh, col)
	if glass:
		face_b(b + 0.025, am - w * 0.5 + 0.04, am + w * 0.5 - 0.04, 2, hh - 2, Color("c7ecee"))
	line(lp(am, b + 0.03, 0), lp(am, b + 0.03, hh), col.darkened(0.35), 1.0)
	box(am - w * 0.5 - 0.06, b, am + w * 0.5 + 0.06, b + 0.15, 0, 1.5, Color("bdc3c7"), false)


## Grande vitrine sur la façade b, de a0 à a1, avec montants et reflet
static func shopfront_b(b: float, a0: float, a1: float, h0: float, h1: float, glass := Color("a8e6ef"), mull := 0.35) -> void:
	face_b(b + 0.01, a0 - 0.03, a1 + 0.03, h0 - 1.5, h1 + 1.5, Color("fdfdfd"))
	face_b(b + 0.015, a0, a1, h0, h1, glass)
	poly([lp(a0 + 0.04, b + 0.02, h1 - 1), lp(a0 + 0.16, b + 0.02, h1 - 1), lp(a0 + 0.04, b + 0.02, h0 + 2)], Color(1, 1, 1, 0.3))
	var n := maxi(1, int((a1 - a0) / mull))
	for i in range(1, n):
		var a := lerpf(a0, a1, float(i) / n)
		line(lp(a, b + 0.02, h0), lp(a, b + 0.02, h1), Color("fdfdfd"), 1.0)


## Auvent rayé à festons sur la façade b, accroché à h, qui avance de depth
static func awning_b(b: float, a0: float, a1: float, h: float, depth: float, col: Color, col2 := Color.WHITE, n := 0) -> void:
	if n <= 0:
		n = maxi(2, int((a1 - a0) * 6))
	for i in n:
		var x0 := lerpf(a0, a1, float(i) / n)
		var x1 := lerpf(a0, a1, float(i + 1) / n)
		var cc := col if i % 2 == 0 else col2
		poly([lp(x0, b, h), lp(x1, b, h), lp(x1, b + depth, h - 5), lp(x0, b + depth, h - 5)], cc)
		_ci.draw_circle(lp((x0 + x1) * 0.5, b + depth, h - 5) + Vector2(0, 1), 2.3, c(cc.darkened(0.12)))
	line(lp(a0, b, h), lp(a1, b, h), col.darkened(0.35), 1.0)


## Fenêtres régulières sur les côtés visibles
static func side_windows(a0: float, b0: float, a1: float, b1: float, h0: float, hh := 8.0, glass := Color("74b9ff")) -> void:
	for s in [[a1 + 0.01, Vector2i(1, 0)], [a0 - 0.01, Vector2i(-1, 0)]]:
		var n: Vector2i = s[1]
		if not face_visible(n):
			continue
		var aa: float = s[0]
		for i in int(b1 - b0 + 0.5):
			var wb := b0 + 0.25 + i
			if wb + 0.3 > b1:
				break
			window_a(aa, wb, h0, 0.3, hh, glass)


## Table de terrasse avec chaises et parasol (centre local a, b), posée à h0
static func parasol(a: float, b: float, col: Color, col2 := Color.WHITE, h := 22.0, h0 := 0.0, guest := Color.TRANSPARENT) -> void:
	for s in [-1.0, 1.0]:
		var q := lp(a + s * 0.17, b, h0)
		_ci.draw_rect(Rect2(q + Vector2(-2, -6), Vector2(4, 6)), c(Color("8d6e63")))
	if guest.a > 0:
		person(lp(a - 0.17, b, h0 + 2), guest)
	line(lp(a, b, h0), lp(a, b, h0 + 6), Color("7f8c8d"), 1.5)
	disc(a, b, 0.13, h0 + 7, Color("fdfdfd"))
	line(lp(a, b, h0 + 7), lp(a, b, h0 + h), Color("dfe6e9"), 1.2)
	var apex := lp(a, b, h0 + h + 6)
	for i: int in [4, 5, 6, 7, 0, 1, 2, 3]: # pans arrière d'abord
		var t0 := i * TAU / 8.0
		var e := ellipse(a, b, 0.34, h0 + h - 2, t0, t0 + TAU / 8.0, 1)
		var cc: Color = col if i % 2 == 0 else col2
		poly([apex, e[0], e[1]], cc.darkened(0.3) if i >= 4 else cc.darkened(clampf(cos(t0 + PI / 8) * 0.2, 0.0, 0.2)))


## Jardinière avec un buisson rond
static func planter(a: float, b: float, col := Color("27ae60"), size := 4.5) -> void:
	box(a - 0.08, b - 0.08, a + 0.08, b + 0.08, 0, 5, Color("a0522d"), false)
	dot(lp(a, b, 5 + size), size, col)
	dot(lp(a, b, 6 + size) + Vector2(-size * 0.35, -size * 0.35), size * 0.45, col.lightened(0.25))


## Croix (de pharmacie) sur un plan horizontal à la hauteur h
static func cross_top(a: float, b: float, s: float, h: float, col: Color) -> void:
	var t := s * 0.34
	poly([lp(a - s, b - t, h), lp(a + s, b - t, h), lp(a + s, b + t, h), lp(a - s, b + t, h)], col)
	poly([lp(a - t, b - s, h), lp(a + t, b - s, h), lp(a + t, b + s, h), lp(a - t, b + s, h)], col)


## Croix sur la façade b (s en cases le long de a, hauteur proportionnelle)
static func cross_b(b: float, a: float, h: float, s: float, col: Color) -> void:
	var px := s * 36.0
	face_b(b, a - s, a + s, h - px * 0.34, h + px * 0.34, col)
	face_b(b, a - s * 0.34, a + s * 0.34, h - px, h + px, col)


static func cross_a(a: float, b: float, h: float, s: float, col: Color) -> void:
	var px := s * 36.0
	face_a(a, b - s, b + s, h - px * 0.34, h + px * 0.34, col)
	face_a(a, b - s * 0.34, b + s * 0.34, h - px, h + px, col)


## Enseigne : sur la façade si on la voit, sinon au sommet du toit
static func shop_sign(a: float, b_front: float, h_front: float, b_mid: float, h_top: float, size := 15) -> void:
	if face_visible(Vector2i(0, 1)):
		sign_board(lp(a, b_front, h_front), size)
	else:
		sign_board(lp(a, b_mid, h_top + size * 0.5 + 4), size)


## Pictogramme homme / femme (WC) sur la façade b
static func wc_picto(b: float, a: float, h: float, woman: bool) -> void:
	var q := lp(a, b, h)
	dot(q + Vector2(0, -6), 1.4, Color.WHITE)
	if woman:
		poly([q + Vector2(0, -4.5), q + Vector2(2.5, 0), q + Vector2(-2.5, 0)], Color.WHITE)
	else:
		_ci.draw_rect(Rect2(q + Vector2(-1.5, -4.5), Vector2(3, 4.5)), c(Color.WHITE))


# --- Restauration --------------------------------------------------------------------

static func _burger() -> float:
	var a0 := 0.1
	var b0 := 0.15
	var a1 := _w - 0.1
	var b1 := _dp - 0.22
	var wh := 22.0
	walls(a0, b0, a1, b1, wh, _d.color)
	if face_visible(Vector2i(0, 1)):
		# Damier rouge et blanc en bas de la façade
		for i in 10:
			var aa := a0 + i * (a1 - a0) / 10.0
			if i % 2 == 0:
				face_b(b1 + 0.01, aa, aa + (a1 - a0) / 10.0, 3, 6, Color("fdfdfd"))
		# Comptoir de service, frites et gobelets
		shopfront_b(b1, a0 + 0.15, a0 + 1.1, 8, 17, Color("ffeaa7"), 0.5)
		box(a0 + 0.12, b1, a0 + 1.13, b1 + 0.13, 7, 8.5, Color("ecf0f1"), false)
		for i in 3:
			var q := lp(a0 + 0.35 + i * 0.3, b1 + 0.07, 8.5)
			_ci.draw_rect(Rect2(q + Vector2(-2, -5), Vector2(4, 5)), c(Color("e74c3c") if i != 1 else Color("fdfdfd")))
			for k in 3:
				line(q + Vector2(-1.5 + k * 1.5, -5), q + Vector2(-1.5 + k * 1.5, -8.5), Color("f9ca24"), 1.0)
		door_b(b1, a1 - 0.33, 0.3, 13, _d.color.darkened(0.4), true)
		awning_b(b1, a0 + 0.08, a0 + 1.17, 21, 0.3, _d.accent, Color("fdfdfd"))
	if face_visible(Vector2i(1, 0)):
		window_a(a1 + 0.01, b0 + 0.2, 8, 0.32, 8)
	flat_roof(a0 - 0.04, b0 - 0.04, a1 + 0.04, b1 + 0.04, wh, _d.accent)
	# Burger géant sur deux pieds : c'est l'enseigne
	var ca := _w * 0.5
	var cb := (b0 + b1) * 0.5
	var h := wh + 3.0
	for s in [-0.18, 0.18]:
		line(lp(ca + s, cb, h), lp(ca + s, cb, h + 9), Color("7f8c8d"), 2.0)
	h += 9.0
	var bun := Color("e1a95f")
	cylinder(ca, cb, 0.4, h, h + 4, bun.darkened(0.05))
	cylinder(ca, cb, 0.44, h + 4, h + 8, Color("6d3b1e"))
	disc(ca, cb, 0.46, h + 8.5, Color("f9ca24"))
	for i in 4:
		var t := 0.4 + i * 0.75
		dot(ellipse(ca, cb, 0.43, h + 6.5, t, t, 1)[0], 1.8, Color("f9ca24"))
	for i in 7:
		var t := i * PI / 6.0
		dot(ellipse(ca, cb, 0.45, h + 9, t, t, 1)[0], 2.4, Color("6ab04c"))
	dome(ca, cb, 0.43, h + 10, 9, bun)
	var top := lp(ca, cb, h + 10)
	for q in [Vector2(-7, -7), Vector2(2, -13), Vector2(8, -6), Vector2(-1, -4), Vector2(-4, -12)]:
		dot(top + q, 0.9, Color("fff8e1"))
	return h + 32.0


## Terrasse en bois devant la façade (de b0 à b1) avec tables et parasols
static func _terrace(b0: float, b1: float, cols: Array, n: int) -> void:
	box(0.1, b0, _w - 0.1, b1, 0, 2, Color("c8a27a"), false)
	for k in range(1, 3):
		var bb := lerpf(b0, b1, k / 3.0)
		line(lp(0.1, bb, 2), lp(_w - 0.1, bb, 2), Color("a1887f"), 1.0)
	var items := []
	for i in n:
		var a := lerpf(0.55, _w - 0.55, (i + 0.5) / n) if n > 1 else _w * 0.5
		var q := lw(a, (b0 + b1) * 0.5)
		items.append([q.x + q.y, a, i])
	items.sort_custom(func(x, y): return x[0] < y[0])
	var guests := [Color("74b9ff"), Color("ff7675"), Color("55efc4"), Color("fdcb6e")]
	for it in items:
		var i: int = it[2]
		var a: float = it[1]
		var col: Color = cols[i % cols.size()]
		var g: Color = guests[i % 4] if i % 2 == 0 else Color.TRANSPARENT
		parasol(a, (b0 + b1) * 0.5, col, Color("fdfdfd"), 20.0, 2.0, g)


static func _restaurant() -> float:
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.8
	var wh := 22.0
	var fv := face_visible(Vector2i(0, 1))
	var cols := [_d.color, Color("27ae60")]
	if not fv:
		_terrace(b1 + 0.12, _dp - 0.05, cols, 2)
	walls(a0, b0, a1, b1, wh, Color("fbe0b0"))
	# Colombages
	if fv:
		for k in 5:
			var aa := lerpf(a0, a1, k / 4.0)
			face_b(b1 + 0.005, aa - 0.02, aa + 0.02, 3, wh, Color("6d4c41"))
		face_b(b1 + 0.005, a0, a1, wh - 2, wh, Color("6d4c41"))
	var dm := (a0 + a1) * 0.5
	if fv:
		door_b(b1, dm, 0.32, 14, Color("6d4c41"))
		window_b(b1 + 0.01, a0 + 0.2, 6, 0.36, 9, Color("ffe08a"))
		window_b(b1 + 0.01, a1 - 0.56, 6, 0.36, 9, Color("ffe08a"))
		awning_b(b1, a0 + 0.05, a1 - 0.05, 20, 0.25, _d.color, Color("fdfdfd"))
	side_windows(a0, b0, a1, b1, 7, 8, Color("ffe08a"))
	var roof_h := 14.0
	box(a1 - 0.45, b0 + 0.2, a1 - 0.25, b0 + 0.4, wh, wh + roof_h + 4, Color("8d6e63"))
	gable(a0 - 0.08, b0 - 0.08, a1 + 0.08, b1 + 0.08, wh, wh + roof_h, Color("c0392b"))
	if fv:
		_terrace(b1 + 0.12, _dp - 0.05, cols, 2)
	shop_sign(dm, b1 + 0.05, wh + 8, (b0 + b1) * 0.5, wh + roof_h)
	return wh + roof_h + 12.0


static func _food_court() -> float:
	var a0 := 0.15
	var b0 := 0.15
	var a1 := _w - 0.15
	var b1 := _dp - 0.95
	var wh := 28.0
	var fv := face_visible(Vector2i(0, 1))
	var counters := [Color("e74c3c"), _d.accent, Color("f9ca24")]
	if not fv:
		_terrace(b1 + 0.15, _dp - 0.05, counters, 3)
	walls(a0, b0, a1, b1, wh, _d.color)
	if fv:
		# Trois comptoirs, chacun sa couleur
		var seg := (a1 - a0) / 3.0
		for k in 3:
			var x0 := a0 + k * seg + 0.12
			var x1 := x0 + seg - 0.24
			var col: Color = counters[k]
			shopfront_b(b1, x0, x1, 7, 16, Color("ffeaa7"), 0.4)
			box(x0 - 0.03, b1, x1 + 0.03, b1 + 0.12, 6, 7.5, Color("ecf0f1"), false)
			awning_b(b1, x0 - 0.05, x1 + 0.05, 20, 0.25, col, Color("fdfdfd"), 5)
			face_b(b1 + 0.01, x0 + 0.1, x1 - 0.1, 21.5, 26, col.darkened(0.1))
	side_windows(a0, b0, a1, b1, 9, 9)
	flat_roof(a0 - 0.04, b0 - 0.04, a1 + 0.04, b1 + 0.04, wh, Color("dfe6e9"))
	# Verrière centrale
	var ca := _w * 0.5
	var cb := (b0 + b1) * 0.5
	cylinder(ca, cb, 0.62, wh + 3, wh + 6, Color("b2bec3"))
	dome(ca, cb, 0.58, wh + 6, 10, Color("81ecec"))
	for k in 3:
		var t := PI * (k + 1) / 4.0
		var e := ellipse(ca, cb, 0.58, wh + 6, t, t, 1)[0]
		line(e, lp(ca, cb, wh + 6) + Vector2(0, -RY * 0.58 - 10), Color("fdfdfd"), 1.0)
	if fv:
		_terrace(b1 + 0.15, _dp - 0.05, counters, 3)
	shop_sign(ca, b1 + 0.05, wh + 10, cb, wh + 26)
	return wh + 30.0


static func _gastro() -> float:
	var a0 := 0.15
	var b0 := 0.15
	var a1 := _w - 0.15
	var b1 := _dp - 0.45
	var wh := 26.0
	var dm := (a0 + a1) * 0.5
	var fv := face_visible(Vector2i(0, 1))
	if fv:
		# Tapis rouge jusqu'au chemin
		poly([lp(dm - 0.22, b1, 0.5), lp(dm + 0.22, b1, 0.5), lp(dm + 0.22, _dp, 0.5), lp(dm - 0.22, _dp, 0.5)], Color("c0392b"))
	walls(a0, b0, a1, b1, wh, _d.color)
	var warm := Color("ffd97a")
	if fv:
		door_b(b1, dm, 0.36, 16, Color("4b2c20"), true)
		for aa in [a0 + 0.22, a0 + 0.72, a1 - 0.98, a1 - 0.48]:
			window_b(b1 + 0.01, aa, 6, 0.26, 13, warm)
			poly([lp(aa - 0.03, b1 + 0.012, 20.5), lp(aa + 0.29, b1 + 0.012, 20.5), lp(aa + 0.13, b1 + 0.012, 24)], _d.accent)
		# Marquise dorée sur deux colonnettes
		for s in [-0.36, 0.36]:
			line(lp(dm + s, b1 + 0.3, 0), lp(dm + s, b1 + 0.3, 19), _d.accent, 1.5)
		var mq := [lp(dm - 0.42, b1, 20), lp(dm + 0.42, b1, 20), lp(dm + 0.42, b1 + 0.34, 19), lp(dm - 0.42, b1 + 0.34, 19)]
		poly(mq, _d.accent)
		outline(mq, _d.accent.darkened(0.4), 1.0)
		# Lanternes et topiaires
		for s in [-0.3, 0.3]:
			dot(lp(dm + s, b1 + 0.02, 13), 3.5, Color(warm, 0.35))
			dot(lp(dm + s, b1 + 0.02, 13), 1.5, warm)
		planter(dm - 0.65, b1 + 0.2, Color("1e7048"), 5.0)
		planter(dm + 0.65, b1 + 0.2, Color("1e7048"), 5.0)
	side_windows(a0, b0, a1, b1, 7, 12, warm)
	# Corniche dorée + toit en pavillon d'ardoise
	box(a0 - 0.05, b0 - 0.05, a1 + 0.05, b1 + 0.05, wh, wh + 2.5, _d.accent)
	# Étage mansardé avec lucarnes éclairées, puis toit en pavillon
	var slate := Color("57606f")
	box(a0 + 0.08, b0 + 0.08, a1 - 0.08, b1 - 0.08, wh + 2.5, wh + 14, slate, false)
	if face_visible(Vector2i(0, 1)):
		for k in 3:
			window_b(b1 - 0.07, lerpf(a0 + 0.35, a1 - 0.6, k / 2.0), wh + 5, 0.25, 6, warm)
	for s in [[a1 - 0.07, Vector2i(1, 0)], [a0 + 0.07, Vector2i(-1, 0)]]:
		var n: Vector2i = s[1]
		if face_visible(n):
			window_a(s[0], (b0 + b1) * 0.5 - 0.12, wh + 5, 0.25, 6, warm)
	box(a0 + 0.04, b0 + 0.04, a1 - 0.04, b1 - 0.04, wh + 14, wh + 15.5, _d.accent, false)
	pyramid(a0 + 0.04, b0 + 0.04, a1 - 0.04, b1 - 0.04, wh + 15.5, wh + 30, slate.darkened(0.15))
	var apex := lp(_w * 0.5, (b0 + b1) * 0.5, wh + 30)
	line(apex, apex + Vector2(0, -7), _d.accent, 1.5)
	dot(apex + Vector2(0, -8), 2.0, _d.accent)
	shop_sign(dm, b1 + 0.05, wh + 9, (b0 + b1) * 0.5, wh + 30)
	return wh + 42.0


# --- Boissons ------------------------------------------------------------------------

static func _lounge() -> float:
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.3
	var wh := 26.0
	var dm := (a0 + a1) * 0.5
	var neon := _d.accent
	walls(a0, b0, a1, b1, wh, _d.color)
	if face_visible(Vector2i(0, 1)):
		shopfront_b(b1, a0 + 0.15, dm - 0.3, 5, 18, Color("341f97"), 0.25)
		shopfront_b(b1, dm + 0.3, a1 - 0.15, 5, 18, Color("341f97"), 0.25)
		door_b(b1, dm, 0.34, 15, Color("222f3e"), true)
		line(lp(a0, b1 + 0.02, wh - 2), lp(a1, b1 + 0.02, wh - 2), Color(neon, 0.35), 5.0)
		line(lp(a0, b1 + 0.02, wh - 2), lp(a1, b1 + 0.02, wh - 2), neon.lightened(0.4), 1.5)
		planter(a0 + 0.1, b1 + 0.15, Color("00b894"))
		planter(a1 - 0.1, b1 + 0.15, Color("00b894"))
	for s in [[a1 + 0.02, Vector2i(1, 0)], [a0 - 0.02, Vector2i(-1, 0)]]:
		var n: Vector2i = s[1]
		if face_visible(n):
			var aa: float = s[0]
			face_a(aa, b0 + 0.25, b1 - 0.25, 8, 17, Color("341f97").darkened(0.2))
			line(lp(aa, b0, wh - 2), lp(aa, b1, wh - 2), neon.lightened(0.4), 1.5)
	flat_roof(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, _d.color.darkened(0.35))
	# Terrasse sur le toit
	parasol(a0 + 0.5, b0 + 0.5, neon, Color("fdfdfd"), 16.0, wh + 3)
	# Néon cocktail géant
	var base := lp(dm + 0.3, b1 - 0.15, wh + 3)
	line(base, base + Vector2(0, -6), Color("2d3436"), 2.0)
	var board := Rect2(base + Vector2(-13, -40), Vector2(26, 34))
	_ci.draw_rect(board, c(Color("1e272e")))
	_ci.draw_rect(board, c(neon.darkened(0.3)), false, 1.5)
	var g := base + Vector2(0, -10)
	var glass := PackedVector2Array([g + Vector2(-9, -24), g + Vector2(9, -24), g + Vector2(0, -13), g + Vector2(-9, -24)])
	_ci.draw_polyline(glass, c(Color(neon, 0.3)), 5.0, true)
	_ci.draw_polyline(glass, c(neon.lightened(0.45)), 1.8, true)
	line(g + Vector2(0, -13), g + Vector2(0, -2), neon.lightened(0.45), 1.8)
	line(g + Vector2(-5, -2), g + Vector2(5, -2), neon.lightened(0.45), 1.8)
	line(g + Vector2(3, -21), g + Vector2(9, -29), Color("ff6b81"), 1.5)
	dot(g + Vector2(3, -21), 2.2, Color("ff6b81"))
	shop_sign(a0 + 0.45, b1 + 0.05, wh + 9, (b0 + b1) * 0.5, wh + 8, 13)
	return wh + 46.0


static func _mega_drinks() -> float:
	var a0 := 0.12
	var b0 := 0.15
	var a1 := _w - 0.12
	var b1 := _dp - 0.25
	var wh := 26.0
	walls(a0, b0, a1, b1, wh, _d.color)
	if face_visible(Vector2i(0, 1)):
		# Vague blanche peinte en bas
		var wave := PackedVector2Array()
		for i in 25:
			var aa := lerpf(a0, a1, i / 24.0)
			wave.append(lp(aa, b1 + 0.01, 5 + sin(i * 1.3) * 1.5))
		_ci.draw_polyline(wave, c(Color("fdfdfd")), 1.5, true)
		# Trois guichets avec gobelets sur le comptoir
		var seg := (a1 - a0) / 3.0
		for k in 3:
			var x0 := a0 + k * seg + 0.15
			var x1 := x0 + seg - 0.3
			face_b(b1 + 0.01, x0 - 0.03, x1 + 0.03, 6, 17, Color("fdfdfd"))
			face_b(b1 + 0.015, x0, x1, 7, 16, Color("34495e"))
			box(x0 - 0.04, b1, x1 + 0.04, b1 + 0.12, 6, 7.5, Color("ecf0f1"), false)
			for j in 2:
				var q := lp(x0 + 0.12 + j * 0.25, b1 + 0.06, 7.5)
				_ci.draw_rect(Rect2(q + Vector2(-1.5, -5), Vector2(3, 5)), c([Color("e74c3c"), Color("f9ca24")][j]))
				line(q + Vector2(0.5, -5), q + Vector2(2, -8), Color("fdfdfd"), 1.0)
		awning_b(b1, a0 + 0.05, a1 - 0.05, 24, 0.24, _d.accent, Color("fdfdfd"))
	side_windows(a0, b0, a1, b1, 9, 9)
	flat_roof(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, _d.accent)
	# Gobelet géant avec paille
	var ca := _w * 0.5
	var cb := (b0 + b1) * 0.5
	var h := wh + 3.0
	frustum(ca, cb, 0.3, 0.4, h, h + 28, Color("fdfdfd"), false)
	frustum(ca, cb, 0.336, 0.368, h + 10, h + 19, Color("e74c3c"), false)
	frustum(ca, cb, 0.42, 0.42, h + 28, h + 31, Color("ecf0f1"))
	dome(ca, cb, 0.3, h + 31, 3, Color("ecf0f1"))
	var s0 := lp(ca, cb, h + 34)
	line(s0, s0 + Vector2(7, -18), Color("c0392b"), 3.5)
	line(s0, s0 + Vector2(7, -18), Color("ff7675"), 1.5)
	shop_sign(a0 + 0.35, b1 + 0.05, wh + 9, cb, wh + 4, 13)
	return h + 52.0


# --- Boutiques -----------------------------------------------------------------------

static func _toy_store() -> float:
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.32
	var wh := 22.0
	var dm := (a0 + a1) * 0.5
	walls(a0, b0, a1, b1, wh, _d.color)
	var toys := [Color("e74c3c"), Color("0984e3"), Color("00b894"), Color("fd79a8")]
	if face_visible(Vector2i(0, 1)):
		for side in [[a0 + 0.12, dm - 0.28], [dm + 0.28, a1 - 0.12]]:
			var x0: float = side[0]
			var x1: float = side[1]
			shopfront_b(b1, x0, x1, 5, 16, Color("dff9fb"), 0.6)
			for k in 4:
				var q := lp(lerpf(x0 + 0.08, x1 - 0.08, k / 3.0), b1 + 0.02, 7 + (k % 2) * 4)
				dot(q, 2.2, toys[k])
		door_b(b1, dm, 0.3, 13, _d.accent, true)
		awning_b(b1, a0 + 0.05, a1 - 0.05, 20, 0.24, Color("74b9ff"), Color("fdfdfd"))
		# Cubes de jouet géants à côté de la porte
		box(a1 - 0.38, b1 + 0.05, a1 - 0.14, b1 + 0.27, 0, 8, Color("e74c3c"))
		box(a1 - 0.62, b1 + 0.05, a1 - 0.4, b1 + 0.27, 0, 8, Color("0984e3"))
		box(a1 - 0.5, b1 + 0.07, a1 - 0.28, b1 + 0.25, 8, 16, Color("f9ca24"))
	side_windows(a0, b0, a1, b1, 7, 8, Color("dff9fb"))
	var roof_h := 14.0
	gable(a0 - 0.08, b0 - 0.08, a1 + 0.08, b1 + 0.08, wh, wh + roof_h, _d.accent)
	# Ours en peluche géant assis sur le faîtage
	var at := lp(dm, (b0 + b1) * 0.5, wh + roof_h - 3)
	var br := Color("b9773e")
	dot(at + Vector2(-6, -1), 3.2, br.darkened(0.1))
	dot(at + Vector2(6, -1), 3.2, br.darkened(0.1))
	dot(at + Vector2(0, -8), 7.5, br)
	dot(at + Vector2(0, -7), 4.2, br.lightened(0.35))
	dot(at + Vector2(-8, -10), 2.8, br.darkened(0.15))
	dot(at + Vector2(8, -10), 2.8, br.darkened(0.15))
	dot(at + Vector2(-5, -24), 3.0, br)
	dot(at + Vector2(5, -24), 3.0, br)
	dot(at + Vector2(0, -19), 6.0, br.lightened(0.05))
	dot(at + Vector2(0, -17), 2.6, br.lightened(0.4))
	dot(at + Vector2(0, -17.8), 1.0, Color("2d3436"))
	dot(at + Vector2(-2.3, -21), 0.9, Color("2d3436"))
	dot(at + Vector2(2.3, -21), 0.9, Color("2d3436"))
	poly([at + Vector2(0, -13.5), at + Vector2(-4, -16), at + Vector2(-4, -11)], Color("e74c3c"))
	poly([at + Vector2(0, -13.5), at + Vector2(4, -16), at + Vector2(4, -11)], Color("e74c3c"))
	shop_sign(a0 + 0.4, b1 + 0.05, wh + 8, (b0 + b1) * 0.5, wh + roof_h + 20, 13)
	return wh + roof_h + 30.0


static func _official_store() -> float:
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.3
	var wh := 30.0
	var dm := (a0 + a1) * 0.5
	walls(a0, b0, a1, b1, wh, Color("f5f6fa"))
	if face_visible(Vector2i(0, 1)):
		shopfront_b(b1, a0 + 0.1, a1 - 0.1, 4, 22, Color("c7ecee"), 0.4)
		# Présentoirs et mannequins derrière la vitre
		for k in 5:
			var aa := lerpf(a0 + 0.35, a1 - 0.35, k / 4.0)
			if absf(aa - dm) < 0.3:
				continue
			person(lp(aa, b1 + 0.02, 6), [_d.color, Color("fd79a8"), Color("fdcb6e")][k % 3])
		door_b(b1, dm, 0.5, 16, _d.color, true)
		box(a0 - 0.02, b1, a1 + 0.02, b1 + 0.22, 23, 26, _d.color)
	for s in [[a1 + 0.01, Vector2i(1, 0)], [a0 - 0.01, Vector2i(-1, 0)]]:
		var n: Vector2i = s[1]
		if face_visible(n):
			var aa: float = s[0]
			face_a(aa, b0 + 0.2, b1 - 0.2, 6, 22, Color("c7ecee").darkened(0.15))
	flat_roof(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, _d.color)
	# Mât avec drapeau du parc
	var fa := lp(a1 - 0.25, b0 + 0.25, wh + 3)
	line(fa, fa + Vector2(0, -30), Color("b2bec3"), 1.5)
	poly([fa + Vector2(0, -30), fa + Vector2(13, -28), fa + Vector2(12, -23), fa + Vector2(0, -22)], _d.color)
	star(fa + Vector2(6, -26), 2.5, Color("feca57"))
	# Grande étoile, logo du parc, au-dessus de l'entrée
	var sb := lp(dm, b1 - 0.2, wh + 3)
	line(sb + Vector2(-4, 0), sb + Vector2(-4, -12), Color("7f8c8d"), 2.0)
	line(sb + Vector2(4, 0), sb + Vector2(4, -12), Color("7f8c8d"), 2.0)
	dot(sb + Vector2(0, -27), 16.0, _d.color.darkened(0.2))
	dot(sb + Vector2(0, -27), 14.0, Color("fdfdfd"))
	star(sb + Vector2(0, -27), 13.0, Color("feca57"))
	star(sb + Vector2(0, -27), 7.0, Color("feca57").lightened(0.3))
	return wh + 48.0


static func _mall() -> float:
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.38
	var wh := 42.0
	var dm := (a0 + a1) * 0.5
	var cb := (b0 + b1) * 0.5
	walls(a0, b0, a1, b1, wh, _d.color)
	# Bandeau rose entre les deux étages
	box(a0 - 0.02, b0 - 0.02, a1 + 0.02, b1 + 0.02, 21, 24, _d.accent, false)
	var shops := [Color("e74c3c"), Color("0984e3"), Color("00b894"), Color("f9ca24")]
	if face_visible(Vector2i(0, 1)):
		shopfront_b(b1, a0 + 0.12, a1 - 0.12, 27, 38, Color("a8e6ef"), 0.45)
		var fronts := [[a0 + 0.12, dm - 1.05], [dm - 0.95, dm - 0.55], [dm + 0.55, dm + 0.95], [dm + 1.05, a1 - 0.12]]
		for k in 4:
			var x0: float = fronts[k][0]
			var x1: float = fronts[k][1]
			shopfront_b(b1, x0, x1, 5, 14, Color("dff9fb"), 0.5)
			awning_b(b1, x0 - 0.03, x1 + 0.03, 19, 0.2, shops[k], Color("fdfdfd"), 4)
		# Atrium d'entrée vitré qui avance
		box(dm - 0.45, b1 - 0.05, dm + 0.45, b1 + 0.28, 0, 30, Color("c7ecee"))
		for k in range(1, 4):
			var aa := lerpf(dm - 0.45, dm + 0.45, k / 4.0)
			line(lp(aa, b1 + 0.28, 0), lp(aa, b1 + 0.28, 30), Color("fdfdfd"), 1.0)
		door_b(b1 + 0.28, dm, 0.42, 15, Color("dfe6e9"), true)
		box(dm - 0.5, b1 - 0.08, dm + 0.5, b1 + 0.33, 30, 33, _d.accent)
	for s in [[a1 + 0.01, Vector2i(1, 0)], [a0 - 0.01, Vector2i(-1, 0)]]:
		var n: Vector2i = s[1]
		if face_visible(n):
			var aa: float = s[0]
			face_a(aa, b0 + 0.15, b1 - 0.15, 27, 38, Color("a8e6ef").darkened(0.15))
			face_a(aa, b0 + 0.3, b1 - 0.3, 6, 15, Color("dff9fb").darkened(0.15))
	flat_roof(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, Color("dcdde1"))
	# Climatiseur et verrière pyramidale, de l'arrière vers l'avant
	var ac := Vector2(a1 - 0.5, b0 + 0.45)
	var sky := Vector2(dm - 0.4, cb)
	var k_ac := lw(ac.x, ac.y)
	var k_sky := lw(sky.x, sky.y)
	var ac_first := k_ac.x + k_ac.y < k_sky.x + k_sky.y
	if ac_first:
		box(ac.x - 0.22, ac.y - 0.22, ac.x + 0.22, ac.y + 0.22, wh + 3, wh + 10, Color("b2bec3"))
	box(sky.x - 0.65, sky.y - 0.65, sky.x + 0.65, sky.y + 0.65, wh + 3, wh + 5, _d.accent)
	pyramid(sky.x - 0.6, sky.y - 0.6, sky.x + 0.6, sky.y + 0.6, wh + 5, wh + 20, Color("81ecec"), Color("74b9ff"))
	if not ac_first:
		box(ac.x - 0.22, ac.y - 0.22, ac.x + 0.22, ac.y + 0.22, wh + 3, wh + 10, Color("b2bec3"))
	shop_sign(dm, b1 + 0.3, 38, cb, wh + 20, 16)
	return wh + 30.0


# --- Services ------------------------------------------------------------------------

static func _toilets() -> float:
	var a0 := 0.15
	var b0 := 0.15
	var a1 := 0.85
	var b1 := _dp - 0.25
	var wh := 18.0
	walls(a0, b0, a1, b1, wh, _d.color)
	if face_visible(Vector2i(0, 1)):
		door_b(b1, 0.33, 0.22, 13, Color("0984e3"))
		door_b(b1, 0.67, 0.22, 13, Color("e84393"))
		wc_picto(b1 + 0.03, 0.33, 9, false)
		wc_picto(b1 + 0.03, 0.67, 9, true)
	if face_visible(Vector2i(1, 0)):
		for k in 3:
			line(lp(a1 + 0.01, b0 + 0.2, 14 - k * 2), lp(a1 + 0.01, b0 + 0.45, 14 - k * 2), Color("7f8c8d"), 1.0)
	shed_roof(a0, b0, a1, b1, wh, 7, _d.color, _d.accent)
	cylinder(a0 + 0.2, b0 + 0.2, 0.05, wh + 5, wh + 14, Color("95a5a6"))
	sign_board(lp(0.5, (b0 + b1) * 0.5, wh + 20), 11)
	return wh + 22.0


static func _restrooms() -> float:
	var a0 := 0.12
	var b0 := 0.12
	var a1 := _w - 0.12
	var b1 := _dp - 0.35
	var wh := 22.0
	var dm := (a0 + a1) * 0.5
	walls(a0, b0, a1, b1, wh, _d.color)
	# Bande de carrelage bleu
	box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, 9, 11.5, _d.accent, false)
	if face_visible(Vector2i(0, 1)):
		var doors := [[dm - 0.55, Color("0984e3"), 0], [dm, Color("e84393"), 1], [dm + 0.55, Color("00b894"), 2]]
		for dd in doors:
			var am: float = dd[0]
			var col: Color = dd[1]
			var kind: int = dd[2]
			door_b(b1, am, 0.28, 14, col)
			if kind < 2:
				wc_picto(b1 + 0.03, am, 9, kind == 1)
			else:
				dot(lp(am, b1 + 0.03, 9), 2.5, Color.WHITE)
				dot(lp(am, b1 + 0.03, 9), 1.5, col)
		# Fontaine à eau
		box(a1 - 0.2, b1 + 0.06, a1 - 0.06, b1 + 0.2, 0, 9, Color("b2bec3"))
		dot(lp(a1 - 0.13, b1 + 0.13, 10), 1.5, Color("74b9ff"))
		planter(a0 + 0.12, b1 + 0.15)
	for s in [[a1 + 0.01, Vector2i(1, 0)], [a0 - 0.01, Vector2i(-1, 0)]]:
		var n: Vector2i = s[1]
		if face_visible(n):
			var aa: float = s[0]
			for k in 3:
				var bb := lerpf(b0 + 0.2, b1 - 0.4, k / 2.0)
				face_a(aa, bb, bb + 0.25, 15, 19, Color("dfe6e9").darkened(0.1))
	flat_roof(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, _d.accent)
	# Réservoir d'eau sur pieds
	var ta := a1 - 0.45
	var tb := b0 + 0.45
	for s in [-0.15, 0.15]:
		line(lp(ta + s, tb, wh + 3), lp(ta + s, tb, wh + 8), Color("7f8c8d"), 1.5)
	cylinder(ta, tb, 0.25, wh + 8, wh + 19, Color("dfe6e9"))
	ring(ta, tb, 0.25, wh + 13, _d.accent, 1.5)
	shop_sign(a0 + 0.35, b1 + 0.05, wh + 8, (b0 + b1) * 0.5, wh + 6, 13)
	return wh + 24.0


static func _first_aid() -> float:
	var a0 := 0.1
	var b0 := 0.15
	var a1 := _w - 0.1
	var b1 := _dp - 0.22
	var wh := 22.0
	walls(a0, b0, a1, b1, wh, _d.color)
	box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, 15, 18, _d.accent, false)
	if face_visible(Vector2i(0, 1)):
		window_b(b1 + 0.01, a0 + 0.2, 5, 0.4, 8)
		cross_b(b1 + 0.01, a0 + 0.95, 8.5, 0.17, _d.accent)
		door_b(b1, a1 - 0.42, 0.42, 13, Color("dfe6e9"), true)
	if face_visible(Vector2i(1, 0)):
		cross_a(a1 + 0.01, (b0 + b1) * 0.5, 8.5, 0.15, _d.accent)
	flat_roof(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, Color("ecf0f1"))
	# Grande croix rouge peinte sur le toit (lisible de loin)
	var ca := _w * 0.5
	var cb := (b0 + b1) * 0.5
	disc(ca, cb, 0.4, wh + 3.2, Color("fdfdfd"))
	cross_top(ca, cb, 0.3, wh + 3.4, _d.accent)
	# Gyrophare
	var gp := lp(a1 - 0.2, b1 - 0.15, wh + 3)
	_ci.draw_rect(Rect2(gp + Vector2(-2, -2), Vector2(4, 2)), c(Color("636e72")))
	dot(gp + Vector2(0, -4), 2.5, Color("0984e3"))
	dot(gp + Vector2(-0.7, -4.7), 1.0, Color("dff9fb"))
	return wh + 20.0


static func _house_classic() -> float:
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

## Nombre stable propre à l'emplacement du bâtiment (pour varier le décor)
static func _seed() -> int:
	var gp := _o
	if _ci is Node2D:
		gp += (_ci as Node2D).position
	return absi(int(floorf(gp.x / 32.0)) * 7 + int(floorf(gp.y / 16.0)) * 13)


## Feuillage « cartoon » : contour sombre, masse à l'ombre, masse éclairée, reflets.
## blobs = [[décalage écran, rayon], ...] autour de at. Lumière venant d'en haut à gauche.
static func canopy(at: Vector2, blobs: Array, g: Color) -> void:
	var ol := g.darkened(0.62)
	for bl in blobs:
		dot(at + (bl[0] as Vector2), float(bl[1]) + 1.6, ol)
	for bl in blobs:
		dot(at + (bl[0] as Vector2), float(bl[1]), g.darkened(0.28))
	for bl in blobs:
		var r: float = bl[1]
		dot(at + (bl[0] as Vector2) + Vector2(-r * 0.16, -r * 0.2), r * 0.8, g)
	for bl in blobs:
		var r: float = bl[1]
		if (bl[0] as Vector2).y < -2.0 or (bl[0] as Vector2).x < -2.0:
			dot(at + (bl[0] as Vector2) + Vector2(-r * 0.32, -r * 0.4), r * 0.42, g.lightened(0.22))


## Ombre douce posée au sol (ellipse décalée vers la droite, loin de la lumière)
static func ground_shadow(ca: float, cb: float, r: float, off := Vector2(6, 2), alpha := 0.2) -> void:
	var q := lp(ca, cb, 0) + off
	for k in 3:
		_ci.draw_set_transform(q, 0.0, Vector2(1.0, 0.5))
		_ci.draw_circle(Vector2.ZERO, RX * r * (1.0 - k * 0.2), c(Color(0.05, 0.1, 0.05, alpha * 0.45)))
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Tronc effilé, ombré à droite
static func trunk(base: Vector2, h: float, w: float, col: Color) -> void:
	poly([base + Vector2(-w, 0), base + Vector2(w, 0), base + Vector2(w * 0.55, -h), base + Vector2(-w * 0.55, -h)], col)
	poly([base + Vector2(0, 0), base + Vector2(w, 0), base + Vector2(w * 0.55, -h), base + Vector2(0, -h)], col.darkened(0.3))


static func _tree() -> float:
	var s := _seed()
	match s % 3:
		1: return _tree_pine()
		2: return _tree_birch()
	var k := 0.88 + float(s % 7) * 0.05
	var base := lp(0.5, 0.5, 0)
	ground_shadow(0.5, 0.5, 0.34 * k, Vector2(9, 3))
	trunk(base, 16 * k, 3.2, Color("7a5234"))
	var sway := sin(_t * 0.8 + _o.x * 0.01) * 1.0
	var g := _d.color.lerp(Color("6aa845"), 0.6)
	if s % 5 == 0:
		g = g.lerp(Color("b5b83a"), 0.35) # feuillage plus jaune, pour varier
	var at := base + Vector2(sway, -30 * k)
	canopy(at, [[Vector2(-9, 4) * k, 9.0 * k], [Vector2(9, 4) * k, 9.5 * k], [Vector2(0, 6) * k, 10.0 * k],
		[Vector2(-6, -6) * k, 9.0 * k], [Vector2(6, -5) * k, 9.0 * k], [Vector2(0, -12) * k, 8.0 * k]], g)
	return 50.0 * k


## Sapin : étages de triangles avec contour, côté droit à l'ombre
static func _tree_pine() -> float:
	var k := 0.9 + float(_seed() % 5) * 0.06
	var base := lp(0.5, 0.5, 0)
	ground_shadow(0.5, 0.5, 0.26 * k, Vector2(8, 3))
	trunk(base, 9, 2.5, Color("6b4630"))
	var g := _d.color.lerp(Color("2f6b45"), 0.6)
	var sway := sin(_t * 0.8 + _o.x * 0.01) * 0.8
	var ol := g.darkened(0.6)
	for i in 4:
		var y := (-7.0 - i * 10.0) * k
		var w := (14.0 - i * 3.0) * k
		var tip := base + Vector2(sway * (i + 1) * 0.4, y - 17.0 * k)
		var l0 := base + Vector2(-w, y)
		var r0 := base + Vector2(w, y)
		var m0 := base + Vector2(0, y + 3.0 * k)
		poly([l0 + Vector2(-1.5, 1), m0 + Vector2(0, 1.5), r0 + Vector2(1.5, 1), tip + Vector2(0, -1.8)], ol)
		poly([l0, m0, tip], g.lightened(0.06))
		poly([m0, r0, tip], g.darkened(0.22))
		line(l0.lerp(tip, 0.3) + Vector2(2, 0), m0.lerp(tip, 0.3), g.lightened(0.2), 1.0)
	return 58.0 * k


## Bouleau : tronc blanc tacheté, couronne claire et haute
static func _tree_birch() -> float:
	var k := 0.9 + float(_seed() % 4) * 0.06
	var base := lp(0.5, 0.5, 0)
	ground_shadow(0.5, 0.5, 0.26 * k, Vector2(8, 3))
	trunk(base, 26 * k, 2.4, Color("f1ede4"))
	for i in 4:
		line(base + Vector2(-1.8, (-5 - i * 5.5) * k), base + Vector2(0.6, (-5 - i * 5.5) * k), Color("3b3b3b"), 1.0)
	var sway := sin(_t * 0.8 + _o.x * 0.01) * 1.0
	var g := _d.color.lerp(Color("93c05a"), 0.7)
	var at := base + Vector2(sway, -36 * k)
	canopy(at, [[Vector2(-5, 5) * k, 7.0 * k], [Vector2(5, 5) * k, 7.0 * k], [Vector2(0, -2) * k, 8.0 * k],
		[Vector2(-3, -10) * k, 6.0 * k], [Vector2(3, -12) * k, 5.0 * k]], g)
	return 54.0 * k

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
	ground_shadow(0.5, 0.5, 0.4, Vector2(6, 2), 0.15)
	var g := _d.color.lerp(Color("4f8f3a"), 0.6)
	box(0.12, 0.12, 0.88, 0.88, 0, 6, g.darkened(0.3), false)
	var blobs := []
	for i in 3:
		for j in 3:
			var q := lp(0.22 + i * 0.28, 0.22 + j * 0.28, 9) - lp(0.5, 0.5, 9)
			blobs.append([q, 6.5])
	canopy(lp(0.5, 0.5, 9), blobs, g)
	return 22.0

static func _flowers() -> float:
	box(0.1, 0.1, 0.9, 0.9, 0, 4, Color("bdc3c7"), false)
	poly([lp(0.16, 0.16, 4), lp(0.84, 0.16, 4), lp(0.84, 0.84, 4), lp(0.16, 0.84, 4)], Color("6d4c41"))
	var palettes := [[_d.color, _d.accent, Color.WHITE, Color("a29bfe")], [Color("e74c3c"), Color("f39c12"), Color("fdcb6e"), Color.WHITE], [Color("6c5ce7"), Color("74b9ff"), Color("fd79a8"), Color.WHITE]]
	var cols: Array = palettes[_seed() % 3]
	for i in 10:
		dot(lp(0.22 + fmod(i * 0.53, 0.56), 0.22 + fmod(i * 0.29, 0.56), 5), 2.2, Color("27ae60").darkened(0.1 * (i % 2)))
	for i in 16:
		var a := 0.22 + fmod(i * 0.37, 0.56)
		var b := 0.22 + fmod(i * 0.61, 0.56)
		var at := lp(a, b, 5 + (i % 3) * 1.5)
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



# =====================================================================================
# Zoo
# =====================================================================================

## Ellipse à l'écran (pas en perspective iso) : corps des animaux
static func sell(at: Vector2, rx: float, ry: float, col: Color, rot_a := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := i * TAU / 14.0
		var q := Vector2(cos(a) * rx, sin(a) * ry).rotated(rot_a)
		pts.append(at + q)
	_ci.draw_colored_polygon(pts, c(col))


static func _rocks() -> float:
	disc(0.5, 0.5, 0.42, 0, Color(0, 0, 0, 0.15))
	var base := lp(0.5, 0.5, 0)
	var g := _d.color
	var lumps := [[-9.0, -1.0, 9.0, 11.0], [6.0, 2.0, 8.0, 8.0], [-1.0, 5.0, 6.0, 6.0]]
	for l in lumps:
		var at: Vector2 = base + Vector2(l[0], l[1])
		var w: float = l[2]
		var h: float = l[3]
		poly([at + Vector2(-w, 0), at + Vector2(-w * 0.6, -h * 0.8), at + Vector2(0, -h), at + Vector2(w * 0.3, -h * 0.5), at + Vector2(0, 2)], g)
		poly([at + Vector2(0, -h), at + Vector2(w * 0.7, -h * 0.6), at + Vector2(w, 0), at + Vector2(0, 2), at + Vector2(w * 0.3, -h * 0.5)], g.darkened(0.3))
		line(at + Vector2(-w * 0.6, -h * 0.8), at + Vector2(0, -h), g.lightened(0.25), 1.5)
	return 16.0


static func _enclosure() -> float:
	var W := _d.footprint(_rot)
	var b := _ci as Building
	var habitat: String = b.habitat if b else "prairie"
	var animals: Array = b.animals if b else []
	var hab: Color = Animals.HABITATS.get(habitat, Animals.HABITATS.prairie).color
	# Sol de l'habitat avec quelques touffes
	poly([p(0, 0), p(W.x, 0), p(W.x, W.y), p(0, W.y)], hab)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed()
	for i in int(_w * _dp * 3):
		var q := lp(rng.randf_range(0.2, _w - 0.2), rng.randf_range(0.2, _dp - 0.2), 0)
		line(q, q + Vector2(rng.randf_range(-1.5, 1.5), -3), hab.darkened(0.2), 1.0)
	_zoo_fence(false)
	var has_pool := habitat in ["banquise", "marais"]
	var pool := Vector2(_w * 0.32, _dp * 0.38)
	var pr := minf(_w, _dp) * 0.3
	if has_pool:
		var icy := habitat == "banquise"
		_ci.draw_colored_polygon(ellipse(pool.x, pool.y, pr, 0), c(Color("dfe6e9") if icy else Color("8a7a56")))
		_ci.draw_colored_polygon(ellipse(pool.x, pool.y, pr * 0.85, 0.5), c(Color("74b9ff") if icy else Color("5d8a6e")))
		var sh := sin(_t * 1.5) * 0.08
		line(lp(pool.x - pr * 0.4 + sh, pool.y, 0.6), lp(pool.x + pr * 0.1 + sh, pool.y, 0.6), Color(1, 1, 1, 0.5), 1.2)
		if not icy:
			for k in 3:
				var rq := lp(pool.x + pr * (0.6 - k * 0.5), pool.y - pr * 0.7, 0)
				line(rq, rq + Vector2(-1, -9), Color("6b8e23"), 1.4)
	if habitat in ["rocheux", "banquise"]:
		var ra := _w * 0.72
		var rb := _dp * 0.3
		var rcol := Color("f1f2f6") if habitat == "banquise" else Color("a39e93")
		pyramid(ra - 0.35, rb - 0.3, ra + 0.35, rb + 0.3, 0, 14, rcol)
		pyramid(ra - 0.7, rb + 0.1, ra - 0.15, rb + 0.5, 0, 8, rcol.darkened(0.1))
	if habitat in ["savane", "prairie"]:
		var tq := lp(_w * 0.8, _dp * 0.25, 0)
		line(tq, tq + Vector2(0, -22), Color("6d4c41"), 3.0)
		if habitat == "savane":
			sell(tq + Vector2(0, -24), 15, 4, Color("7a9a3a"))
			sell(tq + Vector2(-3, -27), 10, 3, Color("8bb04a"))
		else:
			_ci.draw_circle(tq + Vector2(0, -26), 9, c(Color("4caf50")))
			_ci.draw_circle(tq + Vector2(-4, -29), 6, c(Color("66bb6a")))
	# Abri au fond
	var sa := 0.2
	var sb := 0.15
	box(sa, sb, sa + 0.7, sb + 0.55, 0, 10, Color("a1784c"))
	gable(sa - 0.05, sb - 0.05, sa + 0.75, sb + 0.6, 10, 16, Color("6d4c41"))
	# Décors propres à chaque espèce présente (3 emplacements)
	var species := []
	for sp in animals:
		if not species.has(sp):
			species.append(sp)
	var slots := [Vector2(_w * 0.74, _dp * 0.74), Vector2(_w * 0.3, _dp * 0.8), Vector2(_w * 0.55, _dp * 0.5)]
	for k in mini(species.size(), slots.size()):
		_species_decor(species[k], slots[k].x, slots[k].y, has_pool, pool, pr)
	# Animaux (8 au plus à l'écran), triés de l'arrière vers l'avant
	var shown := []
	for i in mini(animals.size(), 8):
		var sp: StringName = animals[i]
		var seed_a := float(i) * 2.17 + float(_seed() % 7)
		var speed := 0.15 + 0.05 * (i % 3)
		var phase := _t * speed + seed_a
		var ca := _w * (0.3 + 0.45 * fposmod(seed_a * 0.37, 1.0))
		var cb := _dp * (0.4 + 0.4 * fposmod(seed_a * 0.61, 1.0))
		var a := clampf(ca + cos(phase) * _w * 0.18, 0.35, _w - 0.35)
		var bb := clampf(cb + sin(phase * 0.8) * _dp * 0.15, 0.45, _dp - 0.3)
		var in_water := has_pool and Vector2(a, bb).distance_to(pool) < pr * 0.8
		var pos := lp(a, bb, 0)
		var facing := -1.0 if (lp(a + cos(phase + 0.1) * 0.1, bb, 0) - pos).x < 0 else 1.0
		shown.append([pos, facing, in_water, i, sp])
	shown.sort_custom(func(x, y): return x[0].y < y[0].y)
	for an in shown:
		_animal(an[0], an[4], an[1], an[2], an[3])
	_zoo_fence(true)
	sign_board(lp(_w * 0.5, _dp + 0.05, 12), 14)
	var tall := false
	for sp in animals:
		tall = tall or sp == &"giraffe"
	return 46.0 if tall else 34.0


## Clôture en bois : bords arrière (front = false) ou avant (front = true)
static func _zoo_fence(front: bool) -> void:
	var edges := [[Vector2(0, _dp), Vector2(_w, _dp), Vector2i(0, 1)], [Vector2(_w, 0), Vector2(_w, _dp), Vector2i(1, 0)],
		[Vector2(0, 0), Vector2(0, _dp), Vector2i(-1, 0)], [Vector2(0, 0), Vector2(_w, 0), Vector2i(0, -1)]]
	var wood := Color("8d6e4a")
	for e in edges:
		if face_visible(e[2]) != front:
			continue
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := int(a.distance_to(b) * 3)
		for i in n + 1:
			var q := a.lerp(b, float(i) / n)
			line(lp(q.x, q.y, 0), lp(q.x, q.y, 9), wood.darkened(0.2), 1.5)
		line(lp(a.x, a.y, 8), lp(b.x, b.y, 8), wood, 1.8)
		line(lp(a.x, a.y, 4), lp(b.x, b.y, 4), wood.darkened(0.1), 1.4)


static func _animal(at: Vector2, sp: StringName, f: float, in_water: bool, i: int) -> void:
	var info := Animals.info(sp)
	var col: Color = info.get("color", Color.WHITE)
	var acc: Color = info.get("accent", Color.BLACK)
	var bob := sin(_t * 3.0 + i) * 0.6
	_ci.draw_set_transform(at, 0.0, Vector2(f, 1.0))
	var o := Vector2.ZERO
	if not in_water:
		sell(o + Vector2(0, 1), 7, 2.5, Color(0, 0, 0, 0.18))
	match sp:
		&"rabbit":
			var hop := absf(sin(_t * 5.0 + i * 1.3)) * 3.0
			o.y -= hop
			sell(o + Vector2(0, -4), 4.5, 3.2, col)
			_ci.draw_circle(o + Vector2(4, -6), 2.4, c(col))
			line(o + Vector2(4, -8), o + Vector2(3, -12), col.darkened(0.1), 1.5)
			line(o + Vector2(5, -8), o + Vector2(6, -12), col.darkened(0.1), 1.5)
			_ci.draw_circle(o + Vector2(-4.5, -5), 1.4, c(Color.WHITE))
		&"goat":
			for lx in [-3.0, -1.0, 2.0, 4.0]:
				line(o + Vector2(lx, -4), o + Vector2(lx, 0), acc, 1.2)
			sell(o + Vector2(0, -6), 6, 3.2, col)
			_ci.draw_circle(o + Vector2(6, -9 + bob), 2.6, c(col))
			line(o + Vector2(6, -11 + bob), o + Vector2(4, -14 + bob), acc, 1.2)
			line(o + Vector2(7, -11 + bob), o + Vector2(8, -14 + bob), acc, 1.2)
		&"flamingo":
			line(o, o + Vector2(0, -11), Color("e17055"), 1.2)
			line(o + Vector2(0, -8), o + Vector2(2, -9), Color("e17055"), 1.0)
			sell(o + Vector2(0, -13), 5, 3, col, -0.2)
			var neck := PackedVector2Array([o + Vector2(3, -14), o + Vector2(6, -18), o + Vector2(4, -22), o + Vector2(6, -25 + bob)])
			_ci.draw_polyline(neck, c(col), 1.6)
			_ci.draw_circle(o + Vector2(6.5, -25.5 + bob), 1.6, c(col))
			line(o + Vector2(7.5, -25 + bob), o + Vector2(9, -23.5 + bob), acc, 1.2)
		&"penguin":
			if in_water:
				sell(o + Vector2(0, -1), 4, 1.6, acc)
				_ci.draw_circle(o + Vector2(3, -2), 1.6, c(acc))
			else:
				var w := sin(_t * 6.0 + i) * 0.15
				sell(o + Vector2(0, -6), 3.6, 6, acc, w)
				sell(o + Vector2(0.8, -5.5), 2.4, 4.6, col, w)
				_ci.draw_circle(o + Vector2(0.5, -12), 2.6, c(acc))
				line(o + Vector2(2.5, -12), o + Vector2(4.5, -11.5), Color("f39c12"), 1.5)
		&"zebra":
			for lx in [-5.0, -3.0, 3.0, 5.0]:
				line(o + Vector2(lx, -5), o + Vector2(lx, 0), col, 1.4)
			sell(o + Vector2(0, -8), 8, 4, col)
			for k in 4:
				line(o + Vector2(-5 + k * 3, -11), o + Vector2(-4 + k * 3, -5), acc, 1.3)
			line(o + Vector2(6, -9), o + Vector2(9, -15 + bob), col, 3.0)
			sell(o + Vector2(10, -15 + bob), 3, 2, col, 0.4)
			line(o + Vector2(7, -11), o + Vector2(9, -16 + bob), acc, 1.0)
		&"giraffe":
			for lx in [-4.0, -2.0, 3.0, 5.0]:
				line(o + Vector2(lx, -9), o + Vector2(lx, 0), col.darkened(0.1), 1.6)
			sell(o + Vector2(0, -12), 7, 4, col, -0.15)
			line(o + Vector2(5, -14), o + Vector2(9, -32 + bob), col, 3.0)
			sell(o + Vector2(10, -33 + bob), 3.2, 1.8, col, 0.3)
			for sp_i in 5:
				_ci.draw_circle(o + Vector2(-4 + sp_i * 2.2, -12 + (sp_i % 2) * 1.5), 1.1, c(acc))
			for k in 3:
				_ci.draw_circle(o + Vector2(6 + k * 1.2, -18 - k * 4 + bob * k * 0.3), 0.9, c(acc))
		&"lion":
			for lx in [-5.0, -3.0, 3.0, 5.0]:
				line(o + Vector2(lx, -5), o + Vector2(lx, 0), col.darkened(0.15), 1.8)
			sell(o + Vector2(0, -7), 8, 4, col)
			line(o + Vector2(-8, -7), o + Vector2(-11, -4 + bob), col.darkened(0.1), 1.2)
			_ci.draw_circle(o + Vector2(8, -10), 5.0, c(acc))
			_ci.draw_circle(o + Vector2(9, -10), 3.2, c(col))
			_ci.draw_circle(o + Vector2(11, -10.5), 0.8, c(Color("2d3436")))
		&"polar":
			if in_water:
				sell(o + Vector2(0, -1.5), 7, 2.4, col)
				_ci.draw_circle(o + Vector2(7, -3), 3.0, c(col))
			else:
				for lx in [-6.0, -3.5, 3.5, 6.0]:
					line(o + Vector2(lx, -5), o + Vector2(lx, 0), col.darkened(0.08), 2.6)
				sell(o + Vector2(0, -8), 10, 5, col)
				_ci.draw_circle(o + Vector2(10, -9 + bob), 3.6, c(col))
				_ci.draw_circle(o + Vector2(8.5, -12 + bob), 1.2, c(col.darkened(0.1)))
				_ci.draw_circle(o + Vector2(13, -9 + bob), 0.9, c(acc))
		&"elephant":
			for lx in [-7.0, -4.0, 4.0, 7.0]:
				line(o + Vector2(lx, -6), o + Vector2(lx, 0), col.darkened(0.12), 3.4)
			sell(o + Vector2(0, -11), 11, 7, col)
			_ci.draw_circle(o + Vector2(10, -13), 5.0, c(col))
			sell(o + Vector2(8, -13), 3.4, 5, col.darkened(0.12))
			var trunk := PackedVector2Array([o + Vector2(14, -12), o + Vector2(16, -7), o + Vector2(15 + bob, -3)])
			_ci.draw_polyline(trunk, c(col), 2.4)
			line(o + Vector2(13, -10), o + Vector2(16, -9), acc, 1.2)
		&"hippo":
			if in_water:
				sell(o + Vector2(0, -2), 9, 3, col)
				sell(o + Vector2(9, -3), 4, 2.5, col)
				_ci.draw_circle(o + Vector2(8, -5), 1.0, c(col.darkened(0.2)))
			else:
				for lx in [-6.0, -3.0, 3.0, 6.0]:
					line(o + Vector2(lx, -4), o + Vector2(lx, 0), col.darkened(0.12), 3.0)
				sell(o + Vector2(0, -8), 10, 5.5, col)
				sell(o + Vector2(10, -8 + bob * 0.5), 4.5, 3.5, col)
				sell(o + Vector2(12, -7), 2.5, 1.6, acc)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



## Décor de l'enclos selon l'espèce, autour du point (a, b) de l'enclos
static func _species_decor(sp: StringName, a: float, b: float, has_pool: bool, pool: Vector2, pr: float) -> void:
	var s := minf(1.0, minf(_w, _dp) / 3.0) # plus petit dans les petits enclos
	match sp:
		&"rabbit":
			# Terriers et carottes
			for k in 2:
				var q := lp(a - 0.25 + k * 0.45, b - k * 0.2, 0)
				sell(q, 6 * s, 3 * s, Color("8d6e4a"))
				sell(q + Vector2(0, 0.5), 3 * s, 1.6 * s, Color("3e2723"))
			for k in 3:
				var q := lp(a + 0.1 * k, b + 0.25, 0)
				poly([q + Vector2(-1.5, -1), q + Vector2(1.5, -1), q + Vector2(0, 5)], Color("ff8c1a"))
				line(q + Vector2(0, -1), q + Vector2(-1, -4), Color("4caf50"), 1.2)
		&"goat":
			# Plateforme d'escalade en bois avec rampe
			box(a - 0.35, b - 0.3, a + 0.35, b + 0.3, 0, 12 * s, Color("a1784c"))
			for k in 4:
				line(lp(a - 0.35, b - 0.3 + k * 0.2, 12 * s), lp(a + 0.35, b - 0.3 + k * 0.2, 12 * s), Color("7a5530"), 1.0)
			poly([lp(a + 0.35, b - 0.25, 12 * s), lp(a + 0.35, b + 0.25, 12 * s), lp(a + 0.95, b + 0.25, 0), lp(a + 0.95, b - 0.25, 0)], Color("8d6e4a"))
		&"flamingo":
			# Roseaux et nénuphars
			for k in 6:
				var q := lp(a + (k % 3) * 0.12 - 0.12, b + (k / 3) * 0.12, 0)
				var sway := sin(_t * 1.4 + k) * 1.5
				line(q, q + Vector2(sway, -12 - (k % 2) * 4), Color("6b8e23"), 1.4)
				sell(q + Vector2(sway, -13 - (k % 2) * 4), 1.2, 3, Color("8d6e4a"))
			if has_pool:
				for k in 3:
					var lq := lp(pool.x + cos(k * 2.1) * pr * 0.5, pool.y + sin(k * 2.1) * pr * 0.4, 0.6)
					sell(lq, 4, 2, Color("66bb6a"))
					_ci.draw_circle(lq + Vector2(1, -1), 1.2, c(Color("ff8fab")))
		&"penguin":
			# Igloo et plaques de glace
			var q := lp(a, b, 0)
			_ci.draw_colored_polygon(ellipse(a, b, 0.42 * s, 0, PI, TAU), c(Color("f5f6fa")))
			var dome := PackedVector2Array()
			for i in 13:
				var ang := PI + PI * i / 12.0
				dome.append(q + Vector2(cos(ang) * 15 * s, sin(ang) * 14 * s))
			_ci.draw_colored_polygon(dome, c(Color("f5f6fa")))
			_ci.draw_polyline(dome, c(Color("c8d6e5")), 1.2)
			for i in 3:
				line(q + Vector2(-12 * s, -4 - i * 4 * s), q + Vector2(12 * s, -4 - i * 4 * s), Color("dfe6e9"), 1.0)
			sell(q + Vector2(4 * s, -3 * s), 4 * s, 4 * s, Color("2f3640"))
			for k in 2:
				var f := lp(a - 0.6 + k * 0.3, b + 0.35, 0)
				poly([f + Vector2(-7, 0), f + Vector2(-2, -3), f + Vector2(6, -1), f + Vector2(3, 3)], Color("ffffff"))
		&"zebra":
			# Termitière et hautes herbes
			var q := lp(a, b, 0)
			poly([q + Vector2(-7, 0), q + Vector2(-3, -18), q + Vector2(1, -22), q + Vector2(4, -15), q + Vector2(7, 0)], Color("b07a4a"))
			poly([q + Vector2(1, -22), q + Vector2(4, -15), q + Vector2(7, 0), q + Vector2(1, 1)], Color("8d5e36"))
			for k in 8:
				var g := lp(a - 0.5 + k * 0.13, b + 0.3 + (k % 2) * 0.1, 0)
				line(g, g + Vector2(sin(_t + k) * 1.5, -8), Color("c5b358"), 1.2)
		&"giraffe":
			# Mangeoire haute sur poteau
			var q := lp(a, b, 0)
			line(q, q + Vector2(0, -36), Color("6d4c41"), 3.0)
			poly([q + Vector2(-8, -40), q + Vector2(8, -40), q + Vector2(6, -33), q + Vector2(-6, -33)], Color("8d6e4a"))
			for k in 5:
				line(q + Vector2(-7 + k * 3.5, -40), q + Vector2(-8 + k * 3.5, -45 - (k % 2) * 2), Color("c5b358"), 1.5)
		&"lion":
			# Grand rocher plat où se prélasser + arbre mort
			var q := lp(a, b, 0)
			poly([q + Vector2(-16, 0), q + Vector2(-12, -12), q + Vector2(10, -16), q + Vector2(16, -6), q + Vector2(12, 2)], Color("a1887f"))
			poly([q + Vector2(-12, -12), q + Vector2(10, -16), q + Vector2(14, -14), q + Vector2(-9, -10)], Color("bcaaa4"))
			var tq := lp(a - 0.6, b - 0.4, 0)
			line(tq, tq + Vector2(2, -20), Color("5d4037"), 2.5)
			line(tq + Vector2(1, -12), tq + Vector2(-7, -18), Color("5d4037"), 1.8)
			line(tq + Vector2(2, -17), tq + Vector2(8, -24), Color("5d4037"), 1.6)
		&"polar":
			# Grotte de glace et congères
			var q := lp(a, b, 0)
			poly([q + Vector2(-16, 0), q + Vector2(-10, -18), q + Vector2(6, -22), q + Vector2(16, -2)], Color("dfe9f3"))
			poly([q + Vector2(6, -22), q + Vector2(16, -2), q + Vector2(10, 1)], Color("b8cfe0"))
			sell(q + Vector2(-2, -4), 6, 5, Color("34495e"))
			for k in 2:
				sell(lp(a - 0.7 + k * 0.9, b + 0.4, 0), 8, 3, Color("f5f6fa"))
		&"elephant":
			# Bain de boue, rondins et abreuvoir
			_ci.draw_colored_polygon(ellipse(a, b, 0.5 * s, 0), c(Color("7b5e3b")))
			_ci.draw_colored_polygon(ellipse(a, b, 0.36 * s, 0.3), c(Color("8d6e4a")))
			for k in 2:
				var lq := lp(a - 0.5, b - 0.5 + k * 0.25, 0)
				line(lq, lq + Vector2(18, 9), Color("6d4c41"), 4.0)
				_ci.draw_circle(lq, 2.2, c(Color("a1887f")))
			box(a + 0.5, b - 0.6, a + 0.9, b - 0.4, 0, 5, Color("95a5a6"))
			poly([lp(a + 0.53, b - 0.57, 5), lp(a + 0.87, b - 0.57, 5), lp(a + 0.87, b - 0.43, 5), lp(a + 0.53, b - 0.43, 5)], Color("74b9ff"))
		&"hippo":
			# Berge boueuse et troncs flottants
			_ci.draw_colored_polygon(ellipse(a, b, 0.45 * s, 0), c(Color("6d5a3a")))
			for k in 2:
				var lq := lp(a - 0.3 + k * 0.35, b - 0.2 + k * 0.3, 0.5)
				line(lq, lq + Vector2(14, -4), Color("5d4037"), 3.5)



# --- Décors à thème -------------------------------------------------------------

static func _th_mast() -> float:
	disc(0.5, 0.5, 0.3, 0, Color(0, 0, 0, 0.15))
	var base := lp(0.5, 0.5, 0)
	line(base, base + Vector2(0, -52), _d.color, 3.0)
	line(base + Vector2(-10, -40), base + Vector2(10, -40), _d.color.darkened(0.2), 2.0)
	var wave := sin(_t * 4.0) * 2.0
	poly([base + Vector2(0, -52), base + Vector2(18, -50 + wave), base + Vector2(18, -38 + wave), base + Vector2(0, -40)], _d.accent)
	dot(base + Vector2(9, -46 + wave * 0.5), 2.5, Color.WHITE)
	line(base + Vector2(6, -42 + wave * 0.5), base + Vector2(12, -42 + wave * 0.5), Color.WHITE, 1.2)
	dot(base + Vector2(0, -54), 2.0, Color("f6c90e"))
	return 58.0


static func _th_treasure() -> float:
	box(0.25, 0.3, 0.75, 0.7, 0, 9, _d.color)
	box(0.25, 0.3, 0.75, 0.7, 9, 13, _d.color.lightened(0.15))
	for i in 5:
		dot(lp(0.32 + i * 0.09, 0.5, 14 + (i % 2) * 2), 2.5, _d.accent)
	var sp := lp(0.5, 0.5, 18)
	dot(sp + Vector2(sin(_t * 3.0) * 6.0, -abs(cos(_t * 3.0)) * 5.0), 1.5, Color(1, 1, 0.8, 0.9))
	return 24.0


static func _th_cactus() -> float:
	disc(0.5, 0.5, 0.35, 0, _d.accent)
	var base := lp(0.5, 0.5, 0)
	line(base, base + Vector2(0, -38), _d.color, 7.0)
	dot(base + Vector2(0, -38), 3.5, _d.color)
	line(base + Vector2(0, -18), base + Vector2(-9, -18), _d.color, 5.0)
	line(base + Vector2(-9, -18), base + Vector2(-9, -30), _d.color, 5.0)
	line(base + Vector2(0, -24), base + Vector2(8, -24), _d.color, 5.0)
	line(base + Vector2(8, -24), base + Vector2(8, -33), _d.color, 5.0)
	dot(base + Vector2(0, -42), 2.5, Color("fd79a8"))
	return 46.0


static func _th_wagon() -> float:
	box(0.2, 0.3, _w - 0.2, 0.7, 4, 11, _d.color)
	for a in [0.45, _w - 0.45]:
		for b in [0.25, 0.75]:
			dot(lp(a, b, 4), 5.0, Color("5d4037"))
			dot(lp(a, b, 4), 2.0, Color("d7ccc8"))
	var pts := []
	for i in 9:
		var f := i / 8.0
		pts.append(lp(0.25 + f * (_w - 0.5), 0.5, 11 + sin(f * PI) * 0.0) + Vector2(0, -12 - sin(fmod(f * 4.0, 1.0) * PI) * 4.0))
	pts.append(lp(_w - 0.25, 0.5, 11))
	pts.append(lp(0.25, 0.5, 11))
	poly(pts, _d.accent)
	return 32.0


static func _th_rocket() -> float:
	disc(0.5, 0.5, 0.38, 0, Color("636e72"))
	var base := lp(0.5, 0.5, 2)
	poly([base + Vector2(-6, -6), base + Vector2(6, -6), base + Vector2(6, -44), base + Vector2(-6, -44)], _d.color)
	poly([base + Vector2(-6, -44), base + Vector2(6, -44), base + Vector2(0, -60)], _d.accent)
	poly([base + Vector2(-6, -18), base + Vector2(-13, -4), base + Vector2(-6, -8)], _d.accent)
	poly([base + Vector2(6, -18), base + Vector2(13, -4), base + Vector2(6, -8)], _d.accent)
	dot(base + Vector2(0, -32), 3.5, Color("74b9ff"))
	dot(base + Vector2(0, -32), 2.0, Color("dfe6e9"))
	var fl := 3.0 + sin(_t * 18.0) * 1.5
	dot(base + Vector2(0, -3), fl, Color(1, 0.6, 0.1, 0.8))
	return 64.0


static func _th_planet() -> float:
	box(0.35, 0.35, 0.65, 0.65, 0, 8, Color("2d3436"))
	var base := lp(0.5, 0.5, 8)
	line(base, base + Vector2(0, -12), Color("b2bec3"), 2.0)
	var center := base + Vector2(0, -26)
	dot(center, 11.0, _d.color)
	dot(center + Vector2(-3, -3), 4.0, _d.color.lightened(0.25))
	var a := _t * 0.8
	var ringc := c(_d.accent)
	_ci.draw_set_transform(center, 0.25, Vector2(1.0, 0.32))
	_ci.draw_arc(Vector2.ZERO, 19.0, a, a + TAU, 32, ringc, 2.5)
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return 42.0


static func _th_mushroom() -> float:
	disc(0.5, 0.5, 0.35, 0, Color("6ab04c"))
	cylinder(0.5, 0.5, 0.2, 0, 16, _d.accent)
	var base := lp(0.5, 0.5, 0)
	_ci.draw_rect(Rect2(base + Vector2(-3, -10), Vector2(6, 10)), c(Color("8d6e4a")))
	dot(base + Vector2(5, -12), 2.0, Color("feca57"))
	var top := base + Vector2(0, -22)
	_ci.draw_set_transform(top, 0.0, Vector2(1.0, 0.6))
	_ci.draw_circle(Vector2.ZERO, 17.0, c(_d.color))
	_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s in [[-8.0, -4.0], [6.0, -6.0], [0.0, 1.0], [10.0, 1.0], [-11.0, 2.0]]:
		dot(top + Vector2(s[0], s[1]), 2.2, Color.WHITE)
	return 34.0


static func _th_tower() -> float:
	cylinder(0.5, 0.5, 0.3, 0, 40, _d.color)
	var base := lp(0.5, 0.5, 40)
	poly([base + Vector2(-11, 2), base + Vector2(11, 2), base + Vector2(0, -26)], _d.accent)
	line(base + Vector2(0, -26), base + Vector2(0, -34), Color("2d3436"), 1.2)
	poly([base + Vector2(0, -34), base + Vector2(8, -32 + sin(_t * 5.0)), base + Vector2(0, -30)], Color("fd79a8"))
	var win := lp(0.5, 0.8, 26)
	dot(win, 3.0, Color("ffeaa7"))
	return 76.0
