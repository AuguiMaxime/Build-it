extends Node
## Captures pour la fiche Play Store : construit un beau parc, le fait vivre
## quelques jours, puis photographie différentes vues du jeu en 1920x1080.
##   godot --path . --resolution 1920x1080 res://tests/store_shots.tscn -- --out=DOSSIER

var _out := ""
var main: Node
var world: IsoWorld
var hud: Hud
var cam: TouchCamera
var ctrl: BuildController


func _ready() -> void:
	SaveGame.PATH = "user://store_shots_save.json" # ne touche pas à la vraie partie
	SaveGame.MISSION_PATH = "user://store_shots_save_mission.json"
	Progress.PATH = "user://store_shots_save_profile.json"
	Progress.load_profile()
	Progress.settings["tutorial_done"] = true
	Progress.start_sandbox(false)
	for d in Catalog.all():
		Progress.unlocked[d.id] = true
	SaveGame.delete()
	GameState.reset()
	seed(42)
	_out = ProjectSettings.globalize_path("res://store/raw")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)

	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	GameState.money = 2_000_000
	world = main.get_node("World")
	hud = main.get_node("HUD")
	cam = main.get_node("Camera")
	ctrl = main.get_node("BuildController")
	hud.close_panels()
	_build_park()
	print("Parc construit : %d bâtiments" % world.buildings.size())

	# Le parc vit quelques jours pour se remplir de visiteurs et d'avis
	GameState.popularity = 70.0
	GameState.set_speed(8.0)
	var t := 0.0
	while t < 260.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	GameState.set_speed(1.0)
	GameState.money = 184_250
	GameState.income_yesterday = {"entrees": 3120, "boutiques": 5480}
	GameState.expense_yesterday = {"entretien": 2950, "salaires": 150}
	_fake_reviews()
	print("Visiteurs : %d, popularité %d, avis %d" % [GameState.visitors_in_park, GameState.popularity, GameState.review_count])

	var e := world.entrance_cell
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bg="):
			# Fond du menu principal : le parc sans interface
			hud.close_panels()
			hud.visible = false
			cam.position = world.cell_center(e + Vector2i(-2, -15))
			cam.zoom = Vector2(1.15, 1.15)
			for i in 20:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
			img.save_jpg(a.trim_prefix("--bg="), 0.86)
			print("Fond du menu : ", a.trim_prefix("--bg="))
			get_tree().quit()
			return
	# 1. Vue d'ensemble
	await _shot("1_parc", e + Vector2i(0, -13), 0.85, func() -> void: pass)
	# 2. Gros plan sur les attractions et la foule
	await _shot("2_attractions", e + Vector2i(-6, -19), 1.6, func() -> void: pass, true)
	# 3. Placement d'un bâtiment avec sa fiche
	await _shot("3_construction", e + Vector2i(9, -7), 1.35, func() -> void:
		hud._select_category(BuildingData.Category.THRILL)
		ctrl.select_building(Catalog.get_by_id(&"drop_tower"))
		ctrl._move_ghost(ctrl._nearest_free_cell(e + Vector2i(10, -6)))
		ctrl.mode_changed.emit("Glissez l'aperçu pour l'ajuster, puis « Construire »")
		hud._show_detail(Catalog.get_by_id(&"drop_tower")))
	ctrl.cancel()
	# 4. Tableau de bord (jauges)
	await _shot("4_tableau_de_bord", e + Vector2i(0, -13), 0.9, func() -> void:
		hud._toggle_panel(hud._dash)
		hud._show_dash_page("gauges"))
	# 5. Avis des visiteurs
	await _shot("5_avis", e + Vector2i(0, -13), 0.9, func() -> void:
		hud._toggle_panel(hud._dash)
		hud._show_dash_page("reviews"))
	# 6. Agrandir le terrain
	await _shot("6_terrain", e + Vector2i(0, -16), 0.55, func() -> void:
		ctrl.select_land())
	ctrl.cancel()
	print("Captures : ", _out)
	get_tree().quit()


func _shot(name: String, at: Vector2i, zoom: float, setup: Callable, show_popup := false) -> void:
	hud.close_panels()
	cam.position = world.cell_center(at)
	cam.zoom = Vector2(zoom, zoom)
	setup.call()
	hud._toast_time = 0.0
	hud._toast_panel.visible = false
	hud._popup_time = 0.0
	hud._popup.visible = false
	if show_popup:
		for r in GameState.reviews:
			if r.stars == 5:
				hud._last_popup_ms = -100000
				hud._on_review_added(r)
				hud._popup_time = 100.0
				break
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("  ", path)
	hud.close_panels()


## Des avis variés, écrits par le vrai générateur à partir de l'état du parc.
func _fake_reviews() -> void:
	for i in 40:
		var v := Visitor.new()
		v.profile = Visitor.PROFILES.keys().pick_random()
		v.happiness = randf_range(55.0, 100.0)
		var r := ReviewWriter.write(v)
		r.day = GameState.day - (40 - i) / 10
		GameState.add_review(r)
		v.free()
	GameState.review_count = 1287
	GameState.review_sum = int(1287 * 4.4)
	GameState.review_recent = 4.4


# =====================================================================================
# Construction d'un parc vitrine
# =====================================================================================

func _build_park() -> void:
	var e := world.entrance_cell
	# Terrain : un grand rectangle autour de l'entrée
	for cx in range(2, 6):
		for cy in range(3, 8):
			world.owned_chunks[Vector2i(cx, cy)] = true
	world.highlighted_chunk = Vector2i(-1, -1)
	world.land_bought = 3

	# Réseau d'allées : avenue principale + rues transversales + boucles
	for y in range(e.y - 30, e.y):
		world.place_path(Vector2i(e.x, y))
	for row in [e.y - 6, e.y - 14, e.y - 22, e.y - 29]:
		for x in range(e.x - 12, e.x + 13):
			world.place_path(Vector2i(x, row))
	for col in [e.x - 12, e.x + 12]:
		for y in range(e.y - 29, e.y - 5):
			world.place_path(Vector2i(col, y))

	var plan := [
		# Attractions
		[&"ferris_wheel", Vector2i(-4, -17)], [&"carousel", Vector2i(3, -9)], [&"coaster", Vector2i(-8, -26)],
		[&"pirate_ship", Vector2i(5, -17)], [&"swing_ride", Vector2i(8, -25)], [&"haunted_house", Vector2i(-9, -10)],
		[&"bumper_cars", Vector2i(-4, -9)], [&"teacups", Vector2i(8, -9)], [&"log_flume", Vector2i(2, -26)],
		[&"drop_tower", Vector2i(-9, -17)], [&"balloon_ride", Vector2i(9, -17)], [&"mini_train", Vector2i(-4, -25)],
		# Restauration, boissons, boutiques
		[&"hotdog", Vector2i(-1, -3)], [&"drinks", Vector2i(1, -3)], [&"icecream", Vector2i(-2, -12)],
		[&"restaurant", Vector2i(2, -13)], [&"burger", Vector2i(-6, -20)], [&"pizza", Vector2i(6, -20)],
		[&"coffee", Vector2i(-1, -20)], [&"smoothie", Vector2i(10, -12)], [&"crepes", Vector2i(-10, -13)],
		[&"balloons", Vector2i(1, -7)], [&"souvenirs", Vector2i(-1, -7)], [&"candy", Vector2i(4, -12)],
		[&"photo", Vector2i(-3, -21)], [&"toy_store", Vector2i(9, -4)],
		# Services
		[&"toilets", Vector2i(-2, -16)], [&"toilets", Vector2i(2, -21)], [&"restrooms", Vector2i(-9, -4)],
		[&"gazebo", Vector2i(5, -4)], [&"first_aid", Vector2i(-6, -4)],
		# Décor marquant
		[&"fountain", Vector2i(-3, -4)], [&"statue", Vector2i(3, -4)], [&"pond", Vector2i(10, -27)],
		[&"flower_arch", Vector2i(-1, -1)],
	]
	for item in plan:
		_place_near(Catalog.get_by_id(item[0]), e + item[1])

	# Bancs, poubelles et lampadaires le long des allées
	var i := 0
	for c in world.path_cells():
		i += 1
		if i % 7 == 0:
			_place_side(Catalog.get_by_id(&"bin"), c)
		elif i % 7 == 3:
			_place_side(Catalog.get_by_id(&"bench"), c)
		elif i % 7 == 5:
			_place_side(Catalog.get_by_id(&"lamp"), c)
	# Verdure partout ailleurs sur le terrain
	var decor := [&"tree", &"tree", &"tree", &"flowers", &"hedge", &"palm", &"flowers"]
	for x in range(e.x - 15, e.x + 16):
		for y in range(e.y - 33, e.y):
			var c := Vector2i(x, y)
			if world.is_free(c) and randf() < 0.32:
				world.place_building(Catalog.get_by_id(decor.pick_random()), c, true)
	world.hire(Staff.Role.CLEANER)
	world.hire(Staff.Role.CLEANER)
	world.hire(Staff.Role.MECHANIC)
	world.update_ratings()


## Pose un bâtiment au plus près de la cible, façade vers une allée.
func _place_near(d: BuildingData, target: Vector2i) -> void:
	for r in range(0, 8):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var cell := target + Vector2i(dx, dy)
				var rot := world.best_rotation(cell, d)
				if rot < 0:
					continue
				var origin := cell - (d.footprint(rot) - Vector2i.ONE) / 2
				if world.can_place(d, origin, null, rot):
					var b := world.place_building(d, origin, true, rot)
					if b and b.can_upgrade() and randf() < 0.3:
						b.upgrade()
					return
	push_warning("Pas de place pour %s" % d.id)


## Petit objet posé juste à côté d'une allée.
func _place_side(d: BuildingData, path_cell: Vector2i) -> void:
	for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Vector2i = path_cell + n
		if world.is_free(c):
			world.place_building(d, c, true, world.best_rotation(c, d) if world.best_rotation(c, d) >= 0 else 0)
			return
