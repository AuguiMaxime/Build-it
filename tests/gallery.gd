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
## Sous Windows : tools/render_gallery.ps1 fait tout ça pour toi.

var _out := ""
var _only: PackedStringArray = []
var _zoom := 2.0
var _running := true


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

	if _only.is_empty():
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


func _shot(name: String) -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("  ", path)
