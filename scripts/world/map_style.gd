class_name MapStyle
extends Node
## Habillage visuel de la carte, sans effet sur le jeu :
## - shader du sol (herbe variée sans damier) ;
## - bordures des allées pavées ;
## - socle de terre sous les bords avant de la carte et mer en fond ;
## - étalonnage de l'image (palette commune, vignette, léger flou « maquette »).

const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const POST_SHADER := preload("res://shaders/post_fx.gdshader")
const BACKDROP_SHADER := preload("res://shaders/backdrop.gdshader")

var world: IsoWorld
var _skirt: Node2D
var _curbs: Node2D
var post_rect: ColorRect


func setup(w: IsoWorld) -> void:
	world = w
	name = "MapStyle"
	var noise := _make_noise()
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("noise_tex", noise)
	world.ground.material = mat

	_skirt = Node2D.new()
	_skirt.name = "Skirt"
	_skirt.draw.connect(_draw_skirt)
	world.add_child(_skirt)
	world.move_child(_skirt, 0)

	_curbs = Node2D.new()
	_curbs.name = "Curbs"
	_curbs.draw.connect(_draw_curbs)
	world.add_child(_curbs)
	world.move_child(_curbs, world.ground.get_index() + 1)

	var back := CanvasLayer.new()
	back.layer = -100
	add_child(back)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bmat := ShaderMaterial.new()
	bmat.shader = BACKDROP_SHADER
	bmat.set_shader_parameter("noise_tex", noise)
	bg.material = bmat
	back.add_child(bg)

	var post := CanvasLayer.new()
	post.layer = 5 # au-dessus du monde et des halos de nuit, sous l'interface (10)
	add_child(post)
	post_rect = ColorRect.new()
	post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pmat := ShaderMaterial.new()
	pmat.shader = POST_SHADER
	post_rect.material = pmat
	post.add_child(post_rect)


## Texture de bruit qui se répète sans couture (pour l'herbe et la mer)
static func _make_noise() -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 3
	n.seed = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = n
	return tex


## À appeler quand une case change de type (chemin posé, effacé...)
func paths_changed() -> void:
	if _curbs:
		_curbs.queue_redraw()


func _is_paved(cell: Vector2i) -> bool:
	var t := world.ground.get_cell_atlas_coords(cell).x
	return t == IsoWorld.TILE_PATH or t == IsoWorld.TILE_ENTRANCE


## Bordures claires le long des allées, là où elles touchent l'herbe
func _draw_curbs() -> void:
	var hw := IsoWorld.TILE_SIZE.x * 0.5
	var hh := IsoWorld.TILE_SIZE.y * 0.5
	var cells: Array[Vector2i] = []
	cells.append_array(world.ground.get_used_cells_by_id(0, Vector2i(IsoWorld.TILE_PATH, 0)))
	cells.append_array(world.ground.get_used_cells_by_id(0, Vector2i(IsoWorld.TILE_ENTRANCE, 0)))
	var dark := Color("6f6048")
	var light := Color("f4ead3")
	var shadow := Color(0.08, 0.12, 0.04, 0.22)
	for c in cells:
		if world.heights.has(c) or world.terrain.has(c):
			continue
		var ctr := world.cell_center(c)
		var T := ctr + Vector2(0, -hh)
		var R := ctr + Vector2(hw, 0)
		var B := ctr + Vector2(0, hh)
		var L := ctr + Vector2(-hw, 0)
		# Voisin -> arête commune (repère DIAMOND_DOWN : +x = bas-droite, +y = bas-gauche)
		var edges := [[Vector2i(1, 0), R, B], [Vector2i(0, 1), B, L], [Vector2i(-1, 0), L, T], [Vector2i(0, -1), T, R]]
		for e in edges:
			var n: Vector2i = e[0]
			if _is_paved(c + n):
				continue
			var a: Vector2 = e[1]
			var b: Vector2 = e[2]
			var inward := (ctr - (a + b) * 0.5).normalized()
			_curbs.draw_line(a - inward * 1.5, b - inward * 1.5, shadow, 3.0)
			_curbs.draw_line(a, b, dark, 1.5)
			_curbs.draw_line(a + inward * 2.2, b + inward * 2.2, light, 2.6)


## Socle de terre sous les deux bords avant de la carte (effet maquette / île)
func _draw_skirt() -> void:
	var M := IsoWorld.MAP_SIZE
	var hw := IsoWorld.TILE_SIZE.x * 0.5
	var hh := IsoWorld.TILE_SIZE.y * 0.5
	var pr := world.cell_center(Vector2i(M.x - 1, 0)) + Vector2(hw, 0)
	var pb := world.cell_center(Vector2i(M.x - 1, M.y - 1)) + Vector2(0, hh)
	var pl := world.cell_center(Vector2i(0, M.y - 1)) + Vector2(-hw, 0)
	var bands := [[0.0, 7.0, Color("4f8a34")], [7.0, 30.0, Color("8a5a36")], [30.0, 70.0, Color("a0744c")],
		[70.0, 110.0, Color("8c7a68")], [110.0, 150.0, Color("756657")]]
	for side in [[pb, pl, 0.0], [pr, pb, 0.28]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var dk: float = side[2]
		for bd in bands:
			var h0: float = bd[0]
			var h1: float = bd[1]
			var col: Color = bd[2]
			_skirt.draw_colored_polygon(PackedVector2Array([a + Vector2(0, h0), b + Vector2(0, h0), b + Vector2(0, h1), a + Vector2(0, h1)]), col.darkened(dk))
			_skirt.draw_line(a + Vector2(0, h1), b + Vector2(0, h1), col.darkened(dk + 0.15), 1.5)
		# Cailloux dans la roche
		var n := int(a.distance_to(b) / 40.0)
		for i in n:
			var k := (i + 0.5) / n
			var q := a.lerp(b, k) + Vector2(0, 80.0 + 50.0 * fmod(i * 0.37, 1.0))
			_skirt.draw_circle(q, 3.0 + fmod(i * 0.61, 1.0) * 3.0, Color("9b8b7a").darkened(dk))
		# Ombre douce sous le socle, sur la mer
		_skirt.draw_colored_polygon(PackedVector2Array([a + Vector2(0, 150), b + Vector2(0, 150), b + Vector2(30, 175), a + Vector2(30, 175)]), Color(0.02, 0.1, 0.14, 0.35))
