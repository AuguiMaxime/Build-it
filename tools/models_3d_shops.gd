extends RefCounted
## Modèles 3D low-poly des commerces, stands et services (lot 2).
## Même principe que tools/models_3d.gd : chaque modèle reprend la composition du
## dessin en code (BuildingArt._stall, _burger, _restaurant…), mêmes couleurs.
## La pastille d'icône reste dessinée par le jeu (clé "sign" du manifeste) :
## [a, b, h, taille] sur la façade, et [.., b_toit, h_toit] quand la façade est cachée.

const WHITE := Color("fdfdfd")
const DARK := Color("2d3436")
const STEEL_D := Color("7f8c8d")
const WARM := Color("ffd97a")
const VPX := 39.19
const Decor := preload("res://tools/models_3d_decor.gd")
var _decor = Decor.new()


func spec(d: BuildingData) -> Dictionary:
	var w := float(d.size.x)
	var dp := float(d.size.y)
	match d.art:
		&"stall":
			return {"build": _stall, "tall": 80, "sign": [w * 0.5, 0.35, 53.0, 13]}
		&"bench":
			return {"build": _bench, "tall": 25}
		&"gazebo":
			return {"build": _gazebo, "tall": 60, "rots": [0, 0, 0, 0]}
		&"bin":
			return {"build": _bin, "tall": 25, "rots": [0, 0, 0, 0]}
		&"house":
			match d.id:
				&"burger":
					return {"build": _burger, "tall": 85}
				&"restaurant":
					var b1 := dp - 0.8
					return {"build": _restaurant, "tall": 60, "sign": [(w) * 0.5, b1 + 0.05, 30.0, 15, (0.12 + b1) * 0.5, 22.0 + 14.0 + 11.5]}
				&"food_court":
					var b1 := dp - 0.95
					return {"build": _food_court, "tall": 70, "sign": [w * 0.5, b1 + 0.05, 38.0, 15, (0.15 + b1) * 0.5, 28.0 + 26.0 + 11.5]}
				&"gastro":
					var b1 := dp - 0.45
					return {"build": _gastro, "tall": 80, "sign": [w * 0.5, b1 + 0.05, 35.0, 15, (0.15 + b1) * 0.5, 26.0 + 30.0 + 11.5]}
				&"lounge":
					var b1 := dp - 0.3
					return {"build": _lounge, "tall": 85, "sign": [0.12 + 0.45, b1 + 0.05, 35.0, 13, (0.12 + b1) * 0.5, 26.0 + 8.0 + 10.5]}
				&"mega_drinks":
					var b1 := dp - 0.25
					return {"build": _mega_drinks, "tall": 95, "sign": [0.12 + 0.35, b1 + 0.05, 35.0, 13, (0.15 + b1) * 0.5, 26.0 + 4.0 + 10.5]}
				&"toy_store":
					var b1 := dp - 0.32
					return {"build": _toy_store, "tall": 80, "sign": [0.12 + 0.4, b1 + 0.05, 30.0, 13, (0.12 + b1) * 0.5, 22.0 + 14.0 + 20.0 + 10.5]}
				&"official_store":
					return {"build": _official_store, "tall": 90}
				&"mall":
					var b1 := dp - 0.38
					return {"build": _mall, "tall": 90, "sign": [w * 0.5, b1 + 0.3, 38.0, 16, (0.12 + b1) * 0.5, 42.0 + 20.0 + 12.0]}
				&"toilets":
					var b1 := dp - 0.25
					return {"build": _toilets, "tall": 50, "sign": [0.5, (0.15 + b1) * 0.5, 18.0 + 20.0, 11]}
				&"restrooms":
					var b1 := dp - 0.35
					return {"build": _restrooms, "tall": 55, "sign": [0.12 + 0.35, b1 + 0.05, 30.0, 13, (0.12 + b1) * 0.5, 22.0 + 6.0 + 10.5]}
				&"first_aid":
					return {"build": _first_aid, "tall": 45}
	return _decor.spec(d)


# =====================================================================================
# Outils communs
# =====================================================================================

## Polygone plan (éventail) en coordonnées locales Vector3(a, h_px, b)
func poly3(k, pts: Array, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, pts.size() - 1):
		for p: Vector3 in [pts[0], pts[i], pts[i + 1]]:
			st.add_vertex(k.L(p.x, p.z, p.y))
	return k.add(st.commit(), col, Vector3.ZERO)


## Étoile verticale tournée vers +b (rayon en cases)
func star_b(k, a: float, b: float, h: float, r: float, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector3 = k.L(a, b, h)
	var pts: Array[Vector3] = []
	for i in 10:
		var ang := PI * 0.5 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector3(cos(ang) * rr, sin(ang) * rr, 0))
	for i in 10:
		for p in [c, pts[i], pts[(i + 1) % 10]]:
			st.add_vertex(p)
	k.add(st.commit(), col, Vector3.ZERO)


## Murs + soubassement
func walls(k, a0: float, b0: float, a1: float, b1: float, h: float, col: Color) -> void:
	k.box(a0, b0, a1, b1, 0, h, col)
	k.box(a0 - 0.02, b0 - 0.02, a1 + 0.02, b1 + 0.02, 0, 3, col.darkened(0.35))


## Toit plat : dalle, acrotère sur le pourtour, gravier au milieu
func flat_roof(k, a0: float, b0: float, a1: float, b1: float, h: float, col: Color, rim := 3.0) -> void:
	var e := 0.07
	k.box(a0, b0, a1, b1, h, h + 1, col)
	k.box(a0, b0, a1, b0 + e, h, h + rim, col)
	k.box(a0, b1 - e, a1, b1, h, h + rim, col)
	k.box(a0, b0, a0 + e, b1, h, h + rim, col)
	k.box(a1 - e, b0, a1, b1, h, h + rim, col)
	k.box(a0 + e, b0 + e, a1 - e, b1 - e, h + 1, h + 1.6, Color("a4abb0"))


## Porte centrée en am sur la façade b, avec encadrement, marche, vitre optionnelle
func door(k, b: float, am: float, ww := 0.32, hh := 13.0, col := Color("6d4c41"), glass := false) -> void:
	k.box(am - ww * 0.5 - 0.04, b - 0.005, am + ww * 0.5 + 0.04, b + 0.015, 0, hh + 2, WHITE)
	k.box(am - ww * 0.5, b, am + ww * 0.5, b + 0.025, 0, hh, col)
	if glass:
		k.box(am - ww * 0.5 + 0.04, b, am + ww * 0.5 - 0.04, b + 0.03, 2, hh - 2, Color("c7ecee"))
	k.box(am - 0.006, b, am + 0.006, b + 0.032, 0, hh, col.darkened(0.35))
	k.box(am - ww * 0.5 - 0.06, b, am + ww * 0.5 + 0.06, b + 0.15, 0, 1.5, Color("bdc3c7"))


## Grande vitrine sur la façade b
func shopfront(k, b: float, a0: float, a1: float, h0: float, h1: float, glass := Color("a8e6ef"), mull := 0.35) -> void:
	k.box(a0 - 0.03, b - 0.005, a1 + 0.03, b + 0.015, h0 - 1.5, h1 + 1.5, WHITE)
	k.box(a0, b, a1, b + 0.022, h0, h1, glass)
	var n := maxi(1, int((a1 - a0) / mull))
	for i in range(1, n):
		var a := lerpf(a0, a1, float(i) / n)
		k.box(a - 0.008, b, a + 0.008, b + 0.028, h0, h1, WHITE)


## Fenêtres régulières sur les deux pignons (faces a)
func side_windows(k, a0: float, b0: float, a1: float, b1: float, h0: float, hh := 8.0, glass := Color("74b9ff")) -> void:
	for i in int(b1 - b0 + 0.5):
		var wb := b0 + 0.25 + i
		if wb + 0.3 > b1:
			break
		k.window_a(a1, wb, h0, 0.3, hh, glass)
		k.window_a(a0 - 0.03, wb, h0, 0.3, hh, glass)


## Jardinière avec un buisson rond
func planter(k, a: float, b: float, col := Color("27ae60"), size := 4.5) -> void:
	k.box(a - 0.08, b - 0.08, a + 0.08, b + 0.08, 0, 5, Color("a0522d"))
	k.ball(a, b, 5 + size * 0.9, size / 45.0 * 1.1, col, 8)


## Table de terrasse, deux chaises, parasol à pans ; client optionnel
func parasol(k, a: float, b: float, col: Color, col2 := WHITE, h := 22.0, h0 := 0.0, guest := Color.TRANSPARENT) -> void:
	for s in [-1.0, 1.0]:
		k.box(a + s * 0.17 - 0.05, b - 0.05, a + s * 0.17 + 0.05, b + 0.05, h0, h0 + 4, Color("8d6e63"))
		k.box(a + s * 0.17 + s * 0.04 - 0.012, b - 0.05, a + s * 0.17 + s * 0.04 + 0.012, b + 0.05, h0 + 4, h0 + 8, Color("8d6e63"))
	if guest.a > 0:
		k.person(a - 0.17, b, h0 + 4, guest)
	k.cyl(a, b, 0.025, h0, h0 + 6, STEEL_D, 6)
	k.cyl(a, b, 0.13, h0 + 6, h0 + 7, WHITE, 12)
	k.cyl(a, b, 0.012, h0 + 7, h0 + h, Color("dfe6e9"), 6)
	k.cone(a, b, 0.36, 0.01, h0 + h - 2, h0 + h + 6, [col, col2], 8)


## Terrasse en bois devant la façade avec tables et parasols
func terrace(k, b0: float, b1: float, cols: Array, n: int) -> void:
	var w: float = k.w
	k.box(0.1, b0, w - 0.1, b1, 0, 2, Color("c8a27a"))
	for j in range(1, 3):
		var bb := lerpf(b0, b1, j / 3.0)
		k.box(0.1, bb - 0.006, w - 0.1, bb + 0.006, 2, 2.2, Color("a1887f"))
	var guests := [Color("74b9ff"), Color("ff7675"), Color("55efc4"), Color("fdcb6e")]
	for i in n:
		var a := lerpf(0.55, w - 0.55, (i + 0.5) / n) if n > 1 else w * 0.5
		var g: Color = guests[i % 4] if i % 2 == 0 else Color.TRANSPARENT
		parasol(k, a, (b0 + b1) * 0.5, cols[i % cols.size()], WHITE, 20.0, 2.0, g)


## Dôme aplati (demi-sphère écrasée) de hauteur hh px
func dome(k, a: float, b: float, r: float, h: float, hh: float, col: Color) -> void:
	var m: MeshInstance3D = k.ball(a, b, h, r, col, 14)
	m.scale = Vector3(1, (hh / VPX) / r, 1)


## Croix sur la façade b (s en cases le long de a)
func cross_b(k, b: float, a: float, h: float, s: float, col: Color) -> void:
	var px := s * 36.0
	k.box(a - s, b, a + s, b + 0.02, h - px * 0.34, h + px * 0.34, col)
	k.box(a - s * 0.34, b, a + s * 0.34, b + 0.02, h - px, h + px, col)


func cross_a(k, a: float, b: float, h: float, s: float, col: Color) -> void:
	var px := s * 36.0
	k.box(a, b - s, a + 0.02, b + s, h - px * 0.34, h + px * 0.34, col)
	k.box(a, b - s * 0.34, a + 0.02, b + s * 0.34, h - px, h + px, col)


## Pictogramme WC sur une porte
func wc_picto(k, b: float, a: float, h: float, woman: bool) -> void:
	k.ball(a, b + 0.02, h + 6, 0.03, Color.WHITE, 6)
	if woman:
		k.frustum(a, b + 0.02, 0.06, 0.01, h, h + 4.5, Color.WHITE, 3).scale.z = 0.25
	else:
		k.box(a - 0.035, b + 0.015, a + 0.035, b + 0.03, h, h + 4.5, Color.WHITE)


# =====================================================================================
# Stands (1 case, ou 2 pour le bar à smoothies)
# =====================================================================================

func _stall(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.15
	var b0 := 0.15
	var a1 := w - 0.15
	var b1 := dp - 0.2
	# Caisson du comptoir, panneau rayé en façade, plan de travail blanc
	k.box(a0, b0, a1, b1, 0, 14, d.color.lightened(0.2))
	for i in int((a1 - a0) / 0.1):
		var aa := a0 + i * 0.1
		k.box(aa, b1, aa + 0.05, b1 + 0.01, 1, 12, d.color.darkened(0.15))
	k.box(a0 - 0.02, b1 - 0.12, a1 + 0.02, b1 + 0.04, 13, 15, Color("ecf0f1"))
	_stall_goods(k, a0, a1, b1 - 0.04, 15.0)
	# Ardoise du menu sur le côté
	k.box(a1, b0 + 0.2, a1 + 0.015, b0 + 0.55, 4, 12, DARK)
	for j in 3:
		k.box(a1 + 0.012, b0 + 0.25, a1 + 0.02, b0 + 0.5, 9.6 - j * 2, 10.4 - j * 2, Color.WHITE)
	# Poteaux
	for a in [a0 + 0.04, a1 - 0.04]:
		k.cyl(a, b1 + 0.15, 0.018, 0, 32, Color("dfe6e9"), 6)
	# Auvent rayé à festons, haut à l'arrière (37) et bas à l'avant (29)
	var stripe := d.accent if d.accent.get_luminance() < 0.85 else d.color
	var depth := b1 + 0.3 - b0
	var drop := 8.0 / VPX
	var g: Node3D = k.group(a0 - 0.05, b0, 37)
	g.rotation.x = atan2(drop, depth)
	var slope := sqrt(depth * depth + drop * drop)
	var n := int(w * 5)
	var sw := (a1 - a0 + 0.1) / n
	for i in n:
		var col := stripe if i % 2 == 0 else Color.WHITE
		k.box(i * sw, 0, (i + 1) * sw, slope, -0.7, 0.7, col, g)
		var tab: MeshInstance3D = k.cyl(i * sw + sw * 0.5, slope, sw * 0.48, -3.5, -0.4, col.darkened(0.1), 8, g)
		tab.scale.z = 0.12
	# Vendeur derrière le comptoir et guirlande d'ampoules sous l'auvent
	k.person(w * 0.5 - 0.12, b1 - 0.18, 11, d.accent if d.accent.get_luminance() < 0.85 else d.color.darkened(0.2))
	k.box(w * 0.5 - 0.17, b1 - 0.24, w * 0.5 - 0.07, b1 - 0.12, 19.5, 21, WHITE)
	k.bulbs(Vector3(a0, 28.5, b1 + 0.32), Vector3(a1, 28.5, b1 + 0.32), int(w * 5), 2.0)
	# Enseigne sur mât (la pastille est dessinée par le jeu)
	k.cyl(w * 0.5, b0 + 0.2, 0.02, 37, 45, STEEL_D, 6)
	_stall_extra(k, a0, b0, a1, b1)
	_stall_top(k, a0, b0, a1, b1)


## Produits posés sur le comptoir
func _stall_goods(k, a0: float, a1: float, b: float, h: float) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var count := int(w * 3)
	for i in count:
		var a := lerpf(a0 + 0.1, a1 - 0.1, (i + 0.5) / count)
		match d.id:
			&"hotdog":
				if i == 1:
					k.cyl(a - 0.04, b, 0.025, h, h + 6, Color("e74c3c"), 8)
					k.cyl(a + 0.04, b, 0.025, h, h + 6, Color("f9ca24"), 8)
				else:
					k.box(a - 0.09, b - 0.04, a + 0.09, b + 0.04, h, h + 2.5, Color("e1a95f"))
					k.box(a - 0.11, b - 0.02, a + 0.11, b + 0.02, h + 2, h + 3.8, Color("b33939"))
					k.box(a - 0.07, b - 0.008, a + 0.07, b + 0.008, h + 3.8, h + 4.2, Color("f9ca24"))
			&"pizza":
				if i == 1:
					for j in 3:
						k.box(a - 0.1, b - 0.1, a + 0.1, b + 0.1, h + j * 2.2, h + j * 2.2 + 2, WHITE.darkened(j * 0.06))
				else:
					k.cyl(a, b, 0.12, h, h + 0.8, Color("e1a95f"), 14)
					k.cyl(a, b, 0.095, h + 0.8, h + 1.1, Color("d35400"), 14)
					for j in 3:
						k.ball(a - 0.05 + j * 0.05, b + (j % 2) * 0.03 - 0.015, h + 1.2, 0.018, Color("f9ca24") if j != 1 else Color("8e2c1f"), 5)
			&"icecream":
				var scoop: Color = [Color("ff9ff3"), WHITE, Color("8d6e63"), Color("55efc4")][i % 4]
				k.frustum(a, b, 0.005, 0.04, h, h + 4.5, Color("e1a95f"), 8)
				k.ball(a, b, h + 6, 0.055, scoop, 8)
			&"crepes":
				if i % 2 == 0:
					k.cyl(a, b, 0.12, h, h + 0.6, Color("f3c98b"), 14)
					k.ball(a + 0.03, b, h + 0.8, 0.025, Color("6d4c41"), 5)
				else:
					k.cyl(a, b, 0.05, h, h + 6, Color("5d4037"), 8)
					k.cyl(a, b, 0.052, h + 6, h + 7.5, WHITE, 8)
			&"drinks":
				for j in 2:
					var bc: Color = [Color("e74c3c"), Color("f39c12"), Color("27ae60")][(i + j) % 3]
					k.cyl(a - 0.05 + j * 0.09, b, 0.025, h, h + 6, bc, 8)
					k.cyl(a - 0.05 + j * 0.09, b, 0.012, h + 6, h + 8, bc.darkened(0.3), 6)
			&"coffee":
				if i == 0:
					k.box(a - 0.08, b - 0.07, a + 0.08, b + 0.05, h, h + 9, Color("636e72"))
					k.ball(a + 0.05, b + 0.05, h + 7.5, 0.016, Color("e74c3c"), 5)
				else:
					k.cyl(a, b, 0.04, h, h + 4, WHITE, 10)
					k.cyl(a, b, 0.034, h + 4, h + 4.3, Color("6d4c41"), 10)
			&"smoothie":
				var fruit: Color = [Color("e84393"), Color("f39c12"), Color("2ecc71")][i % 3]
				if i % 2 == 0:
					k.cyl(a, b, 0.05, h, h + 2, DARK, 10)
					k.cyl(a, b, 0.04, h + 2, h + 5, fruit, 10)
					k.cyl(a, b, 0.04, h + 5, h + 9, Color("dff9fb"), 10)
				else:
					k.ball(a - 0.04, b, h + 1.8, 0.04, fruit, 6)
					k.ball(a + 0.035, b, h + 1.8, 0.04, Color("f9ca24"), 6)
					k.ball(a, b - 0.02, h + 4, 0.04, Color("e74c3c"), 6)
			&"balloons":
				k.cyl(a, b, 0.045, h, h + 8, Color("95a5a6"), 10)
				k.ball(a, b, h + 8, 0.025, STEEL_D, 6)
			&"souvenirs":
				var sc: Color = [d.color, Color("0984e3"), Color("f9ca24")][i % 3]
				if i % 2 == 0:
					k.ball(a, b, h + 3, 0.065, Color("b9773e"), 8)
					k.ball(a, b, h + 7.5, 0.05, Color("b9773e"), 8)
					k.ball(a - 0.04, b, h + 9.5, 0.022, Color("b9773e"), 5)
					k.ball(a + 0.04, b, h + 9.5, 0.022, Color("b9773e"), 5)
				else:
					k.cyl(a, b, 0.05, h, h + 5, sc, 10)
			&"candy":
				if i == 1:
					k.cyl(a, b, 0.008, h, h + 6, WHITE, 5)
					k.ball(a, b, h + 9, 0.08, Color("ffcce7"), 8)
					k.ball(a - 0.04, b + 0.02, h + 7.5, 0.055, Color("ff9ff3"), 8)
				else:
					k.cyl(a, b, 0.06, h, h + 8, Color("dff9fb"), 10)
					for j in 4:
						k.ball(a - 0.025 + (j % 2) * 0.05, b + 0.05, h + 2 + (j >> 1) * 3, 0.022, [Color("e74c3c"), Color("f9ca24"), Color("0984e3"), Color("2ecc71")][(j + i) % 4], 5)
			&"photo":
				k.box(a - 0.06, b - 0.01, a + 0.06, b + 0.01, h, h + 6, WHITE)
				k.box(a - 0.048, b + 0.008, a + 0.048, b + 0.014, h + 2.6, h + 5.2, Color("74b9ff"))
				k.box(a - 0.048, b + 0.008, a + 0.048, b + 0.014, h + 1.2, h + 2.6, Color("6ab04c"))
			_:
				k.ball(a, b, h + 2, 0.045, [d.accent, Color("fdcb6e"), Color("ff7675")][i % 3], 8)


## Élément signature posé au sol devant le stand (coin avant droit)
func _stall_extra(k, a0: float, b0: float, a1: float, b1: float) -> void:
	var d: BuildingData = k.d
	var ga := a1 + 0.05
	var gb := b1 + 0.12
	match d.id:
		&"icecream":
			k.cyl(ga, gb, 0.09, 0, 3, Color("b2bec3"), 10)
			k.frustum(ga, gb, 0.01, 0.14, 3, 18, Color("e1a95f"), 10)
			k.ball(ga, gb, 21, 0.14, d.accent, 10)
			k.ball(ga, gb, 27, 0.11, WHITE, 10)
			k.ball(ga + 0.02, gb + 0.02, 32, 0.035, Color("e74c3c"), 6)
		&"candy":
			k.cyl(ga, gb, 0.02, 0, 27, WHITE, 6)
			# Disque de la sucette, vu de face, avec cercles concentriques
			var g: Node3D = k.group(ga, gb, 32)
			g.rotation.x = PI * 0.5
			k.cyl(0, 0, 0.17, -1.0, 1.0, d.color, 16, g)
			for r in [0.13, 0.08, 0.035]:
				var col := WHITE if r != 0.08 else d.color.lightened(0.25)
				k.cyl(0, 0, r, -1.0 - (0.2 - r) * 10.0, 1.0 + (0.2 - r) * 10.0, col, 14, g)
		&"photo":
			var top := 16.0
			for s in [Vector2(-0.08, 0.05), Vector2(0.08, 0.05), Vector2(0, -0.08)]:
				k.beam(Vector3(ga, top, gb), Vector3(ga + s.x, 0, gb + s.y), 0.012, DARK, null, true)
			k.box(ga - 0.1, gb - 0.06, ga + 0.1, gb + 0.06, top, top + 6, DARK)
			k.box(ga - 0.07, gb - 0.04, ga + 0.01, gb + 0.04, top + 6, top + 8, DARK)
			var lens: MeshInstance3D = k.cyl(ga + 0.02, gb + 0.07, 0.045, top + 1, top + 5, Color("636e72"), 10)
			lens.rotation.x = PI * 0.5
			k.ball(ga + 0.02, gb + 0.1, top + 3, 0.025, Color("74b9ff"), 6)
		&"coffee":
			var easel: MeshInstance3D = k.box(ga - 0.08, gb - 0.015, ga + 0.08, gb + 0.015, 0, 12, Color("6d4c41"))
			easel.rotation.x = -0.15
			var slate: MeshInstance3D = k.box(ga - 0.065, gb + 0.012, ga + 0.065, gb + 0.022, 1, 11, DARK)
			slate.rotation.x = -0.15
			for j in 3:
				var line: MeshInstance3D = k.box(ga - 0.04, gb + 0.02, ga + 0.04, gb + 0.026, 8.6 - j * 2.5, 9.2 - j * 2.5, WHITE)
				line.rotation.x = -0.15
		&"drinks":
			k.cyl(ga, gb, 0.13, 0, 8, Color("0984e3"), 12)
			k.cyl(ga, gb, 0.1, 8, 8.4, Color("dff9fb"), 12)
			for j in 3:
				k.cyl(ga - 0.05 + j * 0.05, gb, 0.017, 8, 12, [Color("e74c3c"), Color("f39c12"), Color("27ae60")][j], 6)
		&"hotdog":
			for side in [a1 + 0.015, a0 - 0.015]:
				var wh: MeshInstance3D = k.cyl(side, b1 - 0.14, 0.11, -1, 1, DARK, 14)
				wh.rotation.z = PI * 0.5
				wh.position.y = 5.0 / VPX
				wh.scale = Vector3(1, 1.5, 1)
				var hub: MeshInstance3D = k.cyl(side, b1 - 0.14, 0.075, -1.4, 1.4, Color("e74c3c"), 12)
				hub.rotation.z = PI * 0.5
				hub.position.y = 5.0 / VPX
		&"crepes":
			k.cyl(ga, gb, 0.02, 0, 16, STEEL_D, 6)
			var crepe: MeshInstance3D = k.box(ga - 0.12, gb - 0.01, ga + 0.12, gb + 0.01, 13, 13 + 0.24 * VPX, Color("f3c98b"))
			crepe.rotation.z = PI * 0.25
			crepe.position.y = 22.0 / VPX
			var fold: MeshInstance3D = k.box(ga - 0.085, gb + 0.01, ga + 0.085, gb + 0.02, 0, 0.17 * VPX, Color("e1a95f"))
			fold.rotation.z = PI * 0.25
			fold.position = k.L(ga - 0.06, gb + 0.015, 19)
			for j in 2:
				var choc: MeshInstance3D = k.box(ga - 0.09, gb + 0.012, ga + 0.09, gb + 0.022, 0, 1.3, Color("6d4c41"))
				choc.rotation.z = 0.35
				choc.position = k.L(ga + 0.02, gb + 0.017, 22 + j * 3)
		&"smoothie":
			k.box(a1 - 0.25, b1 + 0.03, a1 + 0.05, b1 + 0.22, 0, 5, Color("c8a27a"))
			for j in 4:
				k.ball(a1 - 0.2 + j * 0.07, b1 + 0.12, 6, 0.035, [Color("f39c12"), Color("f9ca24"), Color("e74c3c"), Color("2ecc71")][j], 6)


## Ce qui dépasse au-dessus de l'auvent
func _stall_top(k, a0: float, b0: float, a1: float, b1: float) -> void:
	var d: BuildingData = k.d
	match d.id:
		&"balloons":
			var anchor := Vector3(a1 - 0.1, 34, (b0 + b1) * 0.5)
			var cols := [Color("e74c3c"), Color("74b9ff"), Color("f9ca24"), Color("2ecc71"), Color("e84393"), Color("a29bfe"), Color("ff7675")]
			for i in 7:
				var ang := i * 0.9
				var r := 0.1 + (i % 3) * 0.06
				var p := Vector3(anchor.x + cos(ang) * r - 0.05, 34 + 22 + (i % 3) * 7.0, anchor.z + sin(ang) * r)
				k.beam(anchor, p - Vector3(0, 4, 0), 0.006, Color(1, 1, 1), null, true)
				var bl: MeshInstance3D = k.ball(p.x, p.z, p.y, 0.1, cols[i], 10)
				bl.scale = Vector3(1, 1.15, 1)
		&"souvenirs":
			for j in 6:
				var a := lerpf(a0, a1, (j + 0.5) / 6.0)
				var fl: MeshInstance3D = k.box(a - 0.04, b1 + 0.27, a + 0.04, b1 + 0.28, 0, 0.08 * VPX, [Color("e74c3c"), Color("0984e3"), Color("f9ca24")][j % 3])
				fl.rotation.z = PI * 0.25
				fl.position = k.L(a, b1 + 0.275, 27)
		&"pizza":
			var ca := a1 - 0.15
			var cb := b0 + 0.15
			k.box(ca - 0.07, cb - 0.07, ca + 0.07, cb + 0.07, 30, 46, Color("a0522d"))
			k.box(ca - 0.08, cb - 0.08, ca + 0.08, cb + 0.08, 45, 47, Color("8e3e1a"))
			k.ball(ca + 0.03, cb, 51, 0.05, Color("dfe6e9"), 8)
			k.ball(ca + 0.08, cb - 0.02, 57, 0.065, Color("ecf0f1"), 8)


# =====================================================================================
# Restauration
# =====================================================================================

func _burger(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.1
	var b0 := 0.15
	var a1 := w - 0.1
	var b1 := dp - 0.22
	var wh := 22.0
	walls(k, a0, b0, a1, b1, wh, d.color)
	# Damier rouge et blanc en bas de la façade
	for i in 10:
		if i % 2 == 0:
			var aa := a0 + i * (a1 - a0) / 10.0
			k.box(aa, b1, aa + (a1 - a0) / 10.0, b1 + 0.012, 3, 6, WHITE)
	# Comptoir de service, frites
	shopfront(k, b1, a0 + 0.15, a0 + 1.1, 8, 17, Color("ffeaa7"), 0.5)
	k.box(a0 + 0.12, b1, a0 + 1.13, b1 + 0.13, 7, 8.5, Color("ecf0f1"))
	for i in 3:
		var a := a0 + 0.35 + i * 0.3
		k.box(a - 0.04, b1 + 0.04, a + 0.04, b1 + 0.1, 8.5, 13, Color("e74c3c") if i != 1 else WHITE)
		for j in 3:
			k.box(a - 0.03 + j * 0.025, b1 + 0.06, a - 0.02 + j * 0.025, b1 + 0.08, 13, 16, Color("f9ca24"))
	door(k, b1, a1 - 0.33, 0.3, 13, d.color.darkened(0.4), true)
	k.awning_b(b1, a0 + 0.08, a0 + 1.17, 21, 0.3, d.accent, WHITE)
	k.window_a(a1, b0 + 0.2, 8, 0.32, 8)
	flat_roof(k, a0 - 0.04, b0 - 0.04, a1 + 0.04, b1 + 0.04, wh, d.accent)
	# Burger géant sur deux pieds : c'est l'enseigne
	var ca := w * 0.5
	var cb := (b0 + b1) * 0.5
	var h := wh + 3.0
	for s in [-0.18, 0.18]:
		k.cyl(ca + s, cb, 0.025, h, h + 10, STEEL_D, 6)
	h += 9.0
	var bun := Color("e1a95f")
	k.cyl(ca, cb, 0.4, h, h + 4, bun.darkened(0.05), 18)
	k.cyl(ca, cb, 0.44, h + 4, h + 8, Color("6d3b1e"), 18)
	var cheese: MeshInstance3D = k.box(ca - 0.36, cb - 0.36, ca + 0.36, cb + 0.36, h + 8, h + 9, Color("f9ca24"))
	cheese.rotation.y = PI * 0.25
	for i in 12:
		var t := i * TAU / 12.0
		k.ball(ca + cos(t) * 0.42, cb + sin(t) * 0.42, h + 9.5, 0.06, Color("6ab04c"), 6)
	dome(k, ca, cb, 0.43, h + 10, 10, bun)
	for q in [Vector2(-0.15, 0.1), Vector2(0.05, -0.1), Vector2(0.18, 0.12), Vector2(-0.05, 0.25), Vector2(0.2, -0.15), Vector2(-0.22, -0.12)]:
		k.ball(ca + q.x, cb + q.y, h + 10 + 10 * sqrt(maxf(0, 1 - q.length_squared() / 0.185)) - 0.5, 0.018, Color("fff8e1"), 5)


func _restaurant(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := w - 0.12
	var b1 := dp - 0.8
	var wh := 22.0
	var wall := Color("fbe0b0")
	walls(k, a0, b0, a1, b1, wh, wall)
	# Colombages en façade et sur les pignons
	var timber := Color("6d4c41")
	for j in 5:
		var aa := lerpf(a0, a1, j / 4.0)
		k.box(aa - 0.02, b1, aa + 0.02, b1 + 0.01, 3, wh, timber)
	k.box(a0, b1, a1, b1 + 0.01, wh - 2, wh, timber)
	for side in [a0 - 0.01, a1]:
		for j in 3:
			var bb := lerpf(b0, b1, j / 2.0)
			k.box(side, bb - 0.02, side + 0.01, bb + 0.02, 3, wh, timber)
		k.box(side, b0, side + 0.01, b1, wh - 2, wh, timber)
	var dm := (a0 + a1) * 0.5
	door(k, b1, dm, 0.32, 14, timber)
	k.window_b(b1, a0 + 0.2, 6, 0.36, 9, Color("ffe08a"))
	k.window_b(b1, a1 - 0.56, 6, 0.36, 9, Color("ffe08a"))
	k.awning_b(b1, a0 + 0.05, a1 - 0.05, 20, 0.25, d.color, WHITE)
	side_windows(k, a0, b0, a1, b1, 7, 8, Color("ffe08a"))
	var roof_h := 14.0
	k.box(a1 - 0.45, b0 + 0.2, a1 - 0.25, b0 + 0.4, wh, wh + roof_h + 4, Color("8d6e63"))
	k.box(a1 - 0.47, b0 + 0.18, a1 - 0.23, b0 + 0.42, wh + roof_h + 3, wh + roof_h + 5, Color("6d4c41"))
	k.gable(a0 - 0.08, b0 - 0.08, a1 + 0.08, b1 + 0.08, wh, wh + roof_h, Color("c0392b"), false, wall)
	terrace(k, b1 + 0.12, dp - 0.05, [d.color, Color("27ae60")], 2)


func _food_court(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.15
	var b0 := 0.15
	var a1 := w - 0.15
	var b1 := dp - 0.95
	var wh := 28.0
	var counters := [Color("e74c3c"), d.accent, Color("f9ca24")]
	walls(k, a0, b0, a1, b1, wh, d.color)
	# Trois comptoirs, chacun sa couleur
	var seg := (a1 - a0) / 3.0
	for j in 3:
		var x0 := a0 + j * seg + 0.12
		var x1 := x0 + seg - 0.24
		var col: Color = counters[j]
		shopfront(k, b1, x0, x1, 7, 16, Color("ffeaa7"), 0.4)
		k.box(x0 - 0.03, b1, x1 + 0.03, b1 + 0.12, 6, 7.5, Color("ecf0f1"))
		k.awning_b(b1, x0 - 0.05, x1 + 0.05, 20, 0.25, col, WHITE, 5)
		k.box(x0 + 0.1, b1, x1 - 0.1, b1 + 0.015, 21.5, 26, col.darkened(0.1))
	side_windows(k, a0, b0, a1, b1, 9, 9)
	flat_roof(k, a0 - 0.04, b0 - 0.04, a1 + 0.04, b1 + 0.04, wh, Color("dfe6e9"))
	# Verrière centrale
	var ca := w * 0.5
	var cb := (b0 + b1) * 0.5
	k.cyl(ca, cb, 0.62, wh + 1, wh + 6, Color("b2bec3"), 20)
	dome(k, ca, cb, 0.58, wh + 6, 12, Color("81ecec"))
	for j in 4:
		var arc: Array = []
		for s in 9:
			var tt := PI * s / 8.0
			var rr := cos(tt) * 0.585
			arc.append(Vector3(ca + rr * cos(j * PI / 4.0), wh + 6 + sin(tt) * 12.0, cb + rr * sin(j * PI / 4.0)))
		k.tube(arc, 0.012, WHITE, 4)
	terrace(k, b1 + 0.15, dp - 0.05, counters, 3)


func _gastro(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.15
	var b0 := 0.15
	var a1 := w - 0.15
	var b1 := dp - 0.45
	var wh := 26.0
	var dm := (a0 + a1) * 0.5
	# Tapis rouge jusqu'au chemin
	k.box(dm - 0.22, b1, dm + 0.22, dp, 2, 2.8, Color("c0392b"))
	walls(k, a0, b0, a1, b1, wh, d.color)
	door(k, b1, dm, 0.36, 16, Color("4b2c20"), true)
	for aa in [a0 + 0.22, a0 + 0.72, a1 - 0.98, a1 - 0.48]:
		k.window_b(b1, aa, 6, 0.26, 13, WARM)
		var ped: MeshInstance3D = k.box(aa + 0.13 - 0.12, b1, aa + 0.13 + 0.12, b1 + 0.03, -0.12 * VPX, 0.12 * VPX, d.accent)
		ped.rotation.z = PI * 0.25
		ped.position.y = 20.5 / VPX
		ped.scale = Vector3(1, 1, 1)
		k.box(aa - 0.04, b1 - 0.01, aa + 0.3, b1 + 0.04, 16, 20.5, d.color)
	# Marquise dorée sur deux colonnettes
	for s in [-0.36, 0.36]:
		k.cyl(dm + s, b1 + 0.3, 0.02, 0, 19, d.accent, 6)
	k.box(dm - 0.42, b1, dm + 0.42, b1 + 0.34, 19, 20.5, d.accent)
	for s in [-0.3, 0.3]:
		k.ball(dm + s, b1 + 0.04, 13, 0.035, WARM, 6)
	planter(k, dm - 0.65, b1 + 0.2, Color("1e7048"), 5.0)
	planter(k, dm + 0.65, b1 + 0.2, Color("1e7048"), 5.0)
	side_windows(k, a0, b0, a1, b1, 7, 12, WARM)
	# Corniche dorée, étage mansardé à lucarnes, toit en pavillon d'ardoise
	k.box(a0 - 0.05, b0 - 0.05, a1 + 0.05, b1 + 0.05, wh, wh + 2.5, d.accent)
	var slate := Color("57606f")
	k.box(a0 + 0.08, b0 + 0.08, a1 - 0.08, b1 - 0.08, wh + 2.5, wh + 14, slate)
	for j in 3:
		k.window_b(b1 - 0.08, lerpf(a0 + 0.35, a1 - 0.6, j / 2.0), wh + 5, 0.25, 6, WARM)
	k.window_a(a1 - 0.08, (b0 + b1) * 0.5 - 0.12, wh + 5, 0.25, 6, WARM)
	k.window_a(a0 + 0.05, (b0 + b1) * 0.5 - 0.12, wh + 5, 0.25, 6, WARM)
	k.box(a0 + 0.04, b0 + 0.04, a1 - 0.04, b1 - 0.04, wh + 14, wh + 15.5, d.accent)
	k.pyramid(a0 + 0.04, b0 + 0.04, a1 - 0.04, b1 - 0.04, wh + 15.5, wh + 34, slate.darkened(0.15))
	k.cyl(w * 0.5, (b0 + b1) * 0.5, 0.015, wh + 33, wh + 41, d.accent, 6)
	k.ball(w * 0.5, (b0 + b1) * 0.5, wh + 42, 0.04, d.accent, 8)


# =====================================================================================
# Boissons
# =====================================================================================

func _lounge(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := w - 0.12
	var b1 := dp - 0.3
	var wh := 26.0
	var dm := (a0 + a1) * 0.5
	var neon := d.accent
	var night := Color("341f97")
	walls(k, a0, b0, a1, b1, wh, d.color)
	shopfront(k, b1, a0 + 0.15, dm - 0.3, 5, 18, night, 0.25)
	shopfront(k, b1, dm + 0.3, a1 - 0.15, 5, 18, night, 0.25)
	door(k, b1, dm, 0.34, 15, Color("222f3e"), true)
	k.box(a0, b1, a1, b1 + 0.03, wh - 3, wh - 1.5, neon.lightened(0.4))
	planter(k, a0 + 0.1, b1 + 0.15, Color("00b894"))
	planter(k, a1 - 0.1, b1 + 0.15, Color("00b894"))
	# Tabourets de bar et guirlande en façade
	for s in [-0.55, -0.35, 0.35, 0.55]:
		k.cyl(dm + s, b1 + 0.14, 0.012, 0, 7, DARK, 5)
		k.cyl(dm + s, b1 + 0.14, 0.05, 7, 8.5, neon, 8)
	k.bulbs(Vector3(a0, wh + 1, b1 + 0.05), Vector3(a1, wh + 1, b1 + 0.05), 9, 3.0)
	for side in [a1, a0 - 0.02]:
		k.box(side, b0 + 0.25, side + 0.02, b1 - 0.25, 8, 17, night.darkened(0.2))
		k.box(side - 0.005, b0, side + 0.025, b1, wh - 3, wh - 1.5, neon.lightened(0.4))
	flat_roof(k, a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, d.color.darkened(0.35))
	# Terrasse sur le toit
	parasol(k, a0 + 0.5, b0 + 0.5, neon, WHITE, 16.0, wh + 1.6)
	# Néon cocktail géant sur panneau
	var x := dm + 0.3
	var bb := b1 - 0.15
	for s in [-0.15, 0.15]:
		k.cyl(x + s, bb, 0.018, wh + 1, wh + 9, DARK, 6)
	k.box(x - 0.3, bb - 0.03, x + 0.3, bb + 0.03, wh + 9, wh + 43, Color("2d1b69"))
	k.box(x - 0.32, bb - 0.025, x + 0.32, bb + 0.025, wh + 8, wh + 44, neon.lightened(0.2))
	k.bulbs(Vector3(x - 0.3, wh + 45, bb + 0.04), Vector3(x + 0.3, wh + 45, bb + 0.04), 5, 0.0)
	var f := bb + 0.04
	var hl := neon.lightened(0.45)
	k.tube([Vector3(x - 0.2, wh + 37, f), Vector3(x + 0.2, wh + 37, f), Vector3(x, wh + 26, f), Vector3(x - 0.2, wh + 37, f)], 0.014, hl, 5)
	k.tube([Vector3(x, wh + 26, f), Vector3(x, wh + 15, f)], 0.014, hl, 5)
	k.tube([Vector3(x - 0.11, wh + 15, f), Vector3(x + 0.11, wh + 15, f)], 0.014, hl, 5)
	k.tube([Vector3(x + 0.07, wh + 34, f), Vector3(x + 0.2, wh + 42, f)], 0.012, Color("ff6b81"), 5)
	k.ball(x + 0.07, f, wh + 34, 0.04, Color("ff6b81"), 8)


func _mega_drinks(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.15
	var a1 := w - 0.12
	var b1 := dp - 0.25
	var wh := 26.0
	walls(k, a0, b0, a1, b1, wh, d.color)
	# Vague blanche peinte en bas
	var wave: Array = []
	for i in 25:
		wave.append(Vector3(lerpf(a0, a1, i / 24.0), 5 + sin(i * 1.3) * 1.5, b1 + 0.01))
	k.tube(wave, 0.012, WHITE, 4)
	# Trois guichets avec gobelets sur le comptoir
	var seg := (a1 - a0) / 3.0
	for j in 3:
		var x0 := a0 + j * seg + 0.15
		var x1 := x0 + seg - 0.3
		k.box(x0 - 0.03, b1 - 0.005, x1 + 0.03, b1 + 0.012, 6, 17, WHITE)
		k.box(x0, b1, x1, b1 + 0.018, 7, 16, Color("34495e"))
		k.box(x0 - 0.04, b1, x1 + 0.04, b1 + 0.12, 6, 7.5, Color("ecf0f1"))
		for m in 2:
			var a := x0 + 0.12 + m * 0.25
			k.frustum(a, b1 + 0.06, 0.025, 0.032, 7.5, 12.5, [Color("e74c3c"), Color("f9ca24")][m], 8)
			k.beam(Vector3(a, 12.5, b1 + 0.06), Vector3(a + 0.03, 16, b1 + 0.06), 0.008, WHITE)
	k.awning_b(b1, a0 + 0.05, a1 - 0.05, 24, 0.24, d.accent, WHITE)
	side_windows(k, a0, b0, a1, b1, 9, 9)
	flat_roof(k, a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, d.accent)
	# Gobelet géant avec paille
	var ca := w * 0.5
	var cb := (b0 + b1) * 0.5
	var h := wh + 2.0
	k.frustum(ca, cb, 0.3, 0.4, h, h + 28, WHITE, 18)
	k.frustum(ca, cb, 0.336 + 0.006, 0.368 + 0.006, h + 10, h + 19, Color("e74c3c"), 18)
	k.frustum(ca, cb, 0.42, 0.42, h + 28, h + 31, Color("ecf0f1"), 18)
	dome(k, ca, cb, 0.32, h + 31, 4, Color("ecf0f1"))
	k.beam(Vector3(ca, h + 33, cb), Vector3(ca + 0.14, h + 52, cb - 0.06), 0.04, Color("c0392b"), null, true)


# =====================================================================================
# Boutiques
# =====================================================================================

func _toy_store(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := w - 0.12
	var b1 := dp - 0.32
	var wh := 22.0
	var dm := (a0 + a1) * 0.5
	walls(k, a0, b0, a1, b1, wh, d.color)
	var toys := [Color("e74c3c"), Color("0984e3"), Color("00b894"), Color("fd79a8")]
	for side in [[a0 + 0.12, dm - 0.28], [dm + 0.28, a1 - 0.12]]:
		var x0: float = side[0]
		var x1: float = side[1]
		shopfront(k, b1, x0, x1, 5, 16, Color("dff9fb"), 0.6)
		for j in 4:
			k.ball(lerpf(x0 + 0.08, x1 - 0.08, j / 3.0), b1 + 0.04, 8 + (j % 2) * 4, 0.045, toys[j], 8)
	door(k, b1, dm, 0.3, 13, d.accent, true)
	k.awning_b(b1, a0 + 0.05, a1 - 0.05, 20, 0.24, Color("74b9ff"), WHITE)
	# Cubes de jouet géants à côté de la porte
	k.box(a1 - 0.38, b1 + 0.05, a1 - 0.14, b1 + 0.27, 0, 8, Color("e74c3c"))
	k.box(a1 - 0.62, b1 + 0.05, a1 - 0.4, b1 + 0.27, 0, 8, Color("0984e3"))
	k.box(a1 - 0.5, b1 + 0.07, a1 - 0.28, b1 + 0.25, 8, 16, Color("f9ca24"))
	side_windows(k, a0, b0, a1, b1, 7, 8, Color("dff9fb"))
	var roof_h := 14.0
	k.gable(a0 - 0.08, b0 - 0.08, a1 + 0.08, b1 + 0.08, wh, wh + roof_h, d.accent, false, d.color)
	# Ours en peluche géant assis sur le faîtage, tourné vers l'allée
	var cb := (b0 + b1) * 0.5 + 0.05
	var H := wh + roof_h - 3.0
	var br := Color("b9773e")
	for s in [-1.0, 1.0]:
		k.ball(dm + s * 0.13, cb + 0.12, H + 2, 0.075, br.darkened(0.1), 8)
		k.ball(dm + s * 0.17, cb + 0.04, H + 11, 0.065, br.darkened(0.15), 8)
		k.ball(dm + s * 0.11, cb, H + 25, 0.065, br, 8)
	k.ball(dm, cb, H + 8, 0.165, br, 12)
	k.ball(dm, cb + 0.08, H + 7, 0.1, br.lightened(0.35), 10)
	k.ball(dm, cb, H + 19, 0.135, br.lightened(0.05), 12)
	k.ball(dm, cb + 0.11, H + 17, 0.06, br.lightened(0.4), 8)
	k.ball(dm, cb + 0.165, H + 17.6, 0.02, DARK, 5)
	for s in [-1.0, 1.0]:
		k.ball(dm + s * 0.05, cb + 0.12, H + 21, 0.018, DARK, 5)
		var bow: MeshInstance3D = k.box(dm + s * 0.05 - 0.04, cb + 0.14, dm + s * 0.05 + 0.04, cb + 0.17, 12, 15, Color("e74c3c"))
		bow.rotation.z = s * 0.3


func _official_store(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := w - 0.12
	var b1 := dp - 0.3
	var wh := 30.0
	var dm := (a0 + a1) * 0.5
	walls(k, a0, b0, a1, b1, wh, Color("f5f6fa"))
	shopfront(k, b1, a0 + 0.1, a1 - 0.1, 4, 22, Color("c7ecee"), 0.4)
	# Mannequins en vitrine
	for j in 5:
		var aa := lerpf(a0 + 0.35, a1 - 0.35, j / 4.0)
		if absf(aa - dm) < 0.3:
			continue
		k.person(aa, b1 + 0.07, 4, [d.color, Color("fd79a8"), Color("fdcb6e")][j % 3])
	door(k, b1, dm, 0.5, 16, d.color, true)
	k.box(a0 - 0.02, b1, a1 + 0.02, b1 + 0.22, 23, 26, d.color)
	for side in [a1, a0 - 0.02]:
		k.box(side, b0 + 0.2, side + 0.02, b1 - 0.2, 6, 22, Color("c7ecee").darkened(0.15))
	flat_roof(k, a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, d.color)
	# Mât avec drapeau du parc
	var fa := a1 - 0.25
	var fb := b0 + 0.25
	k.cyl(fa, fb, 0.015, wh + 1, wh + 34, Color("b2bec3"), 6)
	k.box(fa, fb - 0.008, fa + 0.3, fb + 0.008, wh + 25, wh + 33, d.color)
	# Grande étoile, logo du parc, au-dessus de l'entrée
	var sb := b1 - 0.2
	var sh := wh + 30.0
	for s in [-0.09, 0.09]:
		k.cyl(dm + s, sb, 0.02, wh + 1, sh - 10, STEEL_D, 6)
	var g: Node3D = k.group(dm, sb, sh)
	g.rotation.x = PI * 0.5
	k.cyl(0, 0, 0.37, -1.2, 1.2, d.color.darkened(0.2), 24, g)
	k.cyl(0, 0, 0.32, -1.6, 1.6, WHITE, 24, g)
	star_b(k, dm, sb + 0.06, sh, 0.3, Color("feca57"))
	star_b(k, dm, sb + 0.065, sh, 0.15, Color("feca57").lightened(0.3))
	star_b(k, dm, sb - 0.06, sh, 0.3, Color("feca57"))


func _mall(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := w - 0.12
	var b1 := dp - 0.38
	var wh := 42.0
	var dm := (a0 + a1) * 0.5
	var cb := (b0 + b1) * 0.5
	walls(k, a0, b0, a1, b1, wh, d.color)
	k.box(a0 - 0.02, b0 - 0.02, a1 + 0.02, b1 + 0.02, 21, 24, d.accent)
	var shops := [Color("e74c3c"), Color("0984e3"), Color("00b894"), Color("f9ca24")]
	shopfront(k, b1, a0 + 0.12, a1 - 0.12, 27, 38, Color("a8e6ef"), 0.45)
	var fronts := [[a0 + 0.12, dm - 1.05], [dm - 0.95, dm - 0.55], [dm + 0.55, dm + 0.95], [dm + 1.05, a1 - 0.12]]
	for j in 4:
		var x0: float = fronts[j][0]
		var x1: float = fronts[j][1]
		shopfront(k, b1, x0, x1, 5, 14, Color("dff9fb"), 0.5)
		k.awning_b(b1, x0 - 0.03, x1 + 0.03, 19, 0.2, shops[j], WHITE, 4)
	# Atrium d'entrée vitré qui avance
	k.box(dm - 0.45, b1 - 0.05, dm + 0.45, b1 + 0.28, 0, 30, Color("c7ecee"))
	for j in range(1, 4):
		var aa := lerpf(dm - 0.45, dm + 0.45, j / 4.0)
		k.box(aa - 0.01, b1 + 0.27, aa + 0.01, b1 + 0.29, 0, 30, WHITE)
	door(k, b1 + 0.28, dm, 0.42, 15, Color("dfe6e9"), true)
	k.box(dm - 0.5, b1 - 0.08, dm + 0.5, b1 + 0.33, 30, 33, d.accent)
	for side in [a1, a0 - 0.02]:
		k.box(side, b0 + 0.15, side + 0.02, b1 - 0.15, 27, 38, Color("a8e6ef").darkened(0.15))
		k.box(side, b0 + 0.3, side + 0.02, b1 - 0.3, 6, 15, Color("dff9fb").darkened(0.15))
	flat_roof(k, a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, Color("dcdde1"))
	# Climatiseur et verrière pyramidale
	var ac := Vector2(a1 - 0.5, b0 + 0.45)
	k.box(ac.x - 0.22, ac.y - 0.22, ac.x + 0.22, ac.y + 0.22, wh + 1, wh + 10, Color("b2bec3"))
	k.cyl(ac.x, ac.y, 0.14, wh + 10, wh + 10.6, DARK, 12)
	var sky := Vector2(dm - 0.4, cb)
	k.box(sky.x - 0.65, sky.y - 0.65, sky.x + 0.65, sky.y + 0.65, wh + 1, wh + 5, d.accent)
	k.pyramid(sky.x - 0.6, sky.y - 0.6, sky.x + 0.6, sky.y + 0.6, wh + 5, wh + 26, Color("81ecec"), Color("74b9ff"))


# =====================================================================================
# Services
# =====================================================================================

func _toilets(k) -> void:
	var d: BuildingData = k.d
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.15
	var b0 := 0.15
	var a1 := 0.85
	var b1 := dp - 0.25
	var wh := 18.0
	walls(k, a0, b0, a1, b1, wh, d.color)
	door(k, b1, 0.33, 0.22, 13, Color("0984e3"))
	door(k, b1, 0.67, 0.22, 13, Color("e84393"))
	wc_picto(k, b1 + 0.01, 0.33, 4, false)
	wc_picto(k, b1 + 0.01, 0.67, 4, true)
	for j in 3:
		k.box(a1, b0 + 0.2, a1 + 0.012, b0 + 0.45, 13.5 - j * 2, 14.5 - j * 2, STEEL_D)
	_shed_roof(k, a0, b0, a1, b1, wh, 7, d.color, d.accent)
	k.cyl(a0 + 0.2, b0 + 0.2, 0.05, wh + 4, wh + 14, Color("95a5a6"), 8)


## Toit monopente : haut à l'arrière (b0), bas côté façade (b1)
func _shed_roof(k, a0: float, b0: float, a1: float, b1: float, h: float, rise: float, wall_col: Color, roof_col: Color) -> void:
	k.box(a0, b0, a1, b0 + 0.02, h, h + rise, wall_col)
	for aa in [a0, a1]:
		poly3(k, [Vector3(aa, h, b0), Vector3(aa, h, b1), Vector3(aa, h + rise, b0)], wall_col)
	var o := 0.07
	var depth := b1 + o + 0.05 - (b0 - o)
	var drop := (rise + 2.1) / VPX
	var g: Node3D = k.group(a0 - o, b0 - o, h + rise + 0.6)
	g.rotation.x = atan2(drop, depth)
	var slope := sqrt(depth * depth + drop * drop)
	k.box(0, 0, a1 - a0 + o * 2, slope, -1.0, 1.0, roof_col, g)
	for j in range(1, 3):
		k.box(0, slope * j / 3.0 - 0.01, a1 - a0 + o * 2, slope * j / 3.0 + 0.01, 1.0, 1.4, roof_col.darkened(0.2), g)


func _restrooms(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.12
	var b0 := 0.12
	var a1 := w - 0.12
	var b1 := dp - 0.35
	var wh := 22.0
	var dm := (a0 + a1) * 0.5
	walls(k, a0, b0, a1, b1, wh, d.color)
	k.box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, 9, 11.5, d.accent)
	var doors := [[dm - 0.55, Color("0984e3"), 0], [dm, Color("e84393"), 1], [dm + 0.55, Color("00b894"), 2]]
	for dd in doors:
		var am: float = dd[0]
		var col: Color = dd[1]
		var kind: int = dd[2]
		door(k, b1, am, 0.28, 14, col)
		if kind < 2:
			wc_picto(k, b1 + 0.01, am, 4, kind == 1)
		else:
			k.ball(am, b1 + 0.03, 8, 0.05, Color.WHITE, 8)
			k.ball(am, b1 + 0.06, 8, 0.03, col, 6)
	# Fontaine à eau
	k.box(a1 - 0.2, b1 + 0.06, a1 - 0.06, b1 + 0.2, 0, 9, Color("b2bec3"))
	k.ball(a1 - 0.13, b1 + 0.13, 10, 0.03, Color("74b9ff"), 6)
	planter(k, a0 + 0.12, b1 + 0.15)
	for side in [a1, a0 - 0.02]:
		for j in 3:
			var bb := lerpf(b0 + 0.2, b1 - 0.4, j / 2.0)
			k.box(side, bb, side + 0.02, bb + 0.25, 15, 19, Color("dfe6e9").darkened(0.1))
	flat_roof(k, a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, d.accent)
	# Réservoir d'eau sur pieds
	var ta := a1 - 0.45
	var tb := b0 + 0.45
	for s in [-0.15, 0.15]:
		k.cyl(ta + s, tb, 0.02, wh + 1, wh + 8, STEEL_D, 6)
	k.cyl(ta, tb, 0.25, wh + 8, wh + 19, Color("dfe6e9"), 16)
	k.cyl(ta, tb, 0.26, wh + 12.5, wh + 13.8, d.accent, 16)
	dome(k, ta, tb, 0.25, wh + 19, 3, Color("dfe6e9"))


func _first_aid(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.1
	var b0 := 0.15
	var a1 := w - 0.1
	var b1 := dp - 0.22
	var wh := 22.0
	walls(k, a0, b0, a1, b1, wh, d.color)
	k.box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, 15, 18, d.accent)
	k.window_b(b1, a0 + 0.2, 5, 0.4, 8)
	cross_b(k, b1 + 0.005, a0 + 0.95, 8.5, 0.17, d.accent)
	door(k, b1, a1 - 0.42, 0.42, 13, Color("dfe6e9"), true)
	cross_a(k, a1, (b0 + b1) * 0.5, 8.5, 0.15, d.accent)
	flat_roof(k, a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, wh, Color("ecf0f1"))
	# Grande croix rouge peinte sur le toit
	var ca := w * 0.5
	var cb := (b0 + b1) * 0.5
	k.cyl(ca, cb, 0.4, wh + 1.6, wh + 2.0, WHITE, 20)
	k.box(ca - 0.3, cb - 0.1, ca + 0.3, cb + 0.1, wh + 2.0, wh + 2.4, d.accent)
	k.box(ca - 0.1, cb - 0.3, ca + 0.1, cb + 0.3, wh + 2.0, wh + 2.4, d.accent)
	# Gyrophare
	k.box(a1 - 0.25, b1 - 0.2, a1 - 0.15, b1 - 0.1, wh + 1, wh + 4, Color("636e72"))
	k.ball(a1 - 0.2, b1 - 0.15, wh + 6, 0.055, Color("0984e3"), 8)


# =====================================================================================
# Mobilier
# =====================================================================================

func _bench(k) -> void:
	var d: BuildingData = k.d
	k.box(0.2, 0.5, 0.8, 0.66, 4, 6, d.color)
	for j in 3:
		k.box(0.2, 0.34, 0.8, 0.38, 8 + j * 3, 10 + j * 3, d.color.darkened(0.08 * j))
	for a in [0.24, 0.76]:
		k.box(a - 0.02, 0.62, a + 0.02, 0.66, 0, 5, d.accent)
		k.box(a - 0.02, 0.36, a + 0.02, 0.4, 0, 16, d.accent)
		k.box(a - 0.02, 0.38, a + 0.02, 0.64, 4, 5, d.accent)


func _gazebo(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	var ca := w * 0.5
	var cb := dp * 0.5
	k.cyl(ca, cb, 0.9, 0, 5, Color("dfe6e9"), 24)
	k.cyl(ca, cb, 0.92, 3.5, 5.5, Color("b2bec3"), 24)
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		var bench: MeshInstance3D = k.box(ca - 0.1, cb - 0.04, ca + 0.1, cb + 0.04, 5, 8, Color("a0522d"))
		bench.position = k.L(ca + cos(a) * 0.55, cb + sin(a) * 0.55, 6.5)
		bench.rotation.y = -a + PI * 0.5
	if d.id == &"bandstand":
		for i in 4:
			var a := i * TAU / 4.0 + 0.3
			k.person(ca + cos(a) * 0.3, cb + sin(a) * 0.3, 5, Color("e74c3c"))
	for i in 8:
		var a := i * TAU / 8.0
		k.cyl(ca + cos(a) * 0.82, cb + sin(a) * 0.82, 0.025, 5, 31, Color.WHITE, 6)
	k.cyl(ca, cb, 0.97, 29, 31, d.accent.darkened(0.15), 8)
	k.cone(ca, cb, 1.0, 0.01, 31, 48, [d.accent, d.accent.lightened(0.3)], 8, PI / 8.0)
	k.ball(ca, cb, 49, 0.05, d.accent.darkened(0.2), 8)


func _bin(k) -> void:
	var d: BuildingData = k.d
	if d.bin_radius > 3:
		var cols := [Color("fdcb6e"), d.color, Color("e74c3c")]
		for i in 3:
			var a := 0.25 + i * 0.25
			k.cyl(a, 0.5, 0.11, 0, 13, cols[i], 12)
			k.cyl(a, 0.5, 0.12, 13, 14.5, (cols[i] as Color).darkened(0.3), 12)
		return
	k.cyl(0.5, 0.5, 0.15, 0, 13, d.color, 14)
	k.cyl(0.5, 0.5, 0.155, 5.5, 6.5, d.color.darkened(0.3), 14)
	k.cyl(0.5, 0.5, 0.17, 13, 14.5, d.accent, 14)
	k.ball(0.5, 0.5, 15.5, 0.035, STEEL_D, 6)
