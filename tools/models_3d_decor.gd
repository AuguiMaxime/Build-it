extends RefCounted
## Modèles 3D low-poly du décor (lot 3) : fontaines, arche, statue, jardin japonais,
## rochers et décors à thème. Même principe que tools/models_3d.gd.
## Restent dessinés en code : arbres, haies, fleurs, enclos, bassin et lampadaire
## (lumière de nuit animée), pour rester cohérents avec la végétation.

const WHITE := Color("fdfdfd")
const DARK := Color("2d3436")
const VPX := 39.19
const Nature := preload("res://tools/models_3d_nature.gd")
var _nature = Nature.new()


func spec(d: BuildingData) -> Dictionary:
	match d.art:
		&"fountain":
			var r := minf(d.size.x, d.size.y) * 0.46
			return {"build": _fountain, "frames": 8, "fps": 8.0 * 1.1, "rots": [0, 0, 0, 0], "tall": 60.0 + r * 9.0}
		&"arch":
			return {"build": _arch, "rots": [0, 1, 0, 1], "tall": 60}
		&"statue":
			return {"build": _statue, "tall": 100}
		&"garden":
			return {"build": _garden, "tall": 40}
		&"rocks":
			return {"build": _rocks, "tall": 25}
		&"th_mast":
			return {"build": _th_mast, "tall": 65}
		&"th_treasure":
			return {"build": _th_treasure, "tall": 30}
		&"th_cactus":
			return {"build": _th_cactus, "tall": 55}
		&"th_wagon":
			return {"build": _th_wagon, "tall": 40}
		&"th_rocket":
			return {"build": _th_rocket, "rots": [0, 0, 0, 0], "tall": 70}
		&"th_planet":
			return {"build": _th_planet, "rots": [0, 0, 0, 0], "tall": 55}
		&"th_mushroom":
			return {"build": _th_mushroom, "tall": 45}
		&"th_tower":
			return {"build": _th_tower, "tall": 80}
	return _nature.spec(d)


func _fountain(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	var t: float = k.t
	var ca := w * 0.5
	var cb := dp * 0.5
	var r := minf(w, dp) * 0.46
	k.plaza(Color("e5e0d5"))
	k.cyl(ca, cb, r, 0, 7, d.color, 28)
	k.cyl(ca, cb, r + 0.02, 6, 8.5, d.color.lightened(0.3), 28)
	k.cyl(ca, cb, r * 0.88, 7, 8.8, d.accent.darkened(0.15), 28)
	# Vasque intermédiaire et pied
	k.cyl(ca, cb, r * 0.18, 8, 20, d.color.lightened(0.1), 14)
	k.frustum(ca, cb, r * 0.22, r * 0.42, 17, 24, d.color, 20)
	k.cyl(ca, cb, r * 0.36, 23, 24.6, d.accent, 20)
	k.cyl(ca, cb, r * 0.08, 24, 32, d.color.lightened(0.1), 10)
	var jet_h := 18.0 + r * 9.0
	# Gerbes d'eau en arc (gouttes qui avancent avec l'animation)
	var drop := d.accent.lightened(0.45)
	for i in 12:
		var a := i * TAU / 12.0
		for j in 4:
			var ph := fmod(t + i * 0.07 + j * 0.25, 1.0)
			var dist := 0.08 + ph * r * 0.55
			var hh := 32.0 + sin(ph * PI) * jet_h * 0.5 - ph * 22.0
			k.ball(ca + cos(a) * dist, cb + sin(a) * dist, hh, 0.035 - ph * 0.012, drop, 5)
	k.cyl(ca, cb, 0.03, 32, 32 + jet_h, Color("e8f8ff"), 8)
	k.ball(ca, cb, 32 + jet_h, 0.05 + 0.015 * sin(t * TAU), Color("e8f8ff"), 8)
	# Ronds dans l'eau du bassin
	for i in 3:
		var ph := fmod(t + i / 3.0, 1.0)
		var a := i * 2.1
		var ring: Array = []
		var rr := 0.05 + ph * 0.18
		for s in 13:
			var u := TAU * s / 12.0
			ring.append(Vector3(ca + cos(a) * r * 0.62 + cos(u) * rr, 8.9, cb + sin(a) * r * 0.62 + sin(u) * rr))
		k.tube(ring, 0.008, Color(1, 1, 1).lerp(d.accent, ph * 0.8), 3)


func _arch(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var green := Color("27ae60")
	for a in [0.25, w - 0.25]:
		k.box(a - 0.08, 0.42, a + 0.08, 0.58, 0, 30, d.color)
		k.box(a - 0.1, 0.4, a + 0.1, 0.6, 0, 3, d.color.darkened(0.15))
		for j in 4:
			k.ball(a + 0.09, 0.5 + (j % 2) * 0.04 - 0.02, 5 + j * 7, 0.035, d.accent, 6)
			k.ball(a - 0.09, 0.5 - (j % 2) * 0.04 + 0.02, 8 + j * 7, 0.035, d.accent, 6)
	var pts: Array = []
	for i in 21:
		var kk := PI * i / 20.0
		pts.append(Vector3(lerpf(0.25, w - 0.25, 0.5 - cos(kk) * 0.5), 30 + sin(kk) * 16, 0.5))
	k.tube(pts, 0.05, green.darkened(0.1), 6)
	for i in 21:
		var q: Vector3 = pts[i]
		k.ball(q.x + sin(i * 1.7) * 0.03, 0.5 + cos(i * 2.3) * 0.06, q.y + cos(i) * 2.0, 0.055, green.darkened(0.05 * (i % 3)), 6)
		if i % 2 == 0:
			k.ball(q.x, 0.5 + (0.06 if i % 4 == 0 else -0.06), q.y + 2.5, 0.035, d.accent if i % 4 == 0 else WHITE, 6)


func _statue(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	var ca := w * 0.5
	var cb := dp * 0.5
	k.plaza(Color("e5e0d5"))
	k.box(ca - 0.7, cb - 0.7, ca + 0.7, cb + 0.7, 2, 6, Color("95a5a6"))
	k.box(ca - 0.45, cb - 0.45, ca + 0.45, cb + 0.45, 6, 26, d.color)
	k.box(ca - 0.5, cb - 0.5, ca + 0.5, cb + 0.5, 24, 27, d.color.lightened(0.1))
	k.box(ca - 0.25, cb + 0.45, ca + 0.25, cb + 0.47, 12, 19, d.accent.darkened(0.2))
	# Personnage doré : jambes, corps, tête, bras levé tenant une torche
	var g := d.accent
	var h := 27.0
	k.box(ca - 0.1, cb - 0.05, ca - 0.02, cb + 0.05, h, h + 16, g.darkened(0.15))
	k.box(ca + 0.02, cb - 0.05, ca + 0.1, cb + 0.05, h, h + 16, g.darkened(0.25))
	k.frustum(ca, cb, 0.14, 0.11, h + 13, h + 34, g, 10)
	k.ball(ca, cb, h + 40, 0.12, g.lightened(0.1), 10)
	k.beam(Vector3(ca + 0.12, h + 32, cb), Vector3(ca + 0.24, h + 56, cb + 0.03), 0.07, g, null, true)
	k.beam(Vector3(ca - 0.12, h + 31, cb), Vector3(ca - 0.2, h + 18, cb + 0.08), 0.06, g.darkened(0.1), null, true)
	k.frustum(ca + 0.25, cb + 0.03, 0.03, 0.06, h + 55, h + 62, g.darkened(0.2), 8)
	k.ball(ca + 0.25, cb + 0.03, h + 65, 0.07, Color("feca57"), 8)
	k.ball(ca + 0.25, cb + 0.03, h + 68, 0.04, Color("fff59d"), 6)


func _garden(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	var dp: float = k.dp
	k.box(0.05, 0.05, w - 0.05, dp - 0.05, 0, 1.5, Color("6d4c41"))
	k.box(0.1, 0.1, w - 0.1, dp - 0.1, 1.5, 2, Color("ecf0f1"))
	for i in 7:
		var b := 0.3 + i * (dp - 0.6) / 6.0
		k.box(0.2, b - 0.01, w * 0.5, b + 0.01, 2, 2.4, Color("bdc3c7"))
	# Bassin et pont rouge en arc
	var pa := w * 0.72
	var pb := dp * 0.6
	k.cyl(pa, pb, 0.78, 1.5, 3, Color("7f8c8d"), 24)
	k.cyl(pa, pb, 0.72, 2, 3.2, Color("0abde3"), 24)
	var bridge: Array = []
	for i in 11:
		var kk := PI * i / 10.0
		bridge.append(Vector3(pa, 3 + sin(kk) * 11, lerpf(pb - 0.85, pb + 0.85, i / 10.0)))
	k.tube(bridge, 0.1, d.accent, 4, false, 0.25)
	for s in [-0.1, 0.1]:
		var rail: Array = []
		for p: Vector3 in bridge:
			rail.append(p + Vector3(s, 4, 0))
		k.tube(rail, 0.012, d.accent.darkened(0.3), 4)
	# Pierres
	for q in [Vector2(0.5, 0.6), Vector2(1.2, 1.6), Vector2(0.8, 2.3)]:
		var st: MeshInstance3D = k.ball(q.x, q.y, 2, 0.13, Color("636e72"), 6)
		st.scale = Vector3(1, 0.6, 0.8)
	# Cerisiers en fleur
	for q in [Vector2(0.5, dp - 0.5), Vector2(w - 0.5, 0.5)]:
		k.cyl(q.x, q.y, 0.04, 0, 14, Color("6d4c41"), 6)
		k.ball(q.x, q.y, 18, 0.22, Color("e84393").lightened(0.25), 8)
		k.ball(q.x - 0.08, q.y + 0.05, 22, 0.16, Color("fd79a8"), 8)
		k.ball(q.x + 0.05, q.y - 0.05, 25, 0.1, Color("ffcce7"), 8)
	# Lanterne de pierre
	var la := w * 0.3
	k.box(la - 0.1, 0.4, la + 0.1, 0.6, 0, 18, Color("95a5a6"))
	k.box(la - 0.06, 0.6, la + 0.06, 0.61, 12, 17, Color("feca57"))
	k.pyramid(la - 0.2, 0.3, la + 0.2, 0.7, 18, 27, Color("7f8c8d"))


func _rocks(k) -> void:
	var d: BuildingData = k.d
	var lumps := [[0.36, 0.5, 0.2, 11.0], [0.62, 0.42, 0.17, 8.0], [0.55, 0.66, 0.13, 6.0]]
	var i := 0
	for l in lumps:
		var r: float = l[2]
		var hh: float = l[3]
		var m: MeshInstance3D = k.ball(l[0], l[1], 0, r, d.color.darkened(0.08 * i), 5)
		m.scale = Vector3(1, (hh / VPX) / r, 0.85)
		m.rotation.y = i * 0.9
		i += 1


func _th_mast(k) -> void:
	var d: BuildingData = k.d
	k.cyl(0.5, 0.5, 0.25, 0, 1, Color(0.3, 0.25, 0.2), 12)
	k.cyl(0.5, 0.5, 0.04, 0, 52, d.color, 8)
	k.box(0.5 - 0.02, 0.28, 0.5 + 0.02, 0.72, 39, 41, d.color.darkened(0.2))
	k.box(0.5 - 0.01, 0.5, 0.5 + 0.01, 0.92, 38, 52, d.accent)
	k.ball(0.5, 0.71, 47, 0.045, WHITE, 6)
	k.box(0.5 - 0.015, 0.64, 0.5 + 0.015, 0.78, 41.5, 42.5, WHITE)
	k.ball(0.5, 0.5, 54, 0.045, Color("f6c90e"), 6)


func _th_treasure(k) -> void:
	var d: BuildingData = k.d
	k.box(0.25, 0.3, 0.75, 0.7, 0, 9, d.color)
	k.box(0.25, 0.3, 0.75, 0.7, 9, 13, d.color.lightened(0.15))
	for a in [0.32, 0.68]:
		k.box(a - 0.02, 0.29, a + 0.02, 0.71, 0, 13.2, Color("d4a017"))
	k.box(0.47, 0.7, 0.53, 0.71, 7, 11, Color("d4a017"))
	for i in 5:
		k.cyl(0.32 + i * 0.09, 0.5 + (i % 2) * 0.08 - 0.04, 0.045, 13, 14 + (i % 2) * 2, d.accent, 8)
	k.ball(0.45, 0.48, 16, 0.05, Color("e84393"), 6)


func _th_cactus(k) -> void:
	var d: BuildingData = k.d
	k.cyl(0.5, 0.5, 0.35, 0, 1, d.accent, 16)
	k.cyl(0.5, 0.5, 0.08, 0, 38, d.color, 10)
	k.ball(0.5, 0.5, 38, 0.08, d.color, 10)
	# Bras gauche (vers -a) et droit (vers +b)
	k.beam(Vector3(0.5, 18, 0.5), Vector3(0.3, 18, 0.5), 0.11, d.color, null, true)
	k.cyl(0.3, 0.5, 0.055, 18, 30, d.color, 8)
	k.ball(0.3, 0.5, 30, 0.055, d.color, 8)
	k.beam(Vector3(0.5, 24, 0.5), Vector3(0.5, 24, 0.68), 0.1, d.color, null, true)
	k.cyl(0.5, 0.68, 0.05, 24, 33, d.color, 8)
	k.ball(0.5, 0.68, 33, 0.05, d.color, 8)
	k.ball(0.5, 0.5, 42, 0.04, Color("fd79a8"), 6)


func _th_wagon(k) -> void:
	var d: BuildingData = k.d
	var w: float = k.w
	k.box(0.2, 0.3, w - 0.2, 0.7, 4, 11, d.color)
	for a in [0.45, w - 0.45]:
		for b in [0.27, 0.73]:
			var wh: MeshInstance3D = k.cyl(a, b, 0.12, -0.8, 0.8, Color("5d4037"), 14)
			wh.rotation.x = PI * 0.5
			wh.position.y = 5.0 / VPX
			var hub: MeshInstance3D = k.cyl(a, b, 0.05, -1.2, 1.2, Color("d7ccc8"), 8)
			hub.rotation.x = PI * 0.5
			hub.position.y = 5.0 / VPX
	# Bâche en demi-tonneau avec arceaux
	var cover: MeshInstance3D = k.cyl(w * 0.5, 0.5, 0.21, -(w - 0.6) * 0.5 * VPX, (w - 0.6) * 0.5 * VPX, d.accent, 16)
	cover.rotation.z = PI * 0.5
	cover.position.y = 11.0 / VPX
	for j in 4:
		var a := lerpf(0.35, w - 0.35, j / 3.0)
		var hoop: MeshInstance3D = k.cyl(a, 0.5, 0.215, -0.6, 0.6, d.accent.darkened(0.2), 16)
		hoop.rotation.z = PI * 0.5
		hoop.position.y = 11.0 / VPX
	k.beam(Vector3(0.2, 6, 0.5), Vector3(-0.05, 3, 0.5), 0.03, Color("5d4037"))


func _th_rocket(k) -> void:
	var d: BuildingData = k.d
	k.cyl(0.5, 0.5, 0.38, 0, 2, Color("636e72"), 20)
	k.cyl(0.5, 0.5, 0.13, 4, 46, d.color, 14)
	k.frustum(0.5, 0.5, 0.13, 0.005, 46, 62, d.accent, 14)
	k.frustum(0.5, 0.5, 0.07, 0.1, 2, 5, DARK, 10)
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		var fin: MeshInstance3D = k.box(0.5 - 0.01, 0.5, 0.5 + 0.01, 0.5 + 0.12, 4, 18, d.accent)
		fin.position = k.L(0.5 + cos(a) * 0.17, 0.5 + sin(a) * 0.17, 10)
		fin.rotation.y = -a + PI * 0.5
	for i in 4:
		var a := i * TAU / 4.0 + PI * 0.25
		k.ball(0.5 + cos(a) * 0.12, 0.5 + sin(a) * 0.12, 32, 0.045, Color("74b9ff"), 6)
	k.ball(0.5, 0.5, 2, 0.08, Color(1, 0.6, 0.1), 8)


func _th_planet(k) -> void:
	var d: BuildingData = k.d
	k.box(0.35, 0.35, 0.65, 0.65, 0, 8, DARK)
	k.cyl(0.5, 0.5, 0.025, 8, 22, Color("b2bec3"), 6)
	k.ball(0.5, 0.5, 33, 0.24, d.color, 14)
	k.ball(0.43, 0.57, 38, 0.08, d.color.lightened(0.25), 8)
	var ring: Array = []
	var basis := Basis(Vector3(1, 0, -1).normalized(), 0.35)
	for s in 25:
		var u := TAU * s / 24.0
		var p := basis * Vector3(cos(u) * 0.42, 0, sin(u) * 0.42)
		ring.append(Vector3(0.5 + p.x, 33 + p.y * VPX, 0.5 + p.z))
	k.tube(ring, 0.025, d.accent, 4, false, 0.4)


func _th_mushroom(k) -> void:
	var d: BuildingData = k.d
	k.cyl(0.5, 0.5, 0.35, 0, 1, Color("6ab04c"), 16)
	k.cyl(0.5, 0.5, 0.2, 0, 17, d.accent, 14)
	k.box(0.43, 0.69, 0.57, 0.71, 0, 10, Color("8d6e4a"))
	k.ball(0.62, 0.71, 12, 0.03, Color("feca57"), 6)
	k.box(0.69, 0.43, 0.71, 0.55, 8, 13, Color("ffeaa7"))
	var cap: MeshInstance3D = k.ball(0.5, 0.5, 17, 0.38, d.color, 14)
	cap.scale = Vector3(1, 0.62, 1)
	for s in [[0.0, 0.0, 0.36], [0.25, 0.1, 0.27], [-0.2, 0.2, 0.25], [0.1, -0.25, 0.25], [-0.15, -0.15, 0.3], [0.22, 0.28, 0.15]]:
		var a: float = s[0]
		var b: float = s[1]
		var lift := sqrt(maxf(0.0, 0.38 * 0.38 - a * a - b * b)) * 0.62 * VPX
		k.ball(0.5 + a, 0.5 + b, 17 + lift, 0.045, WHITE, 6)


func _th_tower(k) -> void:
	var d: BuildingData = k.d
	k.cyl(0.5, 0.5, 0.3, 0, 40, d.color, 16)
	k.cyl(0.5, 0.5, 0.33, 38, 41, d.color.darkened(0.12), 16)
	k.frustum(0.5, 0.5, 0.36, 0.005, 41, 67, [d.accent][0], 14)
	k.cyl(0.5, 0.5, 0.012, 66, 75, DARK, 5)
	k.box(0.5 - 0.005, 0.5, 0.5 + 0.005, 0.68, 70, 75, Color("fd79a8"))
	k.box(0.45, 0.79, 0.55, 0.81, 22, 30, Color("ffeaa7"))
	k.box(0.43, 0.795, 0.57, 0.8, 21, 22, Color("fdfdfd"))
	k.box(0.45, 0.79, 0.55, 0.81, 3, 13, Color("8d6e4a"))
