extends Node
## Test de fumée : construit un parc, simule plusieurs jours et vérifie les systèmes.
## godot --headless --path . res://tests/smoke_test.tscn
## Captures (nécessite un affichage) : -- --shot=/tmp/a.png --shot-park=/tmp/b.png


func _ready() -> void:
	SaveGame.PATH = "user://test_save.json" # ne touche pas à la vraie partie
	SaveGame.MISSION_PATH = "user://test_save_mission.json"
	Progress.PATH = "user://test_save_profile.json"
	Progress.load_profile()
	Progress.start_sandbox(false)
	SaveGame.delete()
	GameState.reset()
	Objectives.reset()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var world: IsoWorld = main.get_node("World")
	var hud: Hud = main.get_node("HUD")
	hud.close_panels()
	var e := world.entrance_cell

	# --- Construction ---
	for i in range(7, 16):
		assert(world.place_path(e + Vector2i(0, -i)))
	for x in range(-6, 7):
		world.place_path(e + Vector2i(x, -10))
	var carousel := _place(world, &"carousel", e + Vector2i(1, -6))
	_place(world, &"bumper_cars", e + Vector2i(1, -9))
	var hotdog := _place(world, &"hotdog", e + Vector2i(-1, -4))
	_place(world, &"drinks", e + Vector2i(-1, -5))
	_place(world, &"toilets", e + Vector2i(1, -3))
	_place(world, &"bin", e + Vector2i(-1, -3))
	_place(world, &"bench", e + Vector2i(1, -2))
	_place(world, &"tree", e + Vector2i(-2, -8))
	_place(world, &"balloons", e + Vector2i(-1, -7))
	assert(not world.access_cells(carousel).is_empty())
	assert(not world.can_place(Catalog.get_by_id(&"carousel"), e + Vector2i(1, -6)))
	world.hire(Staff.Role.CLEANER)
	world.hire(Staff.Role.MECHANIC)
	print("Argent après construction : ", GameState.money)

	# --- Terrain : hors parcelle = interdit, puis achat d'une parcelle voisine ---
	var outside := e + Vector2i(0, -20)
	assert(not world.is_owned(outside))
	assert(not world.place_path(outside))
	var ch := world.chunk_of(outside + Vector2i(0, 4))
	assert(world.can_buy_chunk(ch))
	var price := world.land_price()
	var money_before := GameState.money
	assert(world.buy_chunk(ch))
	assert(GameState.money == money_before - price and world.land_price() > price)
	assert(world.place_path(outside + Vector2i(0, 4)))

	# --- Placement en 2 temps + annulation ---
	var ctrl: BuildController = main.get_node("BuildController")
	var nb := world.buildings.size()
	ctrl.select_building(Catalog.get_by_id(&"flowers"))
	ctrl.confirm() # pas encore posé : ne fait rien
	ctrl._on_tap(world.cell_center(e + Vector2i(2, -12)))
	ctrl._on_tap(world.cell_center(e + Vector2i(3, -12))) # on le déplace
	assert(world.buildings.size() == nb) # rien n'est construit tant qu'on ne valide pas
	ctrl.confirm()
	assert(world.building_at(e + Vector2i(3, -12)) != null)
	assert(world.buildings.size() == nb + 1)
	money_before = GameState.money
	ctrl.undo()
	assert(world.buildings.size() == nb and GameState.money == money_before + 60)
	ctrl.cancel()

	# --- Déplacement d'un bâtiment ---
	var tree := world.building_at(e + Vector2i(-2, -8))
	ctrl.start_move(tree)
	ctrl._move_ghost(e + Vector2i(-3, -12))
	ctrl.confirm()
	assert(tree.origin == e + Vector2i(-3, -12) and world.building_at(e + Vector2i(-2, -8)) == null)

	# --- Orientation automatique : la façade se tourne vers le chemin ---
	var hd := Catalog.get_by_id(&"hotdog")
	assert(world.best_rotation(e + Vector2i(-1, -12), hd) == 1) # chemin à droite (+u)
	assert(world.best_rotation(e + Vector2i(1, -12), hd) == 3) # chemin à gauche (-u)
	assert(world.best_rotation(e + Vector2i(4, -9), hd) == 2) # chemin derrière (-v)
	ctrl.select_building(hd)
	ctrl._on_tap(world.cell_center(e + Vector2i(-1, -13)))
	ctrl.confirm()
	var oriented := world.building_at(e + Vector2i(-1, -13))
	assert(oriented != null and oriented.rot == 1)
	ctrl.cancel()
	var bc := Catalog.get_by_id(&"bumper_cars") # 3x2 : l'emprise pivote
	assert(bc.footprint(1) == Vector2i(2, 3))

	# --- Amélioration ---
	GameState.earn(2000, "objectifs")
	assert(world.upgrade_building(carousel) and carousel.level == 2 and carousel.capacity() == 8)

	# --- Simulation ---
	GameState.set_speed(8.0)
	var forced_breakdown := false
	var t := 0.0
	while t < 300.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if not forced_breakdown and t > 120.0:
			forced_breakdown = true
			carousel._break_down()
			assert(carousel.broken)
		if int(t) % 30 == 0 and int(t) != int(t - dt):
			print("t=%3d j=%d $=%d vis=%d pop=%.0f bonheur=%.0f propreté=%.0f déchets=%d obj=%d état manège=%.0f%s" % [
				t, GameState.day, GameState.money, GameState.visitors_in_park, GameState.popularity,
				GameState.avg_happiness, GameState.cleanliness, world.total_litter(), Objectives.index,
				carousel.condition, " PANNE" if carousel.broken else ""])
	assert(not carousel.broken) # le mécanicien est passé
	var gauges := PackedStringArray()
	for k in ParkRatings.GAUGES:
		gauges.append("%s=%d" % [k, int(GameState.rating(k))])
	print("Jauges : ", ", ".join(gauges))
	print("Conseils : ", GameState.advice.map(func(a): return a.text))
	print("Étoiles : %.1f, entrée juste : %d $" % [GameState.stars(), GameState.fair_entry_fee()])
	assert(Objectives.index >= 4)
	print("Plaintes : ", GameState.top_complaints(5))
	print("Avis : %d (note %.1f)" % [GameState.review_count, GameState.review_score()])
	for r in GameState.reviews.slice(0, 4):
		print("   %d★ %s (%s) : %s" % [r.stars, r.name, r.profile, r.text])
	assert(GameState.review_count > 0)
	print("Finances d'hier : +", GameState.income_yesterday, " -", GameState.expense_yesterday)

	# --- Captures optionnelles ---
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			await _shot(hud, func() -> void: hud.show_building(carousel), a.trim_prefix("--shot="))
		elif a.begins_with("--shot-park="):
			await _shot(hud, func() -> void: hud._toggle_panel(hud._dash), a.trim_prefix("--shot-park="))
		elif a.begins_with("--shot-fin="):
			await _shot(hud, func() -> void:
				hud._toggle_panel(hud._dash)
				hud._show_dash_page("finances"), a.trim_prefix("--shot-fin="))
		elif a.begins_with("--shot-reviews="):
			await _shot(hud, func() -> void:
				hud._toggle_panel(hud._dash)
				hud._show_dash_page("reviews"), a.trim_prefix("--shot-reviews="))
		elif a.begins_with("--shot-land="):
			await _shot(hud, func() -> void:
				main.get_node("Camera").zoom = Vector2(0.6, 0.6)
				main.get_node("BuildController").select_land(), a.trim_prefix("--shot-land="))
			main.get_node("BuildController").cancel()
			main.get_node("Camera").zoom = Vector2(1.5, 1.5)
		elif a.begins_with("--shot-build="):
			await _shot(hud, func() -> void:
				hud._select_category(BuildingData.Category.THRILL)
				main.get_node("BuildController").select_building(Catalog.get_by_id(&"pirate_ship"))
				main.get_node("BuildController")._on_tap(main.get_node("World").cell_center(main.get_node("World").entrance_cell + Vector2i(3, -13))), a.trim_prefix("--shot-build="))
	GameState.set_speed(8.0)

	# --- Prix (seuls les commerces vendent, les attractions sont gratuites) ---
	assert(carousel.ticket_price == 0 and is_equal_approx(carousel.value_factor(), 1.0))
	assert(is_equal_approx(hotdog.value_factor(), 1.0))
	hotdog.change_price(20)
	assert(hotdog.value_factor() < 0.3)
	hotdog.change_price(-19)
	assert(carousel.total_riders > 0 and hotdog.total_revenue > 0)
	var hotdog_origin := hotdog.origin

	# --- Sauvegarde / rechargement ---
	assert(SaveGame.save(world))
	var money_saved := GameState.money
	var day_saved := GameState.day
	var paths_saved := world.path_cells().size()
	var buildings_saved := world.buildings.size()
	var litter_saved := world.total_litter()
	var obj_saved := Objectives.index
	var carousel_origin := carousel.origin
	main.queue_free()
	await get_tree().process_frame
	GameState.reset()
	Objectives.reset()
	var main2: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main2) # _ready (et donc le chargement) s'exécute ici, avant tout spawn
	var world2: IsoWorld = main2.get_node("World")
	assert(GameState.money == money_saved and GameState.day == day_saved)
	assert(world2.path_cells().size() == paths_saved)
	assert(world2.buildings.size() == buildings_saved)
	assert(world2.total_litter() == litter_saved)
	assert(world2.staff_count(Staff.Role.CLEANER) == 1 and world2.staff_count(Staff.Role.MECHANIC) == 1)
	assert(Objectives.index == obj_saved)
	var c2 := world2.building_at(carousel_origin)
	assert(c2 != null and c2.ticket_price == 0)
	assert(world2.building_at(hotdog_origin).ticket_price == 6)
	assert(c2.level == 2 and world2.owned_chunks.size() == 5 and world2.land_bought == 1)
	assert(world2.building_at(e + Vector2i(-1, -13)).rot == 1)
	assert(GameState.reviews.size() > 0)
	print("Rechargement OK : %d $, jour %d, %d chemins, %d bâtiments, %d déchets, objectif %d" % [
		GameState.money, GameState.day, paths_saved, buildings_saved, litter_saved, Objectives.index])

	# --- Gains hors-ligne (simulés : sauvegarde vieille de 30 min) ---
	SaveGame._apply_offline_gains(Time.get_unix_time_from_system() - 1800.0)
	print("Hors-ligne : %d $ pour %d min (bénéfice d'hier %d)" % [SaveGame.last_offline_gain, SaveGame.last_offline_minutes, GameState.net_yesterday()])

	# --- Déchets : l'agent d'entretien nettoie une case sale éloignée ---
	var dirty := world2.entrance_cell + Vector2i(6, -10)
	assert(world2.is_walkable(dirty))
	world2.add_litter(dirty, 3)
	assert(world2.litter_at(dirty) == 3 and GameState.cleanliness < 100.0)
	GameState.set_speed(8.0)
	var waited := 0.0
	while world2.litter_at(dirty) > 0 and waited < 60.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	assert(world2.litter_at(dirty) == 0)
	print("Déchets ramassés en %.0f s de jeu" % waited)

	# --- Les charges peuvent faire passer dans le rouge, on ne peut plus rien acheter ---
	GameState.money = 30
	GameState.charge(500, "salaires")
	assert(GameState.money == -470)
	assert(not GameState.spend(10))
	GameState.money = 5000

	# --- Personnel / bulldozer ---
	assert(world2.fire(Staff.Role.CLEANER))
	assert(world2.staff_count(Staff.Role.CLEANER) == 0)
	assert(world2.bulldoze(c2.origin))
	await get_tree().process_frame
	assert(world2.buildings.size() == buildings_saved - 1)
	SaveGame.delete()
	print("SMOKE OK")
	get_tree().quit()


func _place(world: IsoWorld, id: StringName, origin: Vector2i) -> Building:
	var b := world.place_building(Catalog.get_by_id(id), origin)
	assert(b != null, "placement impossible : %s" % id)
	return b


func _shot(hud: Hud, open: Callable, path: String) -> void:
	GameState.set_speed(1.0)
	open.call()
	if GameState.reviews.size() > 0:
		hud._last_popup_ms = -100000
		hud._on_review_added(GameState.reviews[0])
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	hud.close_panels()
