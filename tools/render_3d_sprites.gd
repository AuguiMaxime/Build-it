extends SceneTree
## Essai « vraies images » : construit des bâtiments en 3D low-poly avec des formes
## simples, les éclaire (soleil à gauche, ombres douces) et les photographie avec une
## caméra orthographique isométrique 2:1, dans les 4 orientations.
## Les images vont dans assets/sprites3d/<id>_<orientation>[_<image>].png.
##
## Lancement (fenêtre visible : le rendu 3D ne marche pas en --headless) :
##   godot --path . -s res://tools/render_3d_sprites.gd
##
## Convention : images en double résolution (à afficher à 50 %) ; le coin bas de
## l'emprise au sol est au centre horizontal, à ANCHOR_BOTTOM * 2 pixels du bas.

const OUT := "res://assets/sprites3d"
const PPU := 45.2548 ## pixels par mètre (une case = 1 m, 64 px de large)
const SS := 2 ## suréchantillonnage (anticrénelage)
const OUT_SCALE := 2 ## images enregistrées en double résolution (nettes sur écrans denses et en zoom)
const ANCHOR_BOTTOM := 24
const OUTLINE := Color(0.13, 0.11, 0.14, 0.9)
## Voisinage du contour (environ 2 px à double résolution = 1 px à l'écran)
const RING := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0),
	Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

const TOON := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float rim = 0.0;
varying vec3 wnormal;
void fragment() {
	// Facettes nettes, façon low-poly
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec3 vc = COLOR.rgb;
	vc = mix(pow((vc + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), vc * (1.0 / 12.92), lessThan(vc, vec3(0.04045)));
	ALBEDO = albedo.rgb * vc;
	ROUGHNESS = 1.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	// Ombrage doux en deux tons, plus lisible qu'un lambert pur
	float lit = smoothstep(-0.05, 0.35, nl) * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
"""

const LIGHT_DIR := Vector3(0.35, -1.3, -0.9) ## sens de la lumière du soleil

var _shader: Shader
var _vp: SubViewport
var _cam: Camera3D
var _root3d: Node3D
var _black: StandardMaterial3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_shader = Shader.new()
	_shader.code = TOON
	_setup_stage()
	await _render_building("carousel", Vector2i(2, 2), 8, _build_carousel)
	await _render_building("icecream", Vector2i(1, 1), 1, _build_icecream)
	print("Sprites 3D écrits dans ", ProjectSettings.globalize_path(OUT))
	quit()


func _setup_stage() -> void:
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.68, 0.82)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 0.7
	_vp.add_child(sun)
	# Le soleil vient de la gauche de l'écran, un peu de face : ombres vers la droite
	sun.look_at_from_position(Vector3.ZERO, LIGHT_DIR, Vector3.UP)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_cam)
	_root3d = Node3D.new()
	_vp.add_child(_root3d)
	_black = StandardMaterial3D.new()
	_black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_black.albedo_color = Color.BLACK
	_black.cull_mode = BaseMaterial3D.CULL_DISABLED


## Rend un bâtiment dans ses 4 orientations (et `frames` images d'animation).
func _render_building(id: String, size: Vector2i, frames: int, builder: Callable) -> void:
	var w := int((size.x + size.y) * 32 + 64)
	var h := int(w * 1.15)
	_vp.size = Vector2i(w, h) * SS * OUT_SCALE
	_cam.size = float(h) / PPU
	for rot in 4:
		for f in frames:
			for c in _root3d.get_children():
				c.free()
			var pivot := Node3D.new()
			_root3d.add_child(pivot)
			pivot.position = Vector3(size.x * 0.5, 0, size.y * 0.5)
			pivot.rotation.y = rot * PI * 0.5
			builder.call(pivot, float(f) / frames)
			# Copie écrasée au sol dans le sens de la lumière : l'ombre portée
			var flat := Node3D.new()
			_root3d.add_child(flat)
			flat.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(-LIGHT_DIR.x / LIGHT_DIR.y, 0.0005, -LIGHT_DIR.z / LIGHT_DIR.y), Vector3(0, 0, 1)), Vector3.ZERO)
			var pivot2 := Node3D.new()
			flat.add_child(pivot2)
			pivot2.transform = pivot.transform
			builder.call(pivot2, float(f) / frames)
			_blacken(pivot2)
			# Caméra : élévation 30° (losanges 2:1), azimut 45°, visée sur le coin bas
			var anchor := Vector3(size.x, 0, size.y)
			var dir := Vector3(1, tan(deg_to_rad(30.0)) * sqrt(2.0), 1).normalized()
			_cam.look_at_from_position(anchor + dir * 20.0, anchor, Vector3.UP)
			_cam.v_offset = (h * 0.5 - ANCHOR_BOTTOM) / PPU
			pivot.visible = false
			await _frames(3)
			var full := _vp.get_texture().get_image()
			pivot.visible = true
			flat.visible = false
			await _frames(3)
			var mask := _vp.get_texture().get_image()
			var img := _compose(full, mask, w * OUT_SCALE, h * OUT_SCALE)
			var name := "%s_%d" % [id, rot] + ("_%d" % f if frames > 1 else "")
			img.save_png(ProjectSettings.globalize_path(OUT.path_join(name + ".png")))
	print("  ", id)


func _blacken(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = _black
	for c in n.get_children():
		_blacken(c)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


## Réduit les images (anticrénelage), pose l'ombre portée au sol sous le bâtiment
## et ajoute un contour sombre autour de sa silhouette (pas autour de l'ombre).
## shadow_pass : l'ombre seule (copie du bâtiment écrasée au sol, en noir) ;
## model : le bâtiment seul sur fond transparent.
func _compose(shadow_pass: Image, model: Image, w: int, h: int) -> Image:
	shadow_pass.convert(Image.FORMAT_RGBA8)
	model.convert(Image.FORMAT_RGBA8)
	# Réduire puis agrandir : ombre aux bords doux
	shadow_pass.resize(w / 4, h / 4, Image.INTERPOLATE_BILINEAR)
	shadow_pass.resize(w, h, Image.INTERPOLATE_BILINEAR)
	model.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var shade := Color(0.05, 0.09, 0.04)
	for y in h:
		for x in w:
			var m := model.get_pixel(x, y)
			var s := shadow_pass.get_pixel(x, y).a
			var dst := Color(shade, s * 0.34)
			if m.a < 0.5:
				var near := 0.0
				for d in RING:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
						near = maxf(near, model.get_pixel(q.x, q.y).a)
				if near > 0.5:
					dst = dst.blend(Color(OUTLINE, OUTLINE.a * near))
			out.set_pixel(x, y, dst.blend(m))
	return out


# --- Petite boîte à outils de modélisation -----------------------------------------

func _mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("albedo", col)
	return m


func _add(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, col: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, col, pos, rot)


func _cyl(parent: Node3D, r_top: float, r_bot: float, hgt: float, segs: int, col: Color, pos: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = hgt
	m.radial_segments = segs
	m.rings = 1
	return _add(parent, m, col, pos)


func _ball(parent: Node3D, r: float, col: Color, pos: Vector3, segs := 10) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = segs / 2
	return _add(parent, m, col, pos)


## Cône (ou tronc de cône) à rayures, couleurs par sommet
func _striped_cone(parent: Node3D, r_bot: float, r_top: float, hgt: float, segs: int, cols: Array, pos: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var c: Color = cols[i % cols.size()]
		var b0 := Vector3(cos(a0) * r_bot, 0, sin(a0) * r_bot)
		var b1 := Vector3(cos(a1) * r_bot, 0, sin(a1) * r_bot)
		var t0 := Vector3(cos(a0) * r_top, hgt, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, hgt, sin(a1) * r_top)
		for v in [b0, b1, t0, b1, t1, t0]:
			st.set_color(c)
			st.add_vertex(v)
	var mesh := st.commit()
	var mi := _add(parent, mesh, Color.WHITE, pos)
	(mi.material_override as ShaderMaterial).set_shader_parameter("albedo", Color.WHITE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return mi


# --- Modèles -----------------------------------------------------------------------

const ORANGE := Color("e8792b")
const CREAM := Color("fff1dc")
const GOLD := Color("f2c14e")
const RED := Color("e0483e")
const TEAL := Color("2ec4b6")
const PINK := Color("ff8fb1")
const WOOD := Color("9a6a43")


## Manège : plateau, chevaux qui montent et descendent, toit rayé à lambrequins.
## t : avancement de l'animation (0..1), un sixième de tour.
func _build_carousel(p: Node3D, t: float) -> void:
	# Socle fixe : marches et dallage
	_cyl(p, 0.98, 1.0, 0.08, 16, Color("d9c7a3"), Vector3(0, 0.04, 0))
	var spin := Node3D.new()
	p.add_child(spin)
	spin.rotation.y = t * TAU / 6.0
	_cyl(spin, 0.9, 0.9, 0.1, 18, CREAM, Vector3(0, 0.13, 0))
	_cyl(spin, 0.92, 0.92, 0.04, 18, GOLD, Vector3(0, 0.1, 0))
	# Colonne centrale décorée
	_cyl(spin, 0.2, 0.24, 0.85, 10, Color("ffd6a5"), Vector3(0, 0.6, 0))
	_cyl(spin, 0.26, 0.26, 0.08, 10, GOLD, Vector3(0, 0.22, 0))
	_cyl(spin, 0.24, 0.24, 0.06, 10, RED, Vector3(0, 1.0, 0))
	# Chevaux
	var horse_cols := [Color("fbf7f0"), Color("7a4a2b"), Color("f2f2f2"), Color("3c2a21"), Color("f0d9b5"), Color("6b6b6b")]
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		var r := 0.62
		var bob := sin(t * PI + i * PI) * 0.07
		var hp := Vector3(cos(a) * r, 0.0, sin(a) * r)
		_cyl(spin, 0.018, 0.018, 0.95, 6, GOLD, hp + Vector3(0, 0.66, 0))
		var horse := Node3D.new()
		spin.add_child(horse)
		horse.position = hp + Vector3(0, 0.5 + bob, 0)
		horse.rotation.y = -a # tangent au cercle
		var hc: Color = horse_cols[i]
		_box(horse, Vector3(0.1, 0.12, 0.3), hc, Vector3.ZERO)
		_box(horse, Vector3(0.08, 0.16, 0.08), hc, Vector3(0, 0.1, 0.14), Vector3(-0.5, 0, 0))
		_box(horse, Vector3(0.07, 0.07, 0.13), hc, Vector3(0, 0.18, 0.2))
		_box(horse, Vector3(0.11, 0.03, 0.12), [RED, TEAL, PINK][i % 3], Vector3(0, 0.07, -0.02))
		for lx in [-0.035, 0.035]:
			_box(horse, Vector3(0.03, 0.14, 0.03), hc.darkened(0.1), Vector3(lx, -0.11, 0.1), Vector3(0.6, 0, 0))
			_box(horse, Vector3(0.03, 0.14, 0.03), hc.darkened(0.1), Vector3(lx, -0.11, -0.11), Vector3(-0.6, 0, 0))
	# Toit : cône rayé, bandeau, lambrequins
	var roof_y := 1.08
	_cyl(spin, 0.98, 0.98, 0.12, 18, ORANGE, Vector3(0, roof_y + 0.06, 0))
	_cyl(spin, 1.0, 1.0, 0.03, 18, GOLD, Vector3(0, roof_y + 0.13, 0))
	_striped_cone(spin, 1.02, 0.06, 0.55, 12, [ORANGE, CREAM], Vector3(0, roof_y + 0.14, 0))
	for i in 18:
		var a := TAU * (i + 0.5) / 18.0
		var tab := _box(spin, Vector3(0.3, 0.09, 0.02), CREAM if i % 2 == 0 else ORANGE,
			Vector3(cos(a) * 0.985, roof_y - 0.03, sin(a) * 0.985))
		tab.rotation.y = -a + PI / 2.0
	# Petites ampoules sous le bandeau
	for i in 18:
		var a := TAU * i / 18.0
		_ball(spin, 0.025, Color("fff7c2"), Vector3(cos(a) * 1.0, roof_y + 0.06, sin(a) * 1.0), 6)
	# Épi de faîtage et fanion
	_ball(spin, 0.07, GOLD, Vector3(0, roof_y + 0.72, 0), 8)
	_cyl(spin, 0.012, 0.012, 0.25, 4, Color("6d4c33"), Vector3(0, roof_y + 0.85, 0))
	_box(spin, Vector3(0.14, 0.08, 0.01), RED, Vector3(0.07, roof_y + 0.93, 0))


## Glacier : kiosque crème à soubassement rose, store rayé, gros cornet sur le toit,
## ardoise du menu et petite table à parasol. Façade vers +z.
func _build_icecream(p: Node3D, _t: float) -> void:
	_box(p, Vector3(0.92, 0.04, 0.92), Color("e3d3b2"), Vector3(0, 0.02, 0))
	# Corps
	_box(p, Vector3(0.74, 0.52, 0.5), CREAM, Vector3(-0.04, 0.3, -0.14))
	_box(p, Vector3(0.76, 0.12, 0.52), PINK, Vector3(-0.04, 0.1, -0.14))
	for i in 5:
		_box(p, Vector3(0.012, 0.36, 0.012), Color("f2d6c4"), Vector3(-0.38 + i * 0.17, 0.36, 0.115))
	# Comptoir et bacs de glace
	_box(p, Vector3(0.74, 0.05, 0.16), Color("fbf8f2"), Vector3(-0.04, 0.34, 0.17))
	_box(p, Vector3(0.7, 0.3, 0.12), Color("ffc2d4"), Vector3(-0.04, 0.17, 0.17))
	for i in 4:
		_box(p, Vector3(0.12, 0.035, 0.08), [Color("ffb3c7"), Color("fff4b8"), Color("8b5a3c"), Color("b8f2c8")][i],
			Vector3(-0.3 + i * 0.17, 0.375, 0.17))
	_box(p, Vector3(0.62, 0.2, 0.02), Color("4b3a4f"), Vector3(-0.04, 0.47, 0.115))
	# Store rayé incliné, avec lambrequins
	var aw := Node3D.new()
	p.add_child(aw)
	aw.position = Vector3(-0.04, 0.62, 0.12)
	aw.rotation.x = 0.5
	for i in 7:
		var c := PINK if i % 2 == 0 else Color("fffafa")
		_box(aw, Vector3(0.115, 0.02, 0.3), c, Vector3(-0.345 + i * 0.115, 0, 0.13))
		var tab := _box(aw, Vector3(0.105, 0.06, 0.015), c, Vector3(-0.345 + i * 0.115, -0.035, 0.28))
		tab.rotation.x = -0.5
	# Toit et gros cornet
	_box(p, Vector3(0.8, 0.05, 0.58), Color("f4a7bb"), Vector3(-0.04, 0.585, -0.14))
	_box(p, Vector3(0.82, 0.02, 0.6), Color("fbe3ea"), Vector3(-0.04, 0.615, -0.14))
	_cyl(p, 0.14, 0.0, 0.36, 8, Color("d79a55"), Vector3(-0.06, 0.8, -0.16))
	_ball(p, 0.16, PINK, Vector3(-0.06, 1.04, -0.16), 10)
	_ball(p, 0.13, Color("fff4d6"), Vector3(-0.03, 1.2, -0.14), 10)
	_ball(p, 0.035, RED, Vector3(-0.02, 1.35, -0.13), 6)
	# Ardoise du menu
	var board := _box(p, Vector3(0.14, 0.2, 0.02), Color("2f3b3a"), Vector3(-0.36, 0.13, 0.36))
	board.rotation.x = -0.2
	_box(p, Vector3(0.1, 0.012, 0.022), Color("fff4d6"), Vector3(-0.36, 0.17, 0.372))
	_box(p, Vector3(0.08, 0.012, 0.022), Color("ffb3c7"), Vector3(-0.36, 0.12, 0.38))
	# Petite table et parasol
	_cyl(p, 0.1, 0.1, 0.02, 10, Color("fbf8f2"), Vector3(0.3, 0.22, 0.3))
	_cyl(p, 0.012, 0.012, 0.22, 4, Color("8a8a8a"), Vector3(0.3, 0.11, 0.3))
	_cyl(p, 0.012, 0.012, 0.5, 4, Color("e8e2d6"), Vector3(0.3, 0.45, 0.3))
	_striped_cone(p, 0.22, 0.01, 0.1, 8, [TEAL, Color("fffafa")], Vector3(0.3, 0.62, 0.3))
