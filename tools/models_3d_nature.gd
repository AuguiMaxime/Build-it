extends RefCounted
## VÃ©gÃ©tation en 3D low-poly : arbres (feuillu, sapin, bouleau), palmier, haie et
## massif de fleurs. Chaque Ã©lÃ©ment a plusieurs variantes ; le jeu en choisit une
## par emplacement (clÃ© "variants" du manifeste), pour que deux arbres voisins
## ne se ressemblent pas.

const VPX := 39.19
const N_TREE := 9 ## 3 feuillus, 3 sapins, 3 bouleaux (mÃªme rÃ©partition qu'en code)
const N_PALM := 3
const N_HEDGE := 3
const N_FLOWERS := 3


func spec(d: BuildingData) -> Dictionary:
	match d.art:
		&"tree":
			return {"build": _tree, "frames": N_TREE, "variants": true, "scale": 2, "rots": [0, 0, 0, 0], "tall": 75}
		&"palm":
			return {"build": _palm, "frames": N_PALM, "variants": true, "scale": 2, "rots": [0, 0, 0, 0], "tall": 70}
		&"hedge":
			return {"build": _hedge, "frames": N_HEDGE, "variants": true, "scale": 2, "rots": [0, 0, 0, 0], "tall": 30}
		&"flowers":
			return {"build": _flowers, "frames": N_FLOWERS, "variants": true, "scale": 2, "rots": [0, 0, 0, 0], "tall": 25}
	return {}


func _variant(k, n: int) -> int:
	return int(float(k.t) * n + 0.5) % n


## Boule de feuillage facettÃ©e, un peu Ã©crasÃ©e
func _leaf(k, a: float, b: float, h: float, r: float, col: Color, segs := 7) -> void:
	var m: MeshInstance3D = k.ball(a, b, h, r, col, segs)
	m.scale = Vector3(1, 0.85, 1)
	m.rotation.y = a * 7.0 + b * 3.0


func _tree(k) -> void:
	var d: BuildingData = k.d
	var v := _variant(k, N_TREE)
	match v % 3:
		1:
			_pine(k, v / 3)
			return
		2:
			_birch(k, v / 3)
			return
	var s := v / 3
	var kk := 1.0 + s * 0.1
	var g := d.color.lerp(Color("6aa845"), 0.6)
	if s == 2:
		g = g.lerp(Color("b5b83a"), 0.35)
	k.frustum(0.5, 0.5, 0.07 * kk, 0.045 * kk, 0, 24 * kk, Color("7a5234"), 7)
	# Deux branches qui partent du tronc
	k.beam(Vector3(0.5, 16 * kk, 0.5), Vector3(0.36, 26 * kk, 0.58), 0.035, Color("7a5234"), null, true)
	k.beam(Vector3(0.5, 18 * kk, 0.5), Vector3(0.62, 27 * kk, 0.42), 0.03, Color("7a5234"), null, true)
	var blobs := [[0.0, 0.0, 30.0, 0.25], [-0.17, 0.08, 27.0, 0.19], [0.17, -0.06, 28.0, 0.2],
		[0.04, 0.17, 26.0, 0.18], [-0.05, -0.16, 29.0, 0.18], [0.02, 0.0, 40.0, 0.19], [-0.1, 0.06, 37.0, 0.14]]
	var i := 0
	for bl in blobs:
		var col := g.darkened(0.08 * (i % 3)) if i < 5 else g.lightened(0.08)
		_leaf(k, 0.5 + bl[0] * kk, 0.5 + bl[1] * kk, bl[2] * kk, bl[3] * kk, col)
		i += 1
	# Quelques fruits ou fleurs sur une variante
	if s == 1:
		for j in 5:
			var ang := j * 1.3
			k.ball(0.5 + cos(ang) * 0.22, 0.5 + sin(ang) * 0.22, (28 + (j % 3) * 4) * kk, 0.03, Color("e74c3c"), 5)


func _pine(k, s: int) -> void:
	var d: BuildingData = k.d
	var kk := 0.9 + s * 0.1
	var g := d.color.lerp(Color("2f6b45"), 0.6)
	k.cyl(0.5, 0.5, 0.04, 0, 12, Color("6b4630"), 6)
	for i in 4:
		var h0 := (7.0 + i * 10.0) * kk
		var r0 := (0.3 - i * 0.06) * kk
		var col := g.lightened(0.05) if i % 2 == 0 else g
		k.frustum(0.5, 0.5, r0, 0.01, h0, h0 + 20.0 * kk, col, 8)


func _birch(k, s: int) -> void:
	var d: BuildingData = k.d
	var kk := 0.9 + s * 0.08
	var g := d.color.lerp(Color("93c05a"), 0.7)
	k.frustum(0.5, 0.5, 0.045, 0.03, 0, 34 * kk, Color("f1ede4"), 7)
	for i in 4:
		k.box(0.46, 0.535, 0.51, 0.55, (6 + i * 6) * kk, (7.2 + i * 6) * kk, Color("3b3b3b"))
	var blobs := [[0.0, 0.0, 34.0, 0.2], [-0.12, 0.07, 30.0, 0.15], [0.12, -0.05, 31.0, 0.15], [0.0, 0.03, 43.0, 0.17], [0.02, -0.02, 51.0, 0.12]]
	var i := 0
	for bl in blobs:
		_leaf(k, 0.5 + bl[0] * kk, 0.5 + bl[1] * kk, bl[2] * kk, bl[3] * kk, g.darkened(0.06 * (i % 2)) if i < 3 else g.lightened(0.1), 6)
		i += 1


func _palm(k) -> void:
	var d: BuildingData = k.d
	var v := _variant(k, N_PALM)
	var lean: float = [0.16, -0.12, 0.08][v]
	var lean_b: float = [0.04, 0.1, -0.14][v]
	var H := 42.0 + v * 4.0
	var pts: Array = []
	for i in 9:
		var f := i / 8.0
		pts.append(Vector3(0.5 + sin(f * 1.6) * lean, f * H, 0.5 + sin(f * 1.6) * lean_b))
	k.tube(pts, 0.05, d.accent, 7)
	for i in range(1, 8):
		var p: Vector3 = pts[i]
		k.cyl(p.x, p.z, 0.058, p.y - 0.6, p.y + 0.6, d.accent.darkened(0.25), 7)
	var top: Vector3 = pts[8]
	# Palmes : arcs qui retombent
	for i in 8:
		var a := i * TAU / 8.0 + v * 0.4
		var leaf: Array = []
		for j in 6:
			var f := j / 5.0
			leaf.append(Vector3(top.x + cos(a) * f * 0.42, top.y + sin(f * 2.2) * 6.0 - f * f * 12.0, top.z + sin(a) * f * 0.42))
		k.tube(leaf, 0.05, d.color.darkened(0.12 * (i % 2)), 3, false, 0.25)
	for s in [-1.0, 1.0]:
		k.ball(top.x + s * 0.04, top.z + 0.03, top.y - 3, 0.04, Color("6d4c41"), 6)


func _hedge(k) -> void:
	var d: BuildingData = k.d
	var v := _variant(k, N_HEDGE)
	var g := d.color.lerp(Color("4f8f3a"), 0.6)
	k.box(0.12, 0.12, 0.88, 0.88, 0, 7, g.darkened(0.3))
	var rng := RandomNumberGenerator.new()
	rng.seed = 17 + v * 31
	for i in 3:
		for j in 3:
			var col := g.darkened(rng.randf_range(0.0, 0.12))
			_leaf(k, 0.22 + i * 0.28 + rng.randf_range(-0.03, 0.03), 0.22 + j * 0.28 + rng.randf_range(-0.03, 0.03),
				9.0 + rng.randf_range(-1.0, 2.0), 0.17, col, 6)
	if v == 2:
		for i in 4:
			k.ball(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8), 15, 0.03, Color("fdfdfd"), 5)


func _flowers(k) -> void:
	var d: BuildingData = k.d
	var v := _variant(k, N_FLOWERS)
	k.box(0.1, 0.1, 0.9, 0.9, 0, 4, Color("bdc3c7"))
	k.box(0.16, 0.16, 0.84, 0.84, 4, 4.6, Color("6d4c41"))
	var palettes := [[d.color, d.accent, Color.WHITE, Color("a29bfe")], [Color("e74c3c"), Color("f39c12"), Color("fdcb6e"), Color.WHITE], [Color("6c5ce7"), Color("74b9ff"), Color("fd79a8"), Color.WHITE]]
	var cols: Array = palettes[v]
	for i in 10:
		_leaf(k, 0.22 + fmod(i * 0.53, 0.56), 0.22 + fmod(i * 0.29, 0.56), 5.5, 0.06, Color("27ae60").darkened(0.1 * (i % 2)), 5)
	for i in 16:
		var a := 0.22 + fmod(i * 0.37, 0.56)
		var b := 0.22 + fmod(i * 0.61, 0.56)
		var h := 7.0 + (i % 3) * 1.5
		k.cyl(a, b, 0.008, 4.5, h, Color("27ae60"), 4)
		k.ball(a, b, h + 1, 0.055, cols[i % 4], 6)
		k.ball(a, b, h + 1.8, 0.016, Color("feca57"), 4)
