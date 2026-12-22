extends Node
## Galerie des bâtiments : pose les bâtiments sur un terrain vide et prend des captures.
## Sert à travailler le design (scripts/world/building_art.gd) sans jouer.
##
## Lancement (une fenêtre s'ouvre quelques secondes puis se ferme) :
##   godot --path . res://tests/gallery.tscn -- [options]
## Options :
##   --only=id1,id2   gros plan de ces bâtiments, dans les 4 orientations
##   --out=DOSSIER    dossier des captures (défaut : gallery_out/ dans le projet)
##   --zoom=2.0       zoom des gros plans
##   --stopped        attractions à l'arrêt (par défaut elles tournent)
##   --scene          une petite scène de parc composée (pour juger le style d'ensemble)
## Sous Windows : tools/render_gallery.ps1 fait tout ça pour toi.

var _out := ""
var _only: PackedStringArray = []
var _zoom := 2.0
var _sprites3d := false
var _running := true
var _scene := false


func _ready() -> void:
	SaveGame.PATH = "user://gallery_save.json" # ne touche pas à la vraie partie
	SaveGame.MISSION_PATH = "user://gallery_save_mission.json"
	Progress.PATH = "user://gallery_save_profile.json"
	Progress.load_profile()
	Progress.start_sandbox(false)
	SaveGame.delete()
	GameState.reset()
	GameState.money = 10000000
	_parse_args()
	DirAccess.make_dir_recursive_absolute(_out)
	# Godot ne doit pas importer les captures comme ressources du projet
	if _out.begins_with(ProjectSettings.globalize_path("res://")):
		FileAccess.open(_out.path_join(".gdignore"), FileAccess.WRITE)

	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var hud: Hud = main.get_node("HUD")
	hud.close_panels()
	hud.visible = false
	var world: IsoWorld = main.get_node("World")
	for cx in 8:
		for cy in 8:
			world.owned_chunks[Vector2i(cx, cy)] = true
	world.highlighted_chunk = Vector2i(-1, -1) # force le redessin du terrain
	var cam: TouchCamera = main.get_node("Camera")

	if _scene:
		await _park_scene(world, cam)
	elif _only.is_empty():
		await _full_gallery(world, cam)
	else:
		await _close_ups(world, cam)
	world.set_process(false)
	print("Captures enregistrées dans : ", _out)
	get_tree().quit()


func _parse_args() -> void:
	_out = ProjectSettings.globalize_path("res://gallery_out")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",", false)
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--zoom="):
			_zoom = float(a.trim_prefix("--zoom="))
		elif a == "--stopped":
			_running = false
		elif a == "--scene":
			_scene = true
		elif a == "--sprites3d":
			_sprites3d = true


func _place(world: IsoWorld, d: BuildingData, at: Vector2i, rot: int) -> void:
	var b := world.place_building(d, at, true, rot)
	if b:
		b.running = _running and d.is_ride()


## Tous les bâtiments en orientation 0, puis une vitrine des 4 orientations.
func _full_gallery(world: IsoWorld, cam: TouchCamera) -> void:
	world.set_process(false) # pas de visiteurs
	var x := 2
	var y := 2
	var row_h := 0
	for d in Catalog.all():
		if x + d.size.x > 60:
			x = 2
			y += row_h + 1
			row_h = 0
		_place(world, d, Vector2i(x, y), 0)
		x += d.size.x + 1
		row_h = maxi(row_h, d.size.y)
	var top_rows_end := y + row_h
	y = top_rows_end + 2
	var showcase := [&"hotdog", &"burger", &"restaurant", &"cinema4d", &"haunted_house", &"pirate_ship", &"ferris_wheel", &"coaster"]
	for id in showcase:
		var d := Catalog.get_by_id(id)
		x = 2
		var h := 0
		for r in 4:
			_place(world, d, Vector2i(x, y), r)
			x += d.footprint(r).x + 1
			h = maxi(h, d.footprint(r).y)
		y += h + 1
	# Balayage de toute la zone par captures successives
	var i := 0
	for gy in range(4, y, 9):
		for gx in range(8, 62, 18):
			cam.position = world.cell_center(Vector2i(gx, gy))
			cam.zoom = Vector2.ONE
			await _shot("galerie_%02d" % i)
			i += 1


## Gros plan : chaque bâtiment demandé, seul, dans ses 4 orientations, avec un chemin.
func _close_ups(world: IsoWorld, cam: TouchCamera) -> void:
	world.set_process(false)
	# Deux bandes de terrain utilisées à tour de rôle : on démolit la rangée
	# précédente, ce qui permet de demander autant de bâtiments qu'on veut
	# sans sortir de la carte.
	var band := 0
	var placed: Array = []
	var paths: Array[Vector2i] = []
	for id in _only:
		var d := Catalog.get_by_id(StringName(id.strip_edges()))
		if d == null:
			push_warning("Bâtiment inconnu : %s" % id)
			continue
		for b in placed:
			world.demolish(b, 0.0)
		for cell in paths:
			world.bulldoze(cell)
		placed.clear()
		paths.clear()
		var y := 6 + band * 30
		band = 1 - band
		var x := 4
		var h := 0
		for r in 4:
			var b := world.place_building(d, Vector2i(x, y), true, r)
			if b:
				b.running = _running and d.is_ride()
				placed.append(b)
			x += d.footprint(r).x + 3
			h = maxi(h, d.footprint(r).y)
		# Un bout de chemin devant la rangée, pour juger de l'ensemble
		for px in range(2, x):
			if world.place_path(Vector2i(px, y + h)):
				paths.append(Vector2i(px, y + h))
		var center := world.cell_center(Vector2i(4 + (x - 4) / 2, y + h / 2)) + Vector2(0, -30)
		cam.position = center
		# Zoom maximal tant que les 4 versions tiennent dans l'écran
		var z := minf(_zoom, 1150.0 / ((x - 4) * 32.0 + 96.0))
		cam.zoom = Vector2(z, z)
		await _shot("%s" % d.id)


## Petite scène de parc composée : allées, place, commerces, attractions, végétation.
## Sert à juger le style d'ensemble (sol, lumière, cohérence) plutôt qu'un bâtiment seul.
func _park_scene(world: IsoWorld, cam: TouchCamera) -> void:
	world.set_process(false)
	var cx := 27
	var cy := 26
	# Allée est-ouest, allée nord-sud et une place au croisement
	for x in range(cx - 9, cx + 10):
		world.place_path(Vector2i(x, cy))
	for y in range(cy - 7, cy + 8):
		world.place_path(Vector2i(cx, y))
	for x in range(cx - 1, cx + 2):
		for y in range(cy - 1, cy + 2):
			world.place_path(Vector2i(x, y))
	var items := [
		# Nord de l'allée (façade vers le sud : orientation 0)
		[&"restaurant", Vector2i(cx - 8, cy - 2), 0], [&"burger", Vector2i(cx - 5, cy - 1), 0],
		[&"icecream", Vector2i(cx - 3, cy - 1), 0], [&"carousel", Vector2i(cx + 2, cy - 3), 0],
		[&"toilets", Vector2i(cx + 5, cy - 1), 0], [&"balloons", Vector2i(cx + 6, cy - 1), 0],
		[&"souvenirs", Vector2i(cx + 7, cy - 1), 0],
		# Sud de l'allée (façade vers le nord : orientation 2)
		[&"ferris_wheel", Vector2i(cx - 8, cy + 1), 2], [&"teacups", Vector2i(cx - 4, cy + 1), 2],
		[&"fountain", Vector2i(cx - 2, cy + 2), 0], [&"bumper_cars", Vector2i(cx + 2, cy + 2), 2],
		[&"lounge", Vector2i(cx + 6, cy + 1), 2],
		# Le long de l'allée nord-sud
		[&"hotdog", Vector2i(cx - 1, cy - 4), 1], [&"drinks", Vector2i(cx - 1, cy - 5), 1],
		[&"crepes", Vector2i(cx + 1, cy - 5), 3], [&"coffee", Vector2i(cx + 1, cy - 6), 3],
		[&"bench", Vector2i(cx - 1, cy - 3), 1], [&"bench", Vector2i(cx + 1, cy + 3), 3],
	]
	for it in items:
		_place(world, Catalog.get_by_id(it[0]), it[1], it[2])
	# Lampadaires et fleurs au bord des allées, arbres derrière les bâtiments
	for x in [cx - 7, cx - 4, cx + 4, cx + 8]:
		_place(world, Catalog.get_by_id(&"lamp"), Vector2i(x, cy + 1), 0)
	for q in [Vector2i(cx - 1, cy - 2), Vector2i(cx + 1, cy - 2), Vector2i(cx - 1, cy + 3), Vector2i(cx + 1, cy - 3), Vector2i(cx - 2, cy - 1), Vector2i(cx + 2, cy + 1)]:
		_place(world, Catalog.get_by_id(&"flowers"), q, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 140:
		var q := Vector2i(rng.randi_range(cx - 12, cx + 12), rng.randi_range(cy - 10, cy + 10))
		if absi(q.y - cy) < 3 and absi(q.x - cx) < 10:
			continue
		_place(world, Catalog.get_by_id(&"tree" if rng.randf() < 0.85 else &"hedge"), q, 0)
	# Visiteurs et employés répartis sur les allées
	var path_cells: Array[Vector2i] = []
	for x in range(cx - 9, cx + 10):
		path_cells.append(Vector2i(x, cy))
	for y in range(cy - 7, cy + 8):
		path_cells.append(Vector2i(cx, y))
	for i in 46:
		world.spawn_visitor(true)
		var v: Node2D = world.objects.get_child(world.objects.get_child_count() - 1)
		var q: Vector2i = path_cells[rng.randi_range(0, path_cells.size() - 1)]
		v.cell = q
		v.position = world.cell_center(q) + v._offset
		v._last_pos = v.position
	for r in [Staff.Role.CLEANER, Staff.Role.MECHANIC, Staff.Role.SECURITY]:
		var st := Staff.new()
		st.setup(world, r, path_cells[rng.randi_range(0, path_cells.size() - 1)])
		world.objects.add_child(st)
		world.staff.append(st)
	cam.position = world.cell_center(Vector2i(cx, cy)) + Vector2(0, -40)
	cam.zoom = Vector2(_zoom, _zoom)
	await _shot("scene_parc")
	cam.position = world.cell_center(Vector2i(cx, cy)) + Vector2(0, -10)
	cam.zoom = Vector2(4.5, 4.5)
	await _shot("scene_visiteurs")
	if _sprites3d:
		# Comparaison dessin en code / sprites 3D, mêmes cadrages
		cam.position = world.cell_center(Vector2i(cx, cy)) + Vector2(48, -70)
		cam.zoom = Vector2(3.0, 3.0)
		await _shot("compare_code")
		BuildingArt.use_3d_sprites = true
		for b in world.buildings:
			b.queue_redraw()
		await _shot("compare_3d")
		cam.position = world.cell_center(Vector2i(cx, cy)) + Vector2(0, -40)
		cam.zoom = Vector2(_zoom, _zoom)
		await _shot("scene_parc_3d")
		BuildingArt.use_3d_sprites = false
		for b in world.buildings:
			b.queue_redraw()
	# Vue plus large : bord de la carte, socle et mer
	cam.position = world.cell_center(Vector2i(IsoWorld.MAP_SIZE.x - 8, IsoWorld.MAP_SIZE.y - 8))
	cam.zoom = Vector2(0.6, 0.6)
	await _shot("scene_bord")
	cam.position = world.cell_center(Vector2i(cx, cy)) + Vector2(0, -20)
	cam.zoom = Vector2(0.75, 0.75)
	await _shot("scene_large")


func _shot(name: String) -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("  ", path)
