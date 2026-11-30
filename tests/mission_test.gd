extends Node
## Test des missions : génère chaque carte, vérifie que le départ est constructible,
## teste le zoo (besoins, soigneur) et la victoire / défaite d'une mission.
## godot --headless --path . res://tests/mission_test.tscn
## Avec affichage : -- --shots=/tmp/dossier  (une capture par carte)

var _shots := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.get_slice("=", 1)
	SaveGame.PATH = "user://mtest_save.json"
	SaveGame.MISSION_PATH = "user://mtest_mission.json"
	Progress.PATH = "user://mtest_profile.json"
	Progress.reset_profile()

	for c in Campaigns.all():
		for m in c.missions:
			await _check_map(m)
	print("Après cartes : tickets=%d étoiles=%s" % [Progress.tokens, Progress.mission_stars])
	await _check_zoo()
	await _check_win_and_loss()
	print("MISSIONS OK")
	get_tree().quit()


func _start(id: String) -> Node:
	Progress.start_mission(id, true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	return main


func _stop(main: Node) -> void:
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _check_map(m: Dictionary) -> void:
	var main := await _start(m.id)
	var world: IsoWorld = main.get_node("World")
	var free := 0
	var owned := 0
	for x in IsoWorld.MAP_SIZE.x:
		for y in IsoWorld.MAP_SIZE.y:
			var c := Vector2i(x, y)
			if world.is_owned(c):
				owned += 1
				if world.is_free(c) or (world.building_at(c) and world.building_at(c).natural):
					free += 1
	var rocks := 0
	var water := 0
	for c in world.terrain:
		if world.terrain[c] == IsoWorld.T_ROCK:
			rocks += 1
		else:
			water += 1
	var trees := 0
	for b in world.buildings:
		if b.natural:
			trees += 1
	print("%-22s %-9s rochers=%4d eau=%4d arbres=%4d départ libre=%d/%d argent=%d" % [m.name, m.terrain, rocks, water, trees, free, owned, GameState.money])
	assert(free > owned * 0.45, "pas assez de place au départ : " + m.id)
	assert(world.is_walkable(world.entrance_cell + Vector2i(0, -6)))
	assert(GameState.money >= int(m.money))
	assert(Objectives.in_mission())
	if _shots != "":
		var hud: Hud = main.get_node("HUD")
		hud.close_panels()
		var cam: Camera2D = main.get_node("Camera")
		cam.zoom = Vector2(0.45, 0.45)
		cam.position = world.cell_center(Vector2i(32, 36))
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shots.path_join("map_%s.png" % m.id))
	await _stop(main)


func _check_zoo() -> void:
	var main := await _start("c2_zoo")
	var world: IsoWorld = main.get_node("World")
	GameState.money = 100000
	var e := world.entrance_cell
	for i in range(7, 14):
		world.place_path(e + Vector2i(0, -i))
	# On dégage les arbres sauvages autour pour tester le besoin de végétation
	for b in world.buildings.duplicate():
		if b.natural and Vector2(b.origin - e).length() < 14.0:
			world.demolish(b)
	var pen := world.place_building(Catalog.get_by_id(&"zoo_rabbits"), e + Vector2i(1, -10))
	assert(pen != null)
	world.update_zoo(1.0)
	print("Lapins sans arbres : besoins ", pen.needs_met)
	assert(pen.needs_met.plantes < 1.0)
	world.place_building(Catalog.get_by_id(&"tree"), e + Vector2i(3, -8))
	world.place_building(Catalog.get_by_id(&"flowers"), e + Vector2i(3, -9))
	world.update_zoo(1.0)
	assert(pen.needs_met.plantes >= 1.0)
	# Sans soigneur la nourriture baisse, le soigneur remplit la gamelle
	pen.fed = 20.0
	world.update_zoo(1.0)
	assert(pen.needs_met.nourriture < 1.0)
	world.hire(Staff.Role.KEEPER)
	var t := 0.0
	while pen.fed < 90.0 and t < 40.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	print("Soigneur : nourri en %.1f s (nourriture %d)" % [t, int(pen.fed)])
	assert(pen.fed >= 90.0)
	# Le bruit d'une attraction à sensations dérange les flamants
	var fl := world.place_building(Catalog.get_by_id(&"zoo_flamingos"), e + Vector2i(-4, -12))
	assert(fl != null)
	world.update_zoo(1.0)
	assert(fl.needs_met.calme == 1.0)
	world.place_building(Catalog.get_by_id(&"twister"), e + Vector2i(-4, -15))
	world.update_zoo(1.0)
	assert(fl.needs_met.calme == 0.0)
	print("Zoo OK : bien-être moyen %d" % int(world.average_welfare()))
	# Sauvegarde / rechargement de la mission (terrain + animaux)
	var n_terrain := world.terrain.size()
	assert(SaveGame.save(world))
	assert(SaveGame.saved_mission_id() == "c2_zoo")
	await _stop(main)
	Progress.start_mission("c2_zoo", false)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	world = main.get_node("World")
	assert(world.terrain.size() == n_terrain)
	assert(world.enclosure_count() == 2)
	assert(world.staff_count(Staff.Role.KEEPER) == 1)
	print("Rechargement mission OK : %d cases de terrain, %d enclos" % [n_terrain, world.enclosure_count()])
	await _stop(main)


func _check_win_and_loss() -> void:
	# Victoire : objectifs atteints -> étoiles, tickets et déblocages
	var main := await _start("c1_pre")
	var world: IsoWorld = main.get_node("World")
	var won := [-1]
	Objectives.mission_won.connect(func(s: int) -> void: won[0] = s)
	GameState.money = 50000
	var e := world.entrance_cell
	for i in range(7, 14):
		world.place_path(e + Vector2i(0, -i))
	for k in 3:
		world.place_building(Catalog.get_by_id(&"carousel"), e + Vector2i(1, -7 - k * 2))
	GameState.visitors_in_park = 30
	await get_tree().create_timer(0.8).timeout
	print("Victoire : %d étoile(s), tickets %d, pizzeria débloquée : %s" % [won[0], Progress.tokens, Progress.is_unlocked(Catalog.get_by_id(&"pizza"))])
	assert(won[0] == 3)
	assert(Progress.stars_of("c1_pre") == 3)
	assert(Progress.is_unlocked(Catalog.get_by_id(&"pizza")))
	assert(Progress.mission_open(Campaigns.all()[0], 1))
	GameState.visitors_in_park = 0
	await _stop(main)
	# Défaite : date limite dépassée
	main = await _start("c1_fete")
	var lost := [false]
	Objectives.mission_lost.connect(func() -> void: lost[0] = true)
	GameState.day = int(Objectives.mission.days) + 1
	Objectives.on_day_passed()
	assert(lost[0])
	print("Défaite OK")
	await _stop(main)
	# Boutique
	Progress.add_tokens(100)
	var coaster := Catalog.get_by_id(&"coaster")
	assert(not Progress.is_unlocked(coaster))
	assert(Progress.buy(coaster))
	assert(Progress.is_unlocked(coaster))
	print("Boutique OK : montagnes russes achetées (%d tickets), reste %d" % [Progress.price_of(coaster), Progress.tokens])
