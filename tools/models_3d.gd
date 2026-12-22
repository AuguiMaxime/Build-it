extends RefCounted
## Modèles 3D low-poly des bâtiments, construits avec tools/model_kit_3d.gd.
## Chaque modèle reprend la composition du dessin en code (BuildingArt) : mêmes
## proportions, mêmes couleurs (couleur principale et accent du catalogue).
## spec(d) dit comment rendre un bâtiment : constructeur, images d'animation, etc.
## Un bâtiment sans spec garde son dessin en code.

const GOLD := Color("f2c14e")
const STEEL := Color("aab4be")
const STEEL_D := Color("7f8c8d")
const WHITE := Color("f7f4ee")
const DARK := Color("2d3436")
const SKY_GLASS := Color("a8e6ef")
const BULB := Color("fff3a8")
const VPX := 39.19 ## pixels d'écran par mètre de hauteur
const Shops := preload("res://tools/models_3d_shops.gd")
var _shops = Shops.new()


func spec(d: BuildingData) -> Dictionary:
	match d.art:
		&"carousel":
			return {"build": _carousel, "frames": 8, "fps": 8.0 / ((TAU / 6.0) / 1.2), "rots": [0, 0, 0, 0], "tall": 80}
		&"cups":
			var speed := 2.6 if d.id == &"twister" else 1.6
			return {"build": _cups, "frames": 8, "fps": 8.0 / ((TAU / 5.0) / speed), "rots": [0, 0, 0, 0], "tall": 50}
		&"bumper":
			return {"build": _bumper, "over": _bumper_roof, "over_depth": [d.size.x * 0.5, d.size.y * 0.5],
				"vehicle": "bumper", "vehicle_build": _bumper_car, "tall": 70}
		&"train":
			return {"build": _train, "over": _train_station, "over_depth": [d.size.x * 0.5, d.size.y * 0.5],
				"vehicle": "train", "vehicle_build": _train_wagon, "vehicle_lead_build": _train_loco, "tall": 50}
		&"balloons_ride":
			return {"build": _balloons_ride, "frames": 10, "fps": 10.0 / ((TAU / 5.0) / 0.8), "rots": [0, 0, 0, 0], "tall": 90}
		&"boats":
			return {"build": _boats, "vehicle": "boats", "vehicle_build": _boat, "tall": 30}
		&"wheel":
			return {"build": _wheel, "frames": 6, "fps": 6.0 / ((TAU / 12.0) / 0.35), "rots": [0, 1, 0, 1],
				"tall": 40.0 * minf(d.size.x, d.size.y) / 3.0 * 2.0 + 40}
		&"swings":
			return {"build": _swings, "frames": 4, "fps": 4.0 / ((TAU / 14.0) / 1.6), "rots": [0, 0, 0, 0], "idle": true, "tall": 100}
		&"castle":
			if d.id == &"haunted_house":
				return {"build": _haunted, "tall": 110}
			return {"build": _castle, "tall": 32.0 + d.size.x * 4.0 + 60}
		&"cinema":
			return {"build": _cinema, "tall": 70}
		&"flume":
			return {"build": _flume, "over": _flume_mountain, "over_depth": [d.size.x * 0.5, d.size.y * 0.5],
				"vehicle": "flume", "vehicle_build": _log, "tall": 70}
		&"observation":
			return {"build": _observation, "frames": 32, "fps": 32.0 / (TAU / 0.4), "rots": [0, 0, 0, 0], "tall": 160}
		&"ship":
			return {"build": _ship, "frames": 16, "fps": 16.0 / (TAU / 1.5), "rots": [0, 1, 0, 1], "tall": 90}
		&"coaster", &"looping":
			var top := 9.0 + (34.0 + 14.0) * d.height / 40.0
			if d.art == &"looping":
				top = maxf(top, 75.0)
			return {"build": _coaster, "over": _coaster_station, "over_depth": [d.size.x * 0.5, d.size.y - 0.45],
				"vehicle": "coaster", "vehicle_build": _coaster_car, "vehicle_lead_build": _coaster_lead,
				"sign": [d.size.x * 0.5, d.size.y - 0.4, 30.0, 12], "tall": top + 40}
		&"tower":
			if d.id == &"catapult":
				return {"build": _catapult, "frames": 16, "fps": 16.0 / 4.0, "rots": [0, 1, 0, 1], "tall": 140}
			var H := clampf(90.0 * d.height / 40.0, 90.0, 150.0)
			return {"build": _drop_tower, "frames": 16, "fps": 16.0 / 3.0, "rots": [0, 0, 0, 0], "tall": H + 30}
		&"slides":
			return {"build": _slides, "tall": 80}
	return _shops.spec(d)


# =====================================================================================
# Attractions tournantes
# =====================================================================================

func _carousel(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var r := minf(k.w, k.dp) * 0.46
	k.cyl(ca, cb, r * 1.02, 2, 6, Color("d9c7a3"), 20)
	var spin: Node3D = k.group(ca, cb, 0)
	spin.rotation.y = k.t * TAU / 6.0
	k.cyl(0, 0, r, 5, 9, d.color.darkened(0.15), 20, spin)
	k.cyl(0, 0, r * 1.01, 8, 9.5, GOLD, 20, spin)
	k.cyl(0, 0, r * 0.95, 9, 10.5, Color("fdebd0"), 20, spin)
	# Colonne centrale décorée
	k.cyl(0, 0, r * 0.3, 10, 40, d.accent, 12, spin)
	k.cyl(0, 0, r * 0.33, 10, 13, GOLD, 12, spin)
	k.cyl(0, 0, r * 0.33, 37, 40, GOLD, 12, spin)
	for i in 6:
		var a := TAU * i / 6.0
		k.box(cos(a) * r * 0.31 - 0.03, sin(a) * r * 0.31 - 0.03, cos(a) * r * 0.31 + 0.03, sin(a) * r * 0.31 + 0.03, 15, 35, Color("f8c471"), spin)
	# Chevaux sur leurs barres
	var horse_cols := [WHITE, d.color.lightened(0.35), Color("7a4a2b"), WHITE, Color("3c2a21"), d.color.lightened(0.35)]
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		var rr := r * 0.72
		var bob := sin(k.t * PI + i * PI) * 3.0 if k.on else 0.0
		var hx := cos(a) * rr
		var hz := sin(a) * rr
		k.beam(Vector3(hx, 10, hz), Vector3(hx, 44, hz), 0.025, GOLD, spin, true)
		var horse: Node3D = k.group(hx, hz, 20 + bob, spin)
		horse.rotation.y = -a
		var hc: Color = horse_cols[i]
		k.box(-0.05, -0.15, 0.05, 0.15, -2.5, 2.5, hc, horse)
		k.box(-0.035, 0.1, 0.035, 0.17, 1, 8, hc, horse)
		k.box(-0.035, 0.12, 0.035, 0.24, 6, 9, hc, horse)
		k.box(-0.055, -0.07, 0.055, 0.05, 2.5, 3.8, [Color("e0483e"), Color("2ec4b6"), Color("ff8fb1")][i % 3], horse)
		for lx in [-0.03, 0.03]:
			k.box(lx - 0.012, 0.08, lx + 0.012, 0.11, -7, -2, hc.darkened(0.1), horse)
			k.box(lx - 0.012, -0.12, lx + 0.012, -0.09, -7, -2, hc.darkened(0.1), horse)
		k.person(0, -0.02, 3, Color.TRANSPARENT, horse)
	# Toit : bandeau, cône rayé, lambrequins, ampoules, épi
	k.cyl(0, 0, r * 1.06, 40, 45, d.color, 20, spin)
	k.cyl(0, 0, r * 1.08, 44.5, 46, GOLD, 20, spin)
	k.cone(0, 0, r * 1.1, 0.03, 46, 66, [d.color, d.accent], 16, 0.0, spin)
	k.valance(0, 0, r * 1.07, 40.5, [d.accent, d.color], 20, 0.0, spin)
	for i in 16:
		var a := TAU * i / 16.0
		k.ball(cos(a) * r * 1.08, sin(a) * r * 1.08, 42.5, 0.022, BULB, 6, spin)
	k.ball(0, 0, 68, 0.06, GOLD, 8, spin)
	k.beam(Vector3(0, 68, 0), Vector3(0, 78, 0), 0.015, DARK, spin, true)
	k.box(0.0, -0.005, 0.14, 0.005, 73, 78, d.accent if d.accent.get_luminance() < 0.8 else Color("e0483e"), spin)


func _cups(k) -> void:
	var d: BuildingData = k.d
	k.plaza(Color("dfe6e9"))
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var r := minf(k.w, k.dp) * 0.46
	var twister := d.id == &"twister"
	k.cyl(ca, cb, r, 2, 6, d.accent.darkened(0.25), 24)
	var spin: Node3D = k.group(ca, cb, 0)
	spin.rotation.y = k.t * TAU / 5.0
	k.cyl(0, 0, r * 0.94, 6, 7, d.accent.lightened(0.15) if not twister else Color("636e72"), 24, spin)
	for i in 5:
		var a := TAU * i / 5.0
		var px := cos(a) * r * 0.58
		var pz := sin(a) * r * 0.58
		var cup: Node3D = k.group(px, pz, 7, spin)
		cup.rotation.y = k.t * TAU * 0.5 + i
		var col: Color = d.color if i % 2 == 0 else d.color.lightened(0.35)
		k.cyl(0, 0, 0.33, 0, 1.5, WHITE, 16, cup)
		k.frustum(0, 0, 0.2, 0.28, 1.5, 12, col, 14, cup)
		k.cyl(0, 0, 0.285, 11, 12.5, WHITE, 14, cup)
		k.cyl(0, 0, 0.23, 9, 12.6, col.darkened(0.45), 14, cup)
		k.box(0.27, -0.02, 0.33, 0.02, 4, 10, col.darkened(0.15), cup)
		k.person(-0.08, 0, 6, Color.TRANSPARENT, cup)
		k.person(0.09, 0.05, 6, Color.TRANSPARENT, cup)
	# Axe central et petit toit
	k.cyl(0, 0, 0.2, 7, 24, WHITE, 12, spin)
	k.cone(0, 0, 0.34, 0.02, 24, 36, [d.color, WHITE], 10, 0.0, spin)
	k.ball(0, 0, 37, 0.04, GOLD, 6, spin)


func _balloons_ride(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	k.cyl(ca, cb, 0.7, 2, 6, d.accent.darkened(0.2), 20)
	var spin: Node3D = k.group(ca, cb, 0)
	spin.rotation.y = k.t * TAU / 5.0
	k.cyl(0, 0, 0.1, 6, 52, WHITE, 10, spin)
	var lift := sin(k.t * TAU) * 5.0 if k.on else 0.0
	var cols := [Color("e74c3c"), Color("f1c40f"), Color("3498db"), Color("2ecc71"), Color("9b59b6")]
	for i in 5:
		var a := TAU * i / 5.0
		var ax := cos(a) * 0.85
		var az := sin(a) * 0.85
		k.beam(Vector3(0, 48, 0), Vector3(ax, 44, az), 0.03, STEEL, spin, true)
		var bh := 16.0 + lift
		# Nacelle en osier, câbles, ballon rayé
		k.box(ax - 0.07, az - 0.07, ax + 0.07, az + 0.07, bh, bh + 5, Color("a0522d"), spin)
		k.person(ax, az, bh + 2, Color.TRANSPARENT, spin)
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			k.beam(Vector3(ax + s.x * 0.06, bh + 5, az + s.y * 0.06), Vector3(ax + s.x * 0.1, bh + 14, az + s.y * 0.1), 0.008, STEEL_D, spin, true)
		var col: Color = cols[i]
		var b2: Node3D = k.group(ax, az, bh + 24, spin)
		b2.scale = Vector3(1, 1.15, 1)
		k.ball(0, 0, 0, 0.27, col, 12, b2)
		k.cone(0, 0, 0.14, 0.06, -10, -3, [col, col.lightened(0.4)], 8, 0.0, b2)
		k.beam(Vector3(ax, bh + 30, az), Vector3(ax, 44, az), 0.008, STEEL_D, spin, true)
	k.cone(0, 0, 0.36, 0.02, 52, 64, [d.color, d.accent], 10, 0.0, spin)
	k.ball(0, 0, 65, 0.04, GOLD, 6, spin)


func _wheel(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var sc := minf(k.w, k.dp) / 3.0
	var R := 40.0 * sc ## rayon en px, comme le dessin en code
	var Rm: float = R / VPX ## même rayon en mètres
	var axle := R + 12.0
	k.box(ca - 0.7, cb - 0.5, ca + 0.7, cb + 0.5, 1, 7, Color("95a5a6"))
	k.box(ca - 0.4, cb - 0.35, ca + 0.4, cb + 0.35, 7, 12, Color("b2bec3"))
	# Pieds en A de chaque côté de la roue (plan de la roue le long de a)
	for side in [-0.22, 0.22]:
		for s in [-1.0, 1.0]:
			k.beam(Vector3(ca + s * 0.95 * sc, 6, cb + side), Vector3(ca, axle, cb + side * 0.6), 0.07, STEEL)
		k.beam(Vector3(ca - 0.5 * sc, axle * 0.45, cb + side * 0.85), Vector3(ca + 0.5 * sc, axle * 0.45, cb + side * 0.85), 0.04, STEEL_D)
	k.beam(Vector3(ca, axle, cb - 0.2), Vector3(ca, axle, cb + 0.2), 0.08, DARK, null, true)
	var wheel: Node3D = k.group(ca, cb, axle)
	wheel.rotation.z = k.t * TAU / 12.0
	# Deux jantes, rayons, ampoules (la roue tourne dans le plan a / hauteur)
	for side in [-0.1, 0.1]:
		var rc: Color = d.color if side > 0 else d.color.darkened(0.2)
		for i in 36:
			var a0 := TAU * i / 36.0
			var a1 := TAU * (i + 1) / 36.0
			k.beam(Vector3(cos(a0) * Rm, sin(a0) * R, side), Vector3(cos(a1) * Rm, sin(a1) * R, side), 0.045, rc, wheel)
		for i in 16:
			var a := TAU * i / 16.0
			k.beam(Vector3(0, 0, side), Vector3(cos(a) * Rm, sin(a) * R, side), 0.015, d.color.lightened(0.35), wheel)
			k.ball(cos(a + 0.2) * Rm, side, sin(a + 0.2) * R, 0.02, BULB, 6, wheel)
	k.cyl(0, 0, 0.12, -4, 4, d.accent, 10, wheel).rotation.x = PI * 0.5
	# Nacelles qui restent à la verticale
	for i in 12:
		var a := TAU * i / 12.0
		var px := cos(a) * Rm
		var py := sin(a) * Rm
		var cab: Node3D = k.group(0, 0, 0, wheel)
		cab.position = Vector3(px, py, 0)
		cab.rotation.z = -wheel.rotation.z
		var col: Color = [d.accent, Color("ff7675"), Color("74b9ff"), Color("55efc4")][i % 4]
		k.box(-0.012, -0.012, 0.012, 0.012, -5, 0, DARK, cab)
		k.box(-0.13, -0.11, 0.13, 0.11, -14, -5, col, cab)
		k.box(-0.135, -0.115, 0.135, 0.115, -11.5, -8, Color("dff9fb"), cab)
		k.box(-0.15, -0.13, 0.15, 0.13, -5.5, -4.5, col.darkened(0.25), cab)


func _swings(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	k.cyl(ca, cb, 0.55, 2, 7, Color("b2bec3"), 20)
	k.cyl(ca, cb, 0.57, 6, 7.5, d.accent, 20)
	k.cyl(ca, cb, 0.12, 7, 62, Color("dfe6e9"), 12)
	var spin: Node3D = k.group(ca, cb, 0)
	spin.rotation.y = k.t * TAU / 14.0
	var top_h := 58.0
	var spread := 1.25 if k.on else 0.85
	var drop := 22.0 if k.on else 34.0
	for i in 14:
		var a := TAU * i / 14.0
		var s0 := Vector3(cos(a) * 0.85, top_h, sin(a) * 0.85)
		var s1 := Vector3(cos(a) * spread, top_h - drop, sin(a) * spread)
		k.beam(s0, s1, 0.008, Color("dfe6e9"), spin, true)
		var seat: Node3D = k.group(s1.x, s1.z, s1.y, spin)
		seat.rotation.y = -a
		k.box(-0.06, -0.05, 0.06, 0.05, -2, 0, [d.color, Color("fd79a8"), Color("fdcb6e")][i % 3], seat)
		k.person(0, 0, -1, Color.TRANSPARENT, seat)
	k.cyl(0, 0, 0.98, top_h - 2, top_h + 1, d.accent, 20, spin)
	k.cone(0, 0, 1.0, 0.05, top_h + 1, top_h + 18, [d.color, d.accent], 14, 0.0, spin)
	k.valance(0, 0, 0.98, top_h - 1, [d.color, d.accent], 18, 0.0, spin)
	for i in 14:
		var a := TAU * i / 14.0
		k.ball(cos(a) * 0.99, sin(a) * 0.99, top_h + 0.5, 0.02, BULB, 6, spin)
	k.ball(0, 0, top_h + 20, 0.05, GOLD, 6, spin)


# =====================================================================================
# Attractions à véhicules (les véhicules sont posés par le jeu)
# =====================================================================================

func _bumper(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza(Color("bdc3c7"))
	k.box(0.1, 0.1, w - 0.1, dp - 0.1, 1, 4, Color("34495e"))
	for i in int(w * 2) - 1:
		for j in int(dp * 2) - 1:
			if (i + j) % 2 == 0:
				k.box(0.15 + i * 0.5, 0.15 + j * 0.5, 0.6 + i * 0.5, 0.6 + j * 0.5, 4, 4.4, Color("3d566e"))
	# Bordure caoutchouc et barrière
	k.box(0.08, 0.08, w - 0.08, 0.16, 3, 7, Color("e67e22"))
	k.box(0.08, dp - 0.16, w - 0.08, dp - 0.08, 3, 7, Color("e67e22"))
	k.box(0.08, 0.08, 0.16, dp - 0.08, 3, 7, Color("e67e22"))
	k.box(w - 0.16, 0.08, w - 0.08, dp - 0.08, 3, 7, Color("e67e22"))
	k.fence(10.0, d.accent, 0.03)
	for q in [Vector2(0.12, 0.12), Vector2(w - 0.12, 0.12), Vector2(w - 0.12, dp - 0.12), Vector2(0.12, dp - 0.12)]:
		k.cyl(q.x, q.y, 0.04, 3, 34, Color("dfe6e9"), 8)


func _bumper_roof(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	# Grille électrique au plafond, toit en pyramide rayée, ampoules
	k.box(0.0, 0.0, w, dp, 34, 37, d.color)
	k.pyramid(0.0, 0.0, w, dp, 37, 52, d.color, d.accent)
	k.bulbs(Vector3(0, 33, dp + 0.01), Vector3(w, 33, dp + 0.01), int(w * 5), 2.0)
	k.bulbs(Vector3(w + 0.01, 33, 0), Vector3(w + 0.01, 33, dp), int(dp * 5), 2.0)


func _bumper_car(k) -> void:
	k.box(-0.21, -0.16, 0.21, 0.16, 0, 3, DARK)
	k.box(-0.18, -0.13, 0.19, 0.13, 3, 8, Color("e74c3c"))
	k.box(0.1, -0.13, 0.19, 0.13, 8, 10, Color("e74c3c").darkened(0.1))
	k.box(-0.18, -0.1, -0.05, 0.1, 8, 12, DARK)
	k.person(0, 0, 7)
	k.beam(Vector3(-0.14, 8, 0), Vector3(-0.14, 34, 0), 0.012, Color("bdc3c7"), null, true)


func _train(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.box(0.02, 0.02, w - 0.02, dp - 0.02, 0, 1, Color("78b04f"))
	# Ballast, traverses, rails
	var bal: Array = []
	var r1: Array = []
	var r2: Array = []
	for i in 64:
		var ang := TAU * i / 64.0
		var q := RidePaths.train_at(w, dp, ang)
		var tng := (RidePaths.train_at(w, dp, ang + 0.01) - q).normalized()
		var nrm := Vector2(-tng.y, tng.x)
		bal.append(Vector3(q.x, 1.5, q.y))
		r1.append(Vector3(q.x + nrm.x * 0.055, 3.6, q.y + nrm.y * 0.055))
		r2.append(Vector3(q.x - nrm.x * 0.055, 3.6, q.y - nrm.y * 0.055))
		if i % 2 == 0:
			k.beam(Vector3(q.x + nrm.x * 0.1, 2.4, q.y + nrm.y * 0.1), Vector3(q.x - nrm.x * 0.1, 2.4, q.y - nrm.y * 0.1), 0.03, Color("6d4c41"))
	k.tube(bal, 0.12, Color("a1887f"), 6, true, 0.15)
	k.tube(r1, 0.012, Color("b2bec3"), 4, true)
	k.tube(r2, 0.012, Color("b2bec3"), 4, true)
	# Quelques arbustes et un passage à niveau
	k.ball(0.25, 0.25, 6, 0.13, Color("2f8f46"), 8)
	k.ball(w - 0.25, 0.3, 6, 0.12, Color("3aa356"), 8)
	k.ball(0.3, dp - 0.25, 5, 0.1, Color("3aa356"), 8)


func _train_station(k) -> void:
	var d: BuildingData = k.d
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	k.box(ca - 0.55, cb - 0.32, ca + 0.55, cb + 0.32, 0, 4, Color("bdc3c7"))
	k.box(ca - 0.42, cb - 0.25, ca + 0.42, cb + 0.1, 4, 16, Color("ffeaa7"))
	k.window_b(cb + 0.1, ca - 0.3, 8, 0.2, 5)
	k.door_b(cb + 0.1, ca - 0.05, 0.12, 9)
	k.window_b(cb + 0.1, ca + 0.12, 8, 0.2, 5)
	for s in [-0.45, 0.45]:
		k.cyl(ca + s, cb + 0.26, 0.02, 4, 18, WHITE, 6)
	k.gable(ca - 0.6, cb - 0.38, ca + 0.6, cb + 0.38, 17, 27, d.accent)
	k.box(ca + 0.25, cb - 0.1, ca + 0.33, cb - 0.02, 22, 31, Color("b55d3d"))


func _train_loco(k) -> void:
	var d: BuildingData = k.d
	k.box(-0.2, -0.13, 0.2, 0.13, 1, 4, DARK)
	var boiler: MeshInstance3D = k.cyl(0, 0, 0.1, 0, 0.32 * VPX, d.accent, 10)
	boiler.rotation.z = PI * 0.5
	boiler.position = Vector3(0.04, 8.0 / VPX, 0)
	k.box(-0.2, -0.12, -0.04, 0.12, 4, 14, d.accent.darkened(0.15))
	k.box(-0.22, -0.14, -0.02, 0.14, 14, 15.5, DARK)
	k.cyl(0.14, 0, 0.035, 10, 17, DARK, 8)
	k.ball(0.21, 0, 8, 0.03, BULB, 6)
	k.person(-0.12, 0, 6)


func _train_wagon(k) -> void:
	var d: BuildingData = k.d
	k.box(-0.18, -0.13, 0.18, 0.13, 1, 3.5, DARK)
	k.box(-0.17, -0.12, 0.17, 0.12, 3.5, 8, d.color)
	k.box(-0.17, -0.125, 0.17, 0.125, 7, 8, d.color.lightened(0.25))
	k.person(-0.06, 0, 5)
	k.person(0.07, 0, 5)


func _boats(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza(Color("bdc3c7"))
	k.box(0.1, 0.1, w - 0.1, dp - 0.1, 1, 5, Color("95a5a6"))
	k.box(0.25, 0.25, w - 0.25, dp - 0.25, 1, 3.5, Color("0abde3"))
	# Vaguelettes
	for i in 10:
		var q := Vector2(k.rng.randf_range(0.4, w - 0.4), k.rng.randf_range(0.4, dp - 0.4))
		k.box(q.x - 0.08, q.y - 0.01, q.x + 0.08, q.y + 0.01, 3.5, 3.8, Color("7fdcf5"))
	k.fence(7.0, d.accent, 0.04)


func _boat(k) -> void:
	k.cyl(0, 0, 0.25, 0, 4, DARK, 16)
	k.cyl(0, 0, 0.21, 4, 7, Color("e74c3c"), 16)
	k.cyl(0, 0, 0.15, 6, 7.3, Color("2d3436"), 12)
	k.person(0, 0, 5)


func _flume(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.box(0.02, 0.02, w - 0.02, dp - 0.02, 0, 1, Color("78b04f"))
	var bank: Array = []
	var water: Array = []
	for i in 64:
		var ang := TAU * i / 64.0
		var q := RidePaths.flume_at(w, dp, ang)
		bank.append(Vector3(q.x, 1.0, q.y))
		water.append(Vector3(q.x, 3.2, q.y))
	k.tube(bank, 0.2, Color("795548"), 8, true, 0.2)
	k.tube(water, 0.15, d.color.lightened(0.15), 8, true, 0.08)
	# Rochers et sapins autour
	for i in 6:
		var q := Vector2(k.rng.randf_range(0.2, w - 0.2), k.rng.randf_range(0.2, dp - 0.2))
		var on_path := false
		for j in 32:
			if RidePaths.flume_at(w, dp, TAU * j / 32.0).distance_to(q) < 0.35:
				on_path = true
		if on_path or absf(q.x - w * 0.5) < 0.8 and absf(q.y - dp * 0.5) < 0.65:
			continue
		k.cyl(q.x, q.y, 0.03, 0, 6, Color("6d4c41"), 6)
		k.frustum(q.x, q.y, 0.14, 0.0, 5, 24, Color("2e7d4f"), 7)


func _flume_mountain(k) -> void:
	var d: BuildingData = k.d
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var ra: float = k.w * 0.4
	var rb: float = k.dp * 0.36
	# Montagne rocheuse facettée, tunnel, toboggan de descente
	k.frustum(ca, cb, 0.78, 0.5, 0, 24, Color("8d6e63"), 7)
	k.frustum(ca, cb, 0.55, 0.06, 24, 46, Color("6d4c41"), 6)
	k.ball(ca - 0.2, cb + 0.35, 22, 0.15, Color("2ecc71").darkened(0.2), 7)
	k.ball(ca + 0.25, cb + 0.3, 28, 0.13, Color("27ae60"), 7)
	k.box(ca - 0.18, cb + 0.55, ca + 0.18, cb + 0.75, 2, 14, Color("2d2420"))
	var chute: Array = []
	for i in 9:
		var kk := i / 8.0
		chute.append(Vector3(lerpf(ca + 0.55, ca + ra, kk), lerpf(26, 4, kk), lerpf(cb, cb + rb * 0.3, kk)))
	k.tube(chute, 0.1, Color("795548"), 8, false, 0.4)
	k.tube(chute.map(func(p: Vector3) -> Vector3: return p + Vector3(0, 1.5, 0)), 0.07, d.color.lightened(0.3), 6, false, 0.2)


func _log(k) -> void:
	var d: BuildingData = k.d
	var lg: MeshInstance3D = k.cyl(0, 0, 0.1, 0, 0.44 * VPX, Color("a0703c"), 10)
	lg.rotation.z = PI * 0.5
	lg.position = Vector3(0, 4.0 / VPX, 0)
	k.box(-0.15, -0.07, 0.15, 0.07, 6, 7, Color("7a5230"))
	k.person(-0.07, 0, 5)
	k.person(0.07, 0, 5)


func _coaster(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza(Color("d6cdb8"))
	var tr := RidePaths.coaster(d.id, w, dp, d.height)
	var pts: Array[Vector2] = tr.pts
	var hs: Array[float] = tr.hs
	var n := pts.size()
	var spine: Array = []
	var ra: Array = []
	var rb: Array = []
	for i in n:
		var q := pts[i]
		var tng := (pts[(i + 1) % n] - pts[(i - 1 + n) % n]).normalized()
		var nrm := Vector2(-tng.y, tng.x)
		spine.append(Vector3(q.x, hs[i], q.y))
		ra.append(Vector3(q.x + nrm.x * 0.06, hs[i] + 3.5, q.y + nrm.y * 0.06))
		rb.append(Vector3(q.x - nrm.x * 0.06, hs[i] + 3.5, q.y - nrm.y * 0.06))
		# Traverses
		if i % 2 == 0:
			k.beam(Vector3(q.x + nrm.x * 0.08, hs[i] + 2.5, q.y + nrm.y * 0.08), Vector3(q.x - nrm.x * 0.08, hs[i] + 2.5, q.y - nrm.y * 0.08), 0.025, d.color.darkened(0.45))
		# Supports en treillis
		if i % 3 == 0 and hs[i] > 6.0:
			var o := Vector2(nrm.x, nrm.y) * 0.07
			k.beam(Vector3(q.x + o.x, 0, q.y + o.y), Vector3(q.x, hs[i], q.y), 0.035, STEEL)
			k.beam(Vector3(q.x - o.x, 0, q.y - o.y), Vector3(q.x, hs[i], q.y), 0.035, STEEL_D)
			var steps := int(hs[i] / 12.0)
			for s in steps:
				var y0 := hs[i] * s / maxf(1, steps)
				var y1 := hs[i] * (s + 1) / maxf(1, steps)
				var kk0 := 1.0 - y0 / hs[i]
				var kk1 := 1.0 - y1 / hs[i]
				k.beam(Vector3(q.x + o.x * kk0, y0, q.y + o.y * kk0), Vector3(q.x - o.x * kk1, y1, q.y - o.y * kk1), 0.015, STEEL)
	k.tube(spine, 0.045, d.color.darkened(0.25), 6, true)
	k.tube(ra, 0.016, Color("dfe6e9"), 5, true)
	k.tube(rb, 0.016, Color("dfe6e9"), 5, true)
	if d.art == &"looping":
		# Looping vertical le long de a, sur l'avant
		var la := w * 0.5
		var lb := dp - 0.35
		var R := 0.8
		var ring: Array = []
		for i in 33:
			var a := TAU * i / 32.0
			ring.append(Vector3(la + cos(a) * R, (9.0 / 39.19 + R + sin(a) * R) * 39.19, lb + sin(a * 0.5) * 0.12))
		k.tube(ring, 0.05, d.color.lightened(0.1), 6, false)
		k.beam(Vector3(la - 0.3, 0, lb), Vector3(la - 0.2, 9 + R * 39.19, lb), 0.06, STEEL_D)
		k.beam(Vector3(la + 0.3, 0, lb), Vector3(la + 0.2, 9 + R * 39.19, lb), 0.06, STEEL)


func _coaster_station(k) -> void:
	var d: BuildingData = k.d
	var sa: float = k.w * 0.5
	var dp: float = k.dp
	k.box(sa - 0.6, dp - 0.75, sa + 0.6, dp - 0.1, 0, 4, Color("bdc3c7"))
	k.box(sa - 0.45, dp - 0.75, sa + 0.45, dp - 0.6, 4, 13, Color("dfe6e9"))
	for s in [-0.55, 0.55]:
		k.cyl(sa + s, dp - 0.15, 0.025, 4, 14, STEEL_D, 6)
		k.cyl(sa + s, dp - 0.75, 0.025, 4, 14, STEEL_D, 6)
	k.box(sa - 0.65, dp - 0.85, sa + 0.65, dp, 14, 17, d.color)
	for i in 6:
		if i % 2 == 0:
			k.box(sa - 0.65 + i * 0.2167, dp - 0.005, sa - 0.65 + (i + 1) * 0.2167, dp + 0.01, 14, 17, d.accent)
	k.gable(sa - 0.6, dp - 0.85, sa + 0.6, dp, 17, 25, d.color)


func _coaster_car(k) -> void:
	var d: BuildingData = k.d
	var col := d.accent.darkened(0.12)
	k.box(-0.13, -0.09, 0.13, 0.09, 1, 3, DARK)
	k.box(-0.12, -0.085, 0.12, 0.085, 3, 8, col)
	k.box(-0.09, -0.07, 0.06, 0.07, 6, 8.3, DARK)
	k.person(-0.03, 0, 5)


func _coaster_lead(k) -> void:
	var d: BuildingData = k.d
	var col := d.accent
	k.box(-0.13, -0.09, 0.1, 0.09, 1, 3, DARK)
	k.box(-0.12, -0.085, 0.08, 0.085, 3, 8, col)
	var nose: MeshInstance3D = k.cyl(0.1, 0, 0.085, 3, 8, col.lightened(0.1), 10)
	nose.scale = Vector3(0.9, 1, 1)
	k.ball(0.17, 0, 5.5, 0.02, BULB, 6)
	k.box(-0.09, -0.07, 0.04, 0.07, 6, 8.3, DARK)
	k.person(-0.04, 0, 5)


# =====================================================================================
# Attractions à mouvement (pendule, tours)
# =====================================================================================

func _ship(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var pv := 54.0
	for side in [-0.32, 0.32]:
		for s in [-1.0, 1.0]:
			k.beam(Vector3(ca + s * 1.1, 0, cb + side), Vector3(ca, pv, cb + side * 0.7), 0.08, STEEL if side > 0 else STEEL_D)
	k.beam(Vector3(ca, pv, cb - 0.25), Vector3(ca, pv, cb + 0.25), 0.07, DARK, null, true)
	var ang := sin(k.t * TAU) * 0.95 if k.on else 0.0
	var sw: Node3D = k.group(ca, cb, pv)
	sw.rotation.z = ang
	var arm_len := 31.0
	for s in [-0.36, 0.36]:
		k.beam(Vector3(0, 0, -0.18), Vector3(s, -arm_len, -0.18), 0.03, Color("bdc3c7"), sw)
		k.beam(Vector3(0, 0, 0.18), Vector3(s, -arm_len, 0.18), 0.03, Color("bdc3c7"), sw)
	# Coque en bois : fond étroit, bordages, rambarde
	var hull_g: Node3D = k.group(0, 0, -36, sw)
	hull_g.scale = Vector3(1.15, 1.25, 1.5)
	k.box(-0.85, -0.12, 0.85, 0.12, -2, 3, d.color.darkened(0.15), hull_g)
	k.box(-1.0, -0.2, 1.0, 0.2, 3, 9, d.color, hull_g)
	k.box(-1.1, -0.17, -0.9, 0.17, 6, 12, d.color, hull_g)
	k.box(0.9, -0.17, 1.1, 0.17, 6, 12, d.color, hull_g)
	k.box(-1.02, -0.21, 1.02, 0.21, 8.5, 10, d.accent, hull_g)
	for i in 3:
		k.box(-0.98, 0.2, 0.98, 0.205, 4 + i * 1.6, 4.6 + i * 1.6, d.color.darkened(0.3), hull_g)
	for i in 7:
		k.person(-0.75 + i * 0.25, 0.08, 6, Color.TRANSPARENT, hull_g)
		k.person(-0.75 + i * 0.25, -0.08, 6, Color.TRANSPARENT, hull_g)
	# Mât, voile, pavillon
	k.beam(Vector3(0, 9, 0), Vector3(0, 42, 0), 0.03, Color("5d4037"), hull_g, true)
	k.box(-0.005, -0.22, 0.005, 0.22, 20, 38, d.accent, hull_g)
	k.box(-0.005, 0.0, 0.005, 0.12, 40, 45, DARK, hull_g)
	k.ball(-1.12, 0, 13, 0.05, GOLD, 6, hull_g)


func _drop_tower(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var H := clampf(90.0 * d.height / 40.0, 90.0, 150.0)
	k.box(ca - 0.75, cb - 0.75, ca + 0.75, cb + 0.75, 1, 7, Color("b2bec3"))
	k.fence(6.0, d.accent, 0.04)
	# Mât en treillis (4 montants + croisillons)
	var s := 0.16
	for c in [Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)]:
		k.beam(Vector3(ca + c.x, 7, cb + c.y), Vector3(ca + c.x * 0.65, H, cb + c.y * 0.65), 0.045, d.color.darkened(0.15))
	var steps := int(H / 12.0)
	for i in steps:
		var h0 := 7.0 + (H - 7.0) * i / steps
		var h1 := 7.0 + (H - 7.0) * (i + 1) / steps
		var k0 := lerpf(1.0, 0.65, float(i) / steps)
		var k1 := lerpf(1.0, 0.65, float(i + 1) / steps)
		k.beam(Vector3(ca - s * k0, h0, cb + s * k0), Vector3(ca + s * k1, h1, cb + s * k1), 0.018, d.color)
		k.beam(Vector3(ca + s * k0, h0, cb - s * k0), Vector3(ca + s * k1, h1, cb + s * k1), 0.018, d.color)
	k.box(ca - 0.3, cb - 0.3, ca + 0.3, cb + 0.3, H, H + 10, d.accent)
	k.ball(ca, cb, H + 15, 0.05, Color("ff7675"), 6)
	# Nacelle annulaire qui monte lentement et retombe d'un coup
	var ride_h := 14.0
	if k.on:
		var cyc: float = k.t
		ride_h = lerpf(14.0, H - 18.0, smoothstep(0.0, 0.7, cyc)) if cyc < 0.75 else lerpf(H - 18.0, 14.0, pow((cyc - 0.75) / 0.25, 2.0))
	k.cyl(ca, cb, 0.5, ride_h, ride_h + 8, d.accent, 20)
	k.cyl(ca, cb, 0.52, ride_h + 6, ride_h + 8, d.accent.darkened(0.25), 20)
	for i in 10:
		var a := TAU * i / 10.0
		var px := ca + cos(a) * 0.55
		var pz := cb + sin(a) * 0.55
		k.person(px, pz, ride_h - 4)
		k.box(px - 0.05, pz - 0.05, px + 0.05, pz + 0.05, ride_h - 5, ride_h - 3, WHITE)


func _catapult(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var H := 120.0
	k.box(ca - 0.45, cb - 0.45, ca + 0.45, cb + 0.45, 1, 5, Color("b2bec3"))
	k.fence(6.0, d.accent, 0.04)
	var tops := []
	for fa in [0.35, k.w - 0.35]:
		var tip := Vector3(fa + (ca - fa) * 0.25, H, cb)
		tops.append(tip)
		for c in [Vector2(-0.1, -0.1), Vector2(0.1, -0.1), Vector2(0.1, 0.1), Vector2(-0.1, 0.1)]:
			k.beam(Vector3(fa + c.x, 0, cb + c.y), tip + Vector3(c.x * 0.4, 0, c.y * 0.4), 0.04, d.color.darkened(0.2))
		for i in 10:
			var h0 := H * i / 10.0
			var h1 := H * (i + 1) / 10.0
			var x0: float = lerpf(fa, tip.x, float(i) / 10.0)
			var x1: float = lerpf(fa, tip.x, float(i + 1) / 10.0)
			k.beam(Vector3(x0 - 0.1, h0, cb), Vector3(x1 + 0.08, h1, cb), 0.015, d.color)
		k.ball(tip.x, tip.z, H + 4, 0.05, Color("ff7675"), 6)
	var ride_h := 10.0
	if k.on:
		var ph: float = k.t
		if ph >= 0.15:
			var kk := (ph - 0.15) / 0.85
			ride_h = 10.0 + (H - 30.0) * absf(sin(kk * PI * 2.5)) * exp(-kk * 2.2)
	var pod_h := ride_h + 9.0
	for tp in tops:
		k.beam(tp, Vector3(ca, pod_h, cb), 0.015, DARK, null, true)
	k.cyl(ca, cb, 0.3, 5, 9, Color("636e72"), 12)
	k.ball(ca, cb, pod_h, 0.26, d.accent, 14)
	k.box(ca - 0.16, cb + 0.15, ca + 0.16, cb + 0.22, pod_h - 2, pod_h + 4, Color("dff9fb"))
	k.person(ca - 0.07, cb + 0.12, pod_h - 3)
	k.person(ca + 0.07, cb + 0.12, pod_h - 3)


func _observation(k) -> void:
	var d: BuildingData = k.d
	k.plaza()
	var ca: float = k.w * 0.5
	var cb: float = k.dp * 0.5
	var H := 120.0
	k.cyl(ca, cb, 0.6, 1, 8, Color("b2bec3"), 20)
	k.cyl(ca, cb, 0.15, 8, H, Color("ecf0f1"), 12)
	for i in 6:
		k.cyl(ca, cb, 0.165, 20 + i * 16, 21.5 + i * 16, d.color, 12)
	k.cone(ca, cb, 0.32, 0.02, H, H + 14, [d.color, d.accent], 10)
	k.ball(ca, cb, H + 16, 0.04, Color("ff7675"), 6)
	# Cabine vitrée qui tourne en montant
	var ride_h := lerpf(12.0, H - 20.0, 0.5 - 0.5 * cos(k.t * TAU)) if k.on else 12.0
	var cab: Node3D = k.group(ca, cb, 0)
	cab.rotation.y = k.t * TAU * 1.5
	k.cyl(0, 0, 0.56, ride_h, ride_h + 4, d.color, 20, cab)
	k.cyl(0, 0, 0.52, ride_h + 4, ride_h + 14, Color(0.7, 0.9, 1.0), 20, cab)
	k.cyl(0, 0, 0.56, ride_h + 14, ride_h + 16, d.color.lightened(0.1), 20, cab)
	for i in 6:
		var a := TAU * i / 6.0
		k.person(cos(a) * 0.42, sin(a) * 0.42, ride_h + 4, Color.TRANSPARENT, cab)
		k.box(cos(a) * 0.52 - 0.01, sin(a) * 0.52 - 0.01, cos(a) * 0.52 + 0.01, sin(a) * 0.52 + 0.01, ride_h + 4, ride_h + 14, d.color, cab)


# =====================================================================================
# Bâtiments-attractions (châteaux, cinéma, toboggans)
# =====================================================================================

func _castle(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	var h := 32.0 + w * 4.0
	var a0 := 0.3
	var b0 := 0.3
	var a1 := w - 0.3
	var b1 := dp - 0.3
	k.plaza(Color("e8dcc0"))
	k.box(a0, b0, a1, b1, 0, h, d.color)
	# Rangs de briques en relief
	for i in range(1, int(h / 8.0)):
		var hh := i * 8.0
		k.box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, hh, hh + 0.8, d.color.darkened(0.1))
	# Créneaux
	var n := int(w * 3)
	for i in n:
		if i % 2 == 0:
			var a := a0 + (a1 - a0) * i / n
			k.box(a, b1 - 0.12, a + (a1 - a0) / n, b1, h, h + 6, d.color)
			k.box(a, b0, a + (a1 - a0) / n, b0 + 0.12, h, h + 6, d.color)
	var m := int(dp * 3)
	for i in m:
		if i % 2 == 0:
			var b := b0 + (b1 - b0) * i / m
			k.box(a1 - 0.12, b, a1, b + (b1 - b0) / m, h, h + 6, d.color)
			k.box(a0, b, a0 + 0.12, b + (b1 - b0) / m, h, h + 6, d.color)
	# Porte et fenêtres
	var dm := (a0 + a1) * 0.5
	k.box(dm - 0.3, b1, dm + 0.3, b1 + 0.02, 0, 20, DARK)
	k.cyl(dm, b1 + 0.005, 0.3, 14, 20, DARK, 12).scale = Vector3(1, 1, 0.05)
	for i in 4:
		k.box(dm - 0.22 + i * 0.15 - 0.01, b1 + 0.02, dm - 0.22 + i * 0.15 + 0.01, b1 + 0.03, 1, 22, Color("7f8c8d"))
	for i in 2:
		k.window_b(b1, a0 + 0.3 + i * (a1 - a0 - 0.9), h * 0.55, 0.25, 8, Color("ffeaa7"))
		k.window_a(a1, b0 + 0.3 + i * (b1 - b0 - 0.8), h * 0.55, 0.25, 8, Color("ffeaa7"))
	# Arc-en-ciel au-dessus de la porte
	var cols := [Color("ff7675"), Color("fdcb6e"), Color("55efc4"), Color("74b9ff")]
	for i in 4:
		var r := 0.5 - i * 0.06
		var arc: Array = []
		for j in 13:
			var tt := PI * j / 12.0
			arc.append(Vector3(dm + cos(tt) * r, 21 + sin(tt) * r * 30.0, b1 + 0.03))
		k.tube(arc, 0.025, cols[i], 5)
	# Tours d'angle et toits pointus
	var corners := [Vector2(a0, b0), Vector2(a1, b0), Vector2(a0, b1), Vector2(a1, b1)]
	var roofs := [d.accent, Color("74b9ff"), Color("55efc4"), Color("a29bfe")]
	var flags := [Color("e74c3c"), Color("fdcb6e"), Color("0984e3"), Color("00b894")]
	for i in 4:
		var q: Vector2 = corners[i]
		k.cyl(q.x, q.y, 0.3, 0, h + 16, d.color.lightened(0.08), 14)
		k.cyl(q.x, q.y, 0.32, h + 14, h + 17, d.color.darkened(0.15), 14)
		k.cone(q.x, q.y, 0.37, 0.01, h + 17, h + 40, [roofs[i], roofs[i].lightened(0.3)], 10)
		k.beam(Vector3(q.x, h + 40, q.y), Vector3(q.x, h + 50, q.y), 0.012, DARK, null, true)
		k.box(q.x, q.y - 0.005, q.x + 0.18, q.y + 0.005, h + 44, h + 50, flags[i])
	# Guirlande de fanions sur la façade
	for i in 10:
		var a := lerpf(a0, a1, (i + 0.5) / 10.0)
		var hh := h + 12 - sin(PI * (i + 0.5) / 10.0) * 6.0
		k.box(a - 0.05, b1 + 0.05, a + 0.05, b1 + 0.06, hh - 5, hh, cols[i % 4])
	# Toboggan jaune qui descend du rempart
	var tube: Array = []
	for i in 13:
		var kk := i / 12.0
		tube.append(Vector3(lerpf(a1 - 0.5, a1 - 0.05, kk) + sin(kk * PI) * 0.12, lerpf(h - 4, 2, kk), lerpf(b1, b1 + 0.28, kk)))
	k.tube(tube, 0.08, Color("fdcb6e"), 8, false, 0.5)


func _haunted(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.box(0.02, 0.02, w - 0.02, dp - 0.02, 0, 1, Color("4b5320"))
	var a0 := 0.4
	var b0 := 0.3
	var a1 := w - 0.5
	var b1 := dp - 0.9
	var wh := 34.0
	var wall := d.color
	var tilt: Node3D = k.group(0, 0, 0)
	tilt.rotation.z = 0.025
	k.box(a0, b0, a1, b1, 0, wh, wall, null)
	for i in range(1, 6):
		k.box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, i * wh / 6.0, i * wh / 6.0 + 0.8, wall.darkened(0.3))
	var dm := (a0 + a1) * 0.5
	k.box(dm - 0.2, b1, dm + 0.2, b1 + 0.02, 0, 15, Color("1e1e1e"))
	k.box(dm - 0.3, b1, dm + 0.3, b1 + 0.2, 0, 2, Color("636e72"))
	for i in 3:
		var aa := lerpf(a0 + 0.2, a1 - 0.45, i / 2.0)
		if absf(aa + 0.12 - dm) < 0.3:
			continue
		k.window_b(b1, aa, 18, 0.24, 9, Color("f9e79f"))
		k.window_b(b1, aa, 5, 0.24, 7, Color("6c5ce7"))
		k.beam(Vector3(aa - 0.04, 7, b1 + 0.05), Vector3(aa + 0.28, 12, b1 + 0.05), 0.03, Color("8d6e63"))
	k.window_a(a1, (b0 + b1) * 0.5 - 0.15, 18, 0.3, 9, Color("f9e79f"))
	k.gable(a0 - 0.1, b0 - 0.1, a1 + 0.1, b1 + 0.1, wh, wh + 26, d.accent.darkened(0.45))
	var ta := a1 - 0.05
	var tb := b0 + 0.35
	k.cyl(ta, tb, 0.32, 0, wh + 22, wall.lightened(0.05), 10)
	k.ball(ta - 0.1, tb + 0.28, wh + 12, 0.05, Color("f9e79f"), 6)
	k.cone(ta, tb, 0.4, 0.01, wh + 22, wh + 52, [d.accent.darkened(0.35), d.accent.darkened(0.5)], 8)
	# Arbre mort, tombes, grille
	var ra := 0.25
	var rb := dp - 0.3
	k.beam(Vector3(ra, 0, rb), Vector3(ra + 0.02, 28, rb), 0.06, Color("3e2723"))
	k.beam(Vector3(ra + 0.02, 18, rb), Vector3(ra - 0.2, 28, rb), 0.035, Color("3e2723"))
	k.beam(Vector3(ra + 0.02, 22, rb), Vector3(ra + 0.22, 34, rb - 0.05), 0.03, Color("3e2723"))
	for i in 3:
		var ga := 0.8 + i * 0.55
		var gb := dp - 0.35 + (i % 2) * 0.12
		k.box(ga - 0.08, gb - 0.03, ga + 0.08, gb + 0.03, 0, 8, Color("95a5a6"))
		k.cyl(ga, gb, 0.08, 7, 9, Color("95a5a6"), 8).rotation.x = PI * 0.5
	for i in 13:
		var a := lerpf(0.1, w - 0.1, i / 12.0)
		k.beam(Vector3(a, 0, dp - 0.05), Vector3(a, 10, dp - 0.05), 0.015, DARK)
	k.beam(Vector3(0.1, 8, dp - 0.05), Vector3(w - 0.1, 8, dp - 0.05), 0.015, DARK)
	# Chauves-souris
	for i in 3:
		var ang := TAU * i / 3.0
		var bp := Vector3(ta + cos(ang) * 0.5, wh + 44 + i * 3, tb + sin(ang) * 0.5)
		k.box(bp.x - 0.1, bp.z - 0.01, bp.x + 0.1, bp.z + 0.01, bp.y, bp.y + 1, Color("1e1e1e"))


func _cinema(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza()
	var a0 := 0.15
	var b0 := 0.15
	var a1 := w - 0.15
	var b1 := dp - 0.25
	var h := 34.0
	k.box(a0, b0, a1, b1, 0, h, d.color)
	k.box(a0 - 0.03, b0 - 0.03, a1 + 0.03, b1 + 0.03, h, h + 3, d.color.darkened(0.3))
	# Bandeau rouge, affiches, marquise lumineuse
	k.box(a0 - 0.01, b0 - 0.01, a1 + 0.01, b1 + 0.01, h - 7, h - 3, d.accent)
	var dm := w * 0.5
	k.door_b(b1, dm - 0.25, 0.5, 14, Color("1e272e"))
	for s in [-1.0, 1.0]:
		k.box(dm + s * 0.75 - 0.13, b1, dm + s * 0.75 + 0.13, b1 + 0.02, 5, 18, Color("feca57"))
		k.box(dm + s * 0.75 - 0.1, b1 + 0.005, dm + s * 0.75 + 0.1, b1 + 0.025, 7, 16, [Color("6c5ce7"), Color("e84393")][int(s > 0)])
	k.box(dm - 0.7, b1, dm + 0.7, b1 + 0.18, 21, 29, DARK)
	k.box(dm - 0.72, b1 + 0.17, dm + 0.72, b1 + 0.19, 20, 30, DARK.lightened(0.1))
	k.bulbs(Vector3(dm - 0.7, 30, b1 + 0.19), Vector3(dm + 0.7, 30, b1 + 0.19), 10, 0.0)
	k.bulbs(Vector3(dm - 0.7, 20, b1 + 0.19), Vector3(dm + 0.7, 20, b1 + 0.19), 10, 0.0)
	k.box(dm - 0.25, b1 + 0.19, dm + 0.25, b1 + 0.2, 22, 28, Color("feca57"))
	# Grande enseigne « 4D » sur le toit, visible de partout
	k.box(dm - 0.45, (b0 + b1) * 0.5 - 0.04, dm + 0.45, (b0 + b1) * 0.5 + 0.04, h + 3, h + 20, Color("feca57"))
	k.box(dm - 0.4, (b0 + b1) * 0.5 - 0.05, dm + 0.4, (b0 + b1) * 0.5 + 0.05, h + 5, h + 18, d.accent)
	for i in 2:
		k.box(dm - 0.28 + i * 0.32, (b0 + b1) * 0.5 - 0.06, dm - 0.04 + i * 0.32, (b0 + b1) * 0.5 + 0.06, h + 8, h + 15, Color("fff3a8"))
	# Affiches sur les côtés
	for i in int(dp):
		k.box(a1, b0 + 0.25 + i, a1 + 0.02, b0 + 0.6 + i, 8, 22, [Color("6c5ce7"), Color("e84393"), Color("00b894")][i % 3])
		k.box(a0 - 0.02, b0 + 0.25 + i, a0, b0 + 0.6 + i, 8, 22, [Color("00b894"), Color("6c5ce7"), Color("e84393")][i % 3])
	# Projecteurs sur le toit
	for s in [-0.5, 0.5]:
		k.cyl(dm + s, (b0 + b1) * 0.5, 0.08, h + 3, h + 8, STEEL_D, 8)


func _slides(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.plaza(Color("dfe6e9"))
	k.box(0.1, dp - 1.3, w - 0.1, dp - 0.1, 0, 4, Color("ecf0f1"))
	k.box(0.25, dp - 1.15, w - 0.25, dp - 0.25, 0, 4.4, Color("48dbfb"))
	for i in 8:
		var q := Vector2(k.rng.randf_range(0.4, w - 0.4), k.rng.randf_range(dp - 1.0, dp - 0.4))
		k.box(q.x - 0.07, q.y - 0.01, q.x + 0.07, q.y + 0.01, 4.4, 4.7, Color("bff3ff"))
	# Tour de départ
	var ta := 0.7
	var tb := 0.7
	k.box(ta - 0.5, tb - 0.5, ta + 0.5, tb + 0.5, 0, 56, Color("dfe6e9"))
	for i in 4:
		k.box(ta - 0.55, tb - 0.55, ta + 0.55, tb + 0.55, 12 + i * 14, 14 + i * 14, d.accent)
	k.pyramid(ta - 0.6, tb - 0.6, ta + 0.6, tb + 0.6, 56, 70, d.color, d.accent)
	# Trois toboggans colorés qui serpentent vers la piscine
	var cols := [Color("e74c3c"), Color("f1c40f"), Color("2ecc71")]
	for s in 3:
		var tube: Array = []
		for i in 25:
			var kk := i / 24.0
			var a := lerpf(ta + 0.3, 0.6 + s * (w - 1.2) / 2.0, kk) + sin(kk * PI * (2 + s)) * 0.5
			var b := lerpf(tb + 0.3, dp - 0.9, kk)
			tube.append(Vector3(a, lerpf(54.0 - s * 6, 6, kk), b))
		k.tube(tube, 0.09, cols[s], 8, false, 0.6)
		# Poteaux
		for i in range(4, 24, 5):
			var p: Vector3 = tube[i]
			k.beam(Vector3(p.x, 0, p.z), Vector3(p.x, p.y - 2, p.z), 0.03, STEEL)
