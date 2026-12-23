extends SceneTree
## Rend les bâtiments modélisés en 3D low-poly (tools/models_3d.gd) en images
## isométriques pour le jeu : soleil à gauche, ombre portée douce, contour sombre,
## caméra orthographique 2:1. Écrit les images dans assets/sprites3d/ et leurs
## réglages (images d'animation, recadrage, orientations...) dans manifest.json,
## que BuildingArt lit pour les afficher.
##
## Lancement (fenêtre visible : le rendu 3D ne marche pas en --headless) :
##   godot --path . -s res://tools/render_3d_sprites.gd -- [--only=id1,id2]
## Puis : godot --headless --path . --import  (pour importer les nouvelles images)

const Kit := preload("res://tools/model_kit_3d.gd")
const Models := preload("res://tools/models_3d.gd")

const OUT := "res://assets/sprites3d"
const PPU := 45.2548 ## pixels par mètre au sol (une case = 1 m, 64 px de large)
const SS := 2 ## suréchantillonnage (anticrénelage)
const ANCHOR_BOTTOM := 24 ## px (à l'écran) entre le coin bas de l'emprise et le bas de l'image
const LIGHT_DIR := Vector3(0.35, -1.3, -0.9) ## sens de la lumière du soleil
const OUTLINE := Color(0.13, 0.11, 0.14, 0.9)

const TOON := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
void fragment() {
	// Facettes nettes, façon low-poly
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec3 vc = COLOR.rgb;
	vc = mix(pow((vc + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), vc * (1.0 / 12.92), lessThan(vc, vec3(0.04045)));
	ALBEDO = albedo.rgb * vc;
	ROUGHNESS = 1.0;
}
void light() {
	// Ombrage doux en deux tons, plus lisible qu'un lambert pur
	float lit = smoothstep(-0.05, 0.35, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
"""

var _shader: Shader
var _vp: SubViewport
var _cam: Camera3D
var _root3d: Node3D
var _black: StandardMaterial3D
var _manifest := {}
var _only: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",", false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var mf := ProjectSettings.globalize_path(OUT.path_join("manifest.json"))
	if FileAccess.file_exists(mf):
		_manifest = JSON.parse_string(FileAccess.get_file_as_string(mf))
	_shader = Shader.new()
	_shader.code = TOON
	_setup_stage()
	var models := Models.new()
	for d in Catalog.all():
		if not _only.is_empty() and not String(d.id) in _only:
			continue
		var spec: Dictionary = models.spec(d)
		if spec.is_empty():
			continue
		await _render_building(d, spec)
		if spec.has("vehicle_build"):
			await _render_vehicle(d, spec)
		var f := FileAccess.open(mf, FileAccess.WRITE)
		f.store_string(JSON.stringify(_manifest, "\t", true))
		f.close()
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
	e.ambient_light_color = Color(0.6, 0.66, 0.84)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.light_energy = 0.74
	_vp.add_child(sun)
	# Le soleil vient de la gauche de l'écran, un peu de face : ombres vers la droite
	sun.look_at_from_position(Vector3.ZERO, LIGHT_DIR, Vector3.UP)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.far = 200.0
	_vp.add_child(_cam)
	_root3d = Node3D.new()
	_vp.add_child(_root3d)
	_black = StandardMaterial3D.new()
	_black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_black.albedo_color = Color.BLACK
	_black.cull_mode = BaseMaterial3D.CULL_DISABLED


func _kit(d: BuildingData, parent: Node3D, t: float, on: bool) -> RefCounted:
	var k := Kit.new()
	k.root = parent
	k.w = d.size.x
	k.dp = d.size.y
	k.t = t
	k.on = on
	k.d = d
	k.shader = _shader
	k.rng.seed = hash(d.id)
	return k


## Rend un bâtiment : orientations utiles × images d'animation (+ image à l'arrêt)
func _render_building(d: BuildingData, spec: Dictionary) -> void:
	var frames: int = spec.get("frames", 1)
	var rots: Array = spec.get("rots", [0, 1, 2, 3])
	var idle: bool = spec.get("idle", false) and frames > 1
	var out_scale: int = spec.get("scale", 2 if frames == 1 else 1)
	var builder: Callable = spec.build
	var over: Callable = spec.get("over", Callable())
	# Toile assez grande pour le bâtiment, sa hauteur et son ombre (recadrée ensuite)
	var tall: float = spec.get("tall", 80.0)
	var w := int(maxi(d.size.x, d.size.y) * 64 + 110 + tall * 0.7)
	var h := int(ANCHOR_BOTTOM + (d.size.x + d.size.y) * 16 + tall + 70)
	var offsets := {}
	var top := 0.0
	var done := {}
	for rot in 4:
		var r: int = rots[rot]
		if done.has(r):
			continue
		done[r] = true
		var imgs: Array[Image] = []
		var names: Array[String] = []
		var over_imgs: Array[Image] = []
		var shots := []
		for f in frames:
			shots.append([float(f) / frames, true, "%s_%d_%d" % [d.id, r, f]])
		if idle:
			shots.append([0.0, false, "%s_%d_idle" % [d.id, r]])
		for s in shots:
			var tt: float = s[0]
			var on: bool = s[1]
			var ob := Callable()
			if over.is_valid():
				ob = func(parent: Node3D) -> void: over.call(_kit(d, parent, tt, on))
			var res: Array = await _shoot(d, r, w, h, out_scale, func(parent: Node3D) -> void:
				builder.call(_kit(d, parent, tt, on)), ob)
			imgs.append(res[0])
			top = maxf(top, res[1])
			if res[2] != null:
				over_imgs.append(res[2])
			names.append(s[2])
		# Recadrage commun à toutes les images de cette orientation
		var rect := Rect2i()
		for img in imgs:
			var u := img.get_used_rect()
			rect = u if rect.size == Vector2i.ZERO else rect.merge(u)
		for img in over_imgs:
			var u2 := img.get_used_rect()
			if u2.size != Vector2i.ZERO:
				rect = rect.merge(u2)
		rect = rect.grow(1).intersection(Rect2i(Vector2i.ZERO, imgs[0].get_size()))
		offsets[str(r)] = [rect.position.x, rect.position.y]
		for i in imgs.size():
			imgs[i].get_region(rect).save_png(ProjectSettings.globalize_path(OUT.path_join(names[i] + ".png")))
			if i < over_imgs.size():
				over_imgs[i].get_region(rect).save_png(ProjectSettings.globalize_path(OUT.path_join(names[i] + "_over.png")))
	var entry := {
		"frames": frames, "fps": spec.get("fps", 8.0), "rots": rots, "idle": idle,
		"scale": 1.0 / out_scale, "canvas": [w * out_scale, h * out_scale], "anchor": ANCHOR_BOTTOM * out_scale,
		"off": offsets, "top": top,
	}
	entry["over"] = over.is_valid()
	for key in ["vehicle", "sign", "over_depth", "variants"]:
		if spec.has(key):
			entry[key] = spec[key]
	_manifest[String(d.id)] = entry
	print("  ", d.id, "  (", frames, " image(s) × ", done.size(), " orientation(s))")


## Prend une image : construit la scène, pose la caméra, rend l'ombre puis le modèle.
## Renvoie [image, hauteur du sommet au-dessus du centre de l'emprise (px écran)].
func _shoot(d: BuildingData, r: int, w: int, h: int, out_scale: int, build: Callable, over: Callable) -> Array:
	for c in _root3d.get_children():
		c.free()
	var fp := d.footprint(r)
	var pivot := Node3D.new()
	_root3d.add_child(pivot)
	pivot.position = Vector3(fp.x * 0.5, 0, fp.y * 0.5)
	pivot.rotation.y = r * PI * 0.5
	var base_n := Node3D.new()
	pivot.add_child(base_n)
	build.call(base_n)
	var over_n := Node3D.new()
	pivot.add_child(over_n)
	if over.is_valid():
		over.call(over_n)
	var both := func(parent: Node3D) -> void:
		build.call(parent)
		if over.is_valid():
			over.call(parent)
	var flat := _flat_copy(pivot, both)
	var contact := _flat_copy(pivot, both, true)
	contact.visible = false
	var anchor := Vector3(fp.x, 0, fp.y)
	_vp.size = Vector2i(w, h) * SS * out_scale
	_cam.size = float(h) / PPU
	var dir := Vector3(1, tan(deg_to_rad(30.0)) * sqrt(2.0), 1).normalized()
	_cam.look_at_from_position(anchor + dir * 40.0, anchor, Vector3.UP)
	_cam.v_offset = (h * 0.5 - ANCHOR_BOTTOM) / PPU
	pivot.visible = false
	await _frames(2)
	var sh := _vp.get_texture().get_image()
	# Ombre de contact : silhouette projetée droit vers le bas, très floue
	flat.visible = false
	contact.visible = true
	await _frames(2)
	var ct := _vp.get_texture().get_image()
	contact.visible = false
	pivot.visible = true
	over_n.visible = false
	flat.visible = false
	await _frames(2)
	var model := _vp.get_texture().get_image()
	var over_img: Image = null
	if over.is_valid():
		base_n.visible = false
		over_n.visible = true
		await _frames(2)
		var om := _vp.get_texture().get_image()
		over_img = _compose(Image.create(om.get_width(), om.get_height(), false, Image.FORMAT_RGBA8), om, w * out_scale, h * out_scale, out_scale)
	var ow := w * out_scale
	var oh := h * out_scale
	var mask := model.duplicate() as Image
	var img := _compose(sh, model, ow, oh, out_scale, ct)
	# Sommet : première ligne opaque du modèle
	mask.convert(Image.FORMAT_RGBA8)
	mask.resize(ow, oh, Image.INTERPOLATE_BILINEAR)
	var first := oh
	for y in oh:
		for x in range(0, ow, 2):
			if mask.get_pixel(x, y).a > 0.6:
				first = y
				break
		if first < oh:
			break
	var top := (oh - ANCHOR_BOTTOM * out_scale - first) / float(out_scale) - (fp.x + fp.y) * 8.0
	return [img, top, over_img]


## Copie écrasée au sol dans le sens de la lumière : l'ombre portée
func _flat_copy(pivot: Node3D, build: Callable, down := false) -> Node3D:
	var flat := Node3D.new()
	_root3d.add_child(flat)
	var ycol := Vector3(0, 0.0005, 0) if down else Vector3(-LIGHT_DIR.x / LIGHT_DIR.y, 0.0005, -LIGHT_DIR.z / LIGHT_DIR.y)
	flat.transform = Transform3D(Basis(Vector3(1, 0, 0), ycol, Vector3(0, 0, 1)), Vector3.ZERO)
	var p2 := Node3D.new()
	flat.add_child(p2)
	p2.transform = pivot.transform
	build.call(p2)
	_blacken(p2)
	return flat


## Véhicules (wagons, bûches, autos...) : 8 directions, posés par le jeu sur leur tracé.
## L'origine du véhicule est au centre de l'image.
func _render_vehicle(d: BuildingData, spec: Dictionary) -> void:
	for which in ["", "lead_"]:
		var key := "vehicle_build" if which == "" else "vehicle_lead_build"
		if spec.has(key):
			await _render_vehicle_set(d, spec[key], which)
	_manifest[String(d.id)]["veh_scale"] = 0.5


func _render_vehicle_set(d: BuildingData, veh: Callable, which: String) -> void:
	var w := 64
	var h := 64
	var out_scale := 2
	for k in 8:
		for c in _root3d.get_children():
			c.free()
		var pivot := Node3D.new()
		_root3d.add_child(pivot)
		pivot.rotation.y = -k * PI / 4.0
		var kit := _kit(d, pivot, 0.0, true)
		kit.w = 0.0
		kit.dp = 0.0
		veh.call(kit)
		_vp.size = Vector2i(w, h) * SS * out_scale
		_cam.size = float(h) / PPU
		var dir := Vector3(1, tan(deg_to_rad(30.0)) * sqrt(2.0), 1).normalized()
		_cam.look_at_from_position(dir * 40.0, Vector3.ZERO, Vector3.UP)
		_cam.v_offset = 0.0
		await _frames(2)
		var model := _vp.get_texture().get_image()
		var empty := Image.create(w * out_scale * SS, h * out_scale * SS, false, Image.FORMAT_RGBA8)
		var img := _compose(empty, model, w * out_scale, h * out_scale, out_scale)
		img.save_png(ProjectSettings.globalize_path(OUT.path_join("veh_%s_%s%d.png" % [d.id, which, k])))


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
func _compose(shadow_pass: Image, model: Image, w: int, h: int, out_scale: int, contact: Image = null) -> Image:
	var cd := PackedByteArray()
	if contact:
		contact.convert(Image.FORMAT_RGBA8)
		contact.resize(maxi(1, w / (5 * out_scale)), maxi(1, h / (5 * out_scale)), Image.INTERPOLATE_BILINEAR)
		contact.resize(w, h, Image.INTERPOLATE_BILINEAR)
		cd = contact.get_data()
	shadow_pass.convert(Image.FORMAT_RGBA8)
	model.convert(Image.FORMAT_RGBA8)
	# Réduire puis agrandir : ombre aux bords doux
	shadow_pass.resize(maxi(1, w / (2 * out_scale)), maxi(1, h / (2 * out_scale)), Image.INTERPOLATE_BILINEAR)
	shadow_pass.resize(w, h, Image.INTERPOLATE_BILINEAR)
	model.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var shade := Color(0.05, 0.09, 0.04)
	var ring: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if out_scale >= 2:
		ring.append_array([Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)])
	var md := model.get_data()
	var sd := shadow_pass.get_data()
	var od := PackedByteArray()
	od.resize(w * h * 4)
	for y in h:
		for x in w:
			var i := (y * w + x) * 4
			var ma := md[i + 3] / 255.0
			var s := sd[i + 3] / 255.0 * 0.34
			if not cd.is_empty():
				s = minf(0.5, s + cd[i + 3] / 255.0 * 0.22)
			if ma <= 0.0 and s <= 0.003:
				# Rien ici, sauf peut-être le contour
				var near0 := 0.0
				for dd in ring:
					var qx := x + dd.x
					var qy := y + dd.y
					if qx >= 0 and qy >= 0 and qx < w and qy < h:
						near0 = maxf(near0, md[(qy * w + qx) * 4 + 3] / 255.0)
				if near0 > 0.5:
					od[i] = int(OUTLINE.r * 255.0)
					od[i + 1] = int(OUTLINE.g * 255.0)
					od[i + 2] = int(OUTLINE.b * 255.0)
					od[i + 3] = int(OUTLINE.a * near0 * 255.0)
				continue
			# Couleur de fond : ombre, puis contour éventuel
			var bc := Color(shade, s)
			if ma < 0.5:
				var near := 0.0
				for dd in ring:
					var qx := x + dd.x
					var qy := y + dd.y
					if qx >= 0 and qy >= 0 and qx < w and qy < h:
						near = maxf(near, md[(qy * w + qx) * 4 + 3] / 255.0)
				if near > 0.5:
					bc = bc.blend(Color(OUTLINE, OUTLINE.a * near))
			var mc := Color(md[i] / 255.0, md[i + 1] / 255.0, md[i + 2] / 255.0, ma)
			var oc := bc.blend(mc)
			od[i] = int(oc.r * 255.0)
			od[i + 1] = int(oc.g * 255.0)
			od[i + 2] = int(oc.b * 255.0)
			od[i + 3] = int(oc.a * 255.0)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, od)
