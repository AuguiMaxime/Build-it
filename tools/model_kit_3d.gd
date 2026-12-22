extends RefCounted
## Petite boîte à outils pour modéliser les bâtiments en 3D low-poly, avec les mêmes
## repères que BuildingArt : a le long de la largeur, b de la profondeur (façade en
## b = profondeur), hauteurs en pixels d'écran (convertis en mètres).
## Utilisé par tools/render_3d_sprites.gd.

const VPX := 39.19 ## pixels d'écran par mètre de hauteur (45.25 * cos 30°)

var root: Node3D
var w := 1.0
var dp := 1.0
var t := 0.0 ## avancement de l'animation, 0..1 (une période)
var on := true ## attraction en marche
var d: BuildingData
var shader: Shader
var rng := RandomNumberGenerator.new()
var _mats := {}


func L(a: float, b: float, h := 0.0) -> Vector3:
	return Vector3(a - w * 0.5, h / VPX, b - dp * 0.5)


func mat(col: Color) -> ShaderMaterial:
	var key := col.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("albedo", col)
	_mats[key] = m
	return m


func add(mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col)
	mi.position = pos
	mi.rotation = rot
	(parent if parent else root).add_child(mi)
	return mi


## Groupe (pour faire tourner ou balancer un ensemble), positionné en local
func group(a: float, b: float, h := 0.0, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = L(a, b, h) if parent == null else Vector3(a, h / VPX, b)
	(parent if parent else root).add_child(n)
	return n


# --- Volumes ---------------------------------------------------------------------

## Pavé en coordonnées locales (a, b en cases, h en px)
func box(a0: float, b0: float, a1: float, b1: float, h0: float, h1: float, col: Color, parent: Node3D = null) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = Vector3(absf(a1 - a0), maxf(0.002, (h1 - h0) / VPX), absf(b1 - b0))
	return add(m, col, _pos(parent, (a0 + a1) * 0.5, (b0 + b1) * 0.5, (h0 + h1) * 0.5), Vector3.ZERO, parent)


func _pos(parent: Node3D, a: float, b: float, h: float) -> Vector3:
	return L(a, b, h) if parent == null else Vector3(a, h / VPX, b)


## Cylindre (rayon en cases)
func cyl(a: float, b: float, r: float, h0: float, h1: float, col: Color, segs := 16, parent: Node3D = null) -> MeshInstance3D:
	return frustum(a, b, r, r, h0, h1, col, segs, parent)


func frustum(a: float, b: float, r0: float, r1: float, h0: float, h1: float, col: Color, segs := 16, parent: Node3D = null) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = maxf(0.002, (h1 - h0) / VPX)
	m.radial_segments = segs
	m.rings = 1
	return add(m, col, _pos(parent, a, b, (h0 + h1) * 0.5), Vector3.ZERO, parent)


func ball(a: float, b: float, h: float, r: float, col: Color, segs := 10, parent: Node3D = null) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = maxi(3, segs / 2)
	return add(m, col, _pos(parent, a, b, h), Vector3.ZERO, parent)


## Poutre entre deux points locaux Vector3(a, h_px, b) — épaisseur en cases
func beam(p0: Vector3, p1: Vector3, thick: float, col: Color, parent: Node3D = null, round := false) -> MeshInstance3D:
	var q0 := _pt(parent, p0)
	var q1 := _pt(parent, p1)
	var len := q0.distance_to(q1)
	if len < 0.0005:
		return null
	var m: Mesh
	if round:
		var cm := CylinderMesh.new()
		cm.top_radius = thick * 0.5
		cm.bottom_radius = thick * 0.5
		cm.height = len
		cm.radial_segments = 6
		cm.rings = 1
		m = cm
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(thick, len, thick)
		m = bm
	var mi := add(m, col, (q0 + q1) * 0.5, Vector3.ZERO, parent)
	var up := (q1 - q0).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up).normalized() * -1.0).orthonormalized()
	return mi


func _pt(parent: Node3D, p: Vector3) -> Vector3:
	return L(p.x, p.z, p.y) if parent == null else Vector3(p.x, p.y / VPX, p.z)


## Tube le long d'une suite de points locaux Vector3(a, h_px, b)
func tube(pts: Array, radius: float, col: Color, segs := 6, closed := false, flat := 1.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q: Array[Vector3] = []
	for p in pts:
		q.append(L(p.x, p.z, p.y))
	var n := q.size()
	var rings: Array = []
	for i in n:
		var prev := q[(i - 1 + n) % n] if (closed or i > 0) else q[i]
		var next := q[(i + 1) % n] if (closed or i < n - 1) else q[i]
		var tng := (next - prev).normalized()
		if tng == Vector3.ZERO:
			tng = Vector3.RIGHT
		var side := tng.cross(Vector3.UP).normalized()
		if side == Vector3.ZERO:
			side = Vector3.RIGHT
		var up := side.cross(tng).normalized()
		var ring: Array[Vector3] = []
		for s in segs:
			var ang := TAU * s / segs
			ring.append(q[i] + side * cos(ang) * radius + up * sin(ang) * radius * flat)
		rings.append(ring)
	var last := n if closed else n - 1
	for i in last:
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[(i + 1) % n]
		for s in segs:
			var s1 := (s + 1) % segs
			for v in [r0[s], r1[s], r0[s1], r0[s1], r1[s], r1[s1]]:
				st.add_vertex(v)
	return add(st.commit(), col, Vector3.ZERO)


## Prisme / polygone extrudé : contour local [Vector2(a, b)] de h0 à h1
func prism(outline: Array, h0: float, h1: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := outline.size()
	var bot: Array[Vector3] = []
	var top: Array[Vector3] = []
	for p in outline:
		bot.append(L(p.x, p.y, h0))
		top.append(L(p.x, p.y, h1))
	var idx := Geometry2D.triangulate_polygon(PackedVector2Array(outline))
	for k in range(0, idx.size(), 3):
		for j in [0, 2, 1]:
			st.add_vertex(top[idx[k + j]])
		for j in [0, 1, 2]:
			st.add_vertex(bot[idx[k + j]])
	for i in n:
		var i1 := (i + 1) % n
		for v in [bot[i], bot[i1], top[i], top[i], bot[i1], top[i1]]:
			st.add_vertex(v)
	var mi := add(st.commit(), col, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return mi


## Toit à deux pans, faîtage le long de a (ou de b si along_b)
func gable(a0: float, b0: float, a1: float, b1: float, h0: float, h1: float, col: Color, along_b := false, gable_col := Color.TRANSPARENT) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var A := L(a0, b0, h0)
	var B := L(a1, b0, h0)
	var C := L(a1, b1, h0)
	var D := L(a0, b1, h0)
	var r0: Vector3
	var r1: Vector3
	if not along_b:
		r0 = L(a0, (b0 + b1) * 0.5, h1)
		r1 = L(a1, (b0 + b1) * 0.5, h1)
		for v in [A, r0, B, B, r0, r1, D, C, r0, r0, C, r1]:
			st.add_vertex(v)
	else:
		r0 = L((a0 + a1) * 0.5, b0, h1)
		r1 = L((a0 + a1) * 0.5, b1, h1)
		for v in [A, D, r0, r0, D, r1, B, r0, C, C, r0, r1]:
			st.add_vertex(v)
	var mi := add(st.commit(), col, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	# Pignons
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not along_b:
		for v in [A, D, r0, B, r1, C]:
			st2.add_vertex(v)
	else:
		for v in [A, r0, B, D, C, r1]:
			st2.add_vertex(v)
	add(st2.commit(), gable_col if gable_col.a > 0 else col.darkened(0.25), Vector3.ZERO)


## Toit en pyramide, rayures optionnelles (4 pans)
func pyramid(a0: float, b0: float, a1: float, b1: float, h0: float, h1: float, col: Color, stripe := Color.TRANSPARENT) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [L(a0, b0, h0), L(a1, b0, h0), L(a1, b1, h0), L(a0, b1, h0)]
	var apex := L((a0 + a1) * 0.5, (b0 + b1) * 0.5, h1)
	for i in 4:
		var col_i := col if (i % 2 == 0 or stripe.a == 0) else stripe
		st.set_color(col_i)
		st.add_vertex(c[i])
		st.set_color(col_i)
		st.add_vertex(apex)
		st.set_color(col_i)
		st.add_vertex(c[(i + 1) % 4])
	var mi := add(st.commit(), Color.WHITE, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED


## Cône (ou tronc) à rayures alternées ; spin fait tourner les rayures
func cone(a: float, b: float, r0: float, r1: float, h0: float, h1: float, cols: Array, segs := 12, spin := 0.0, parent: Node3D = null) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0 := 0.0
	var y1 := (h1 - h0) / VPX
	for i in segs:
		var a0 := TAU * i / segs + spin
		var a1 := TAU * (i + 1) / segs + spin
		var col: Color = cols[i % cols.size()]
		var p0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var p1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var q0 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
		var q1 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
		for v in [p0, p1, q0, p1, q1, q0]:
			st.set_color(col)
			st.add_vertex(v)
	var mi := add(st.commit(), Color.WHITE, _pos(parent, a, b, h0), Vector3.ZERO, parent)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return mi


## Lambrequins (festons) sous un toit rond
func valance(a: float, b: float, r: float, h: float, cols: Array, n := 16, spin := 0.0, parent: Node3D = null) -> void:
	var g := group(a, b, 0, parent)
	for i in n:
		var ang := TAU * (i + 0.5) / n + spin
		var m := BoxMesh.new()
		m.size = Vector3(TAU * r / n * 0.95, 6.0 / VPX, 0.02)
		add(m, cols[i % cols.size()], Vector3(cos(ang) * r, (h - 3.0) / VPX, sin(ang) * r), Vector3(0, -ang + PI * 0.5, 0), g)


## Guirlande d'ampoules entre deux points locaux Vector3(a, h, b)
func bulbs(p0: Vector3, p1: Vector3, n: int, sag := 3.0, parent: Node3D = null) -> void:
	for i in n + 1:
		var k := float(i) / n
		var q := p0.lerp(p1, k) - Vector3(0, sin(k * PI) * sag, 0)
		ball(q.x, q.z, q.y, 0.025, Color("fff3a8") if i % 3 != 0 else Color("ffb347"), 6, parent)


# --- Éléments récurrents ---------------------------------------------------------

## Dallage sous les attractions et commerces
func plaza(col := Color("ddcfb4")) -> void:
	box(0.02, 0.02, w - 0.02, dp - 0.02, 0, 1.5, col.darkened(0.12))
	var n_a := int(round(w * 2))
	var n_b := int(round(dp * 2))
	for i in n_a:
		for j in n_b:
			var c2 := col if (i + j) % 2 == 0 else col.darkened(0.04)
			box(0.05 + i * (w - 0.1) / n_a + 0.008, 0.05 + j * (dp - 0.1) / n_b + 0.008,
				0.05 + (i + 1) * (w - 0.1) / n_a - 0.008, 0.05 + (j + 1) * (dp - 0.1) / n_b - 0.008, 1.5, 2.2, c2)


## Barrière basse sur le pourtour
func fence(h := 7.0, col := Color("ecf0f1"), inset := 0.05) -> void:
	var c := [Vector2(inset, inset), Vector2(w - inset, inset), Vector2(w - inset, dp - inset), Vector2(inset, dp - inset)]
	for i in 4:
		var p0: Vector2 = c[i]
		var p1: Vector2 = c[(i + 1) % 4]
		beam(Vector3(p0.x, h, p0.y), Vector3(p1.x, h, p1.y), 0.035, col)
		var n := int(p0.distance_to(p1) * 3)
		for k in n:
			var q := p0.lerp(p1, float(k) / n)
			beam(Vector3(q.x, 0, q.y), Vector3(q.x, h, q.y), 0.025, col.darkened(0.15))


## Petit personnage assis ou debout (tête + buste), pour animer les nacelles
func person(a: float, b: float, h: float, col := Color.TRANSPARENT, parent: Node3D = null) -> void:
	if col.a == 0:
		col = [Color("ff6b6b"), Color("48dbfb"), Color("feca57"), Color("1dd1a1"), Color("ff9ff3"), Color("54a0ff")][rng.randi() % 6]
	box(a - 0.045, b - 0.035, a + 0.045, b + 0.035, h, h + 6, col, parent)
	ball(a, b, h + 8.5, 0.045, [Color("f6d3b3"), Color("d9a37a"), Color("8d5a3b")][rng.randi() % 3], 8, parent)


## Fenêtre sur une façade b = cst (vers +b)
func window_b(b: float, a: float, h0: float, ww := 0.3, hh := 9.0, glass := Color("a8e6ef")) -> void:
	box(a - 0.03, b - 0.005, a + ww + 0.03, b + 0.02, h0 - 1.5, h0 + hh + 1.5, Color("fdfdfd"))
	box(a, b, a + ww, b + 0.03, h0, h0 + hh, glass)
	box(a + ww * 0.5 - 0.008, b, a + ww * 0.5 + 0.008, b + 0.035, h0, h0 + hh, Color("fdfdfd"))
	box(a - 0.05, b, a + ww + 0.05, b + 0.05, h0 - 2.5, h0 - 1.0, Color("bdc3c7"))


## Fenêtre sur une face a = cst (vers +a)
func window_a(a: float, b: float, h0: float, ww := 0.3, hh := 9.0, glass := Color("a8e6ef")) -> void:
	box(a - 0.005, b - 0.03, a + 0.02, b + ww + 0.03, h0 - 1.5, h0 + hh + 1.5, Color("fdfdfd"))
	box(a, b, a + 0.03, b + ww, h0, h0 + hh, glass)


## Porte sur la façade
func door_b(b: float, a: float, ww := 0.22, hh := 13.0, col := Color("6d4c41")) -> void:
	box(a - 0.025, b - 0.005, a + ww + 0.025, b + 0.02, 0, hh + 1.5, Color("fdfdfd"))
	box(a, b, a + ww, b + 0.03, 0, hh, col)


## Store rayé incliné au-dessus d'une façade b = cst, de a0 à a1
func awning_b(b: float, a0: float, a1: float, h: float, depth: float, c1: Color, c2: Color, n := 0) -> void:
	if n <= 0:
		n = maxi(4, int((a1 - a0) * 8))
	var g := Node3D.new()
	root.add_child(g)
	g.position = L(a0, b, h)
	g.rotation.x = 0.5
	var sw := (a1 - a0) / n
	for i in n:
		var c := c1 if i % 2 == 0 else c2
		box(i * sw, 0, (i + 1) * sw, depth, -0.6, 0.6, c, g)
		var tab := box(i * sw + 0.004, depth - 0.006, (i + 1) * sw - 0.004, depth + 0.006, -5.5, -0.3, c, g)
		tab.rotation.x = -0.5
