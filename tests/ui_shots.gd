extends Node
## Captures de l'interface : menu, campagne, boutique, zoo, fiche et fin de mission.
##   godot --path . --resolution 1280x720 res://tests/ui_shots.tscn -- --out=DOSSIER

var _out := "/tmp/ui"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	SaveGame.PATH = "user://ui_save.json"
	SaveGame.MISSION_PATH = "user://ui_mission.json"
	Progress.PATH = "user://ui_profile.json"
	Progress.reset_profile()
	Progress.settings["tutorial_done"] = true
	var lang := "fr"
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--lang="):
			lang = a2.trim_prefix("--lang=")
	Lang.set_lang(lang)
	SaveGame.delete(SaveGame.PATH)
	SaveGame.delete(SaveGame.MISSION_PATH)
	Progress.tokens = 46
	Progress.mission_stars = {"c1_pre": 3, "c1_fete": 2, "c1_lac": 3, "c1_foret": 1}
	for id in ["pizza", "souvenirs", "bumper_cars", "coffee", "animal_goat", "animal_flamingo", "fountain", "haunted_house"]:
		Progress.unlocked[StringName(id)] = true

	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await _snap("menu_1_accueil")
	menu._show(menu._campaign_screen)
	await _snap("menu_2_campagne")
	menu._selected_campaign = Campaigns.all()[1]
	menu._selected_mission = {}
	menu._refresh_campaigns()
	await _snap("menu_3_campagne_zoo")
	menu._show(menu._shop_screen)
	await _snap("menu_4_boutique")
	menu._show(menu._home)
	Progress.achievements = {"first_ride": 1, "visitors_50": 2, "thrill": 3}
	menu._open_achievements()
	await _snap("menu_5_succes")
	menu._open_settings()
	await _snap("menu_6_reglages")
	menu.queue_free()
	await get_tree().process_frame

	# Mission zoo : on construit quelques enclos
	for d in Catalog.all():
		Progress.unlocked[d.id] = true
	for a in Animals.ORDER:
		Progress.unlocked[Animals.unlock_key(a)] = true
	Progress.start_mission("c2_zoo", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var hud: Hud = main.get_node("HUD")
	var world: IsoWorld = main.get_node("World")
	var cam: Camera2D = main.get_node("Camera")
	await _snap("jeu_1_briefing")
	hud.close_panels()
	var tuto := Tutorial.new(hud, world)
	hud._root.add_child(tuto)
	tuto._i = 2
	tuto._show_step()
	await _snap("jeu_0_tutoriel")
	tuto.queue_free()
	hud.show_achievement(Achievements.all()[1])
	await get_tree().create_timer(0.6).timeout
	await _snap("jeu_0b_succes")
	GameState.money = 200000
	var e := world.entrance_cell
	for b in world.buildings.duplicate():
		if b.natural and Vector2(b.origin - e).length() < 16.0:
			world.demolish(b)
	for x in range(-16, 17, 8):
		world.own_chunk_of(e + Vector2i(x, -20))
	for i in range(7, 18):
		world.place_path(e + Vector2i(0, -i))
	for x in range(-9, 10):
		world.place_path(e + Vector2i(x, -12))
	var pens := [[&"zoo_pen_4", Vector2i(1, -11), "savane", [&"elephant", &"elephant"]],
		[&"zoo_pen_4", Vector2i(-5, -11), "savane", [&"giraffe", &"giraffe", &"zebra", &"zebra"]],
		[&"zoo_pen_3", Vector2i(-7, -16), "banquise", [&"penguin", &"penguin", &"penguin", &"penguin"]],
		[&"zoo_pen_4", Vector2i(1, -17), "rocheux", [&"lion", &"lion"]],
		[&"zoo_pen_3", Vector2i(6, -16), "marais", [&"flamingo", &"flamingo", &"flamingo", &"hippo"]],
		[&"zoo_pen_3", Vector2i(-4, -16), "prairie", []],
		[&"zoo_pen_2", Vector2i(2, -6), "prairie", [&"rabbit", &"rabbit", &"rabbit"]]]
	for p in pens:
		var d := Catalog.get_by_id(p[0])
		var o: Vector2i = e + p[1]
		var r := world.best_rotation(o + (d.footprint(0) - Vector2i.ONE) / 2, d)
		var b := world.place_building(d, o, false, maxi(0, r))
		if b == null:
			print("  impossible : ", p[0], p[1])
			continue
		world.set_habitat(b, p[2])
		for a in p[3]:
			world.add_animal(b, a)
	for c in [Vector2i(6, -9), Vector2i(-8, -9), Vector2i(-5, -7), Vector2i(4, -8), Vector2i(-2, -4), Vector2i(3, -4), Vector2i(-9, -13), Vector2i(9, -13)]:
		world.place_building(Catalog.get_by_id(&"tree"), e + c)
	world.place_building(Catalog.get_by_id(&"rocks"), e + Vector2i(5, -17))
	world.place_building(Catalog.get_by_id(&"pond"), e + Vector2i(-9, -11))
	world.hire(Staff.Role.KEEPER)
	world.hire(Staff.Role.KEEPER)
	GameState.visitors_in_park = 0
	GameState.set_speed(4.0)
	await get_tree().create_timer(12.0).timeout
	GameState.set_speed(1.0)
	cam.position = world.cell_center(e + Vector2i(-1, -12))
	cam.zoom = Vector2(1.45, 1.45)
	hud._select_category(BuildingData.Category.ZOO)
	await _snap("jeu_2_zoo")
	var pen := world.building_at(e + Vector2i(1, -11))
	if pen:
		controller_select(main, pen)
		await _snap("jeu_3_enclos")
	var empty := world.building_at(e + Vector2i(-4, -16))
	if empty:
		controller_select(main, empty)
		await _snap("jeu_3b_enclos_vide")
	hud.close_panels()
	hud.show_mission_end(Objectives.mission, 3, 15)
	await _snap("jeu_4_victoire")
	hud._mission_overlay.visible = false
	hud.show_mission_end(Objectives.mission, 0, 0)
	await _snap("jeu_5_defaite")
	hud._mission_overlay.visible = false
	hud.open_shop(BuildingData.Category.ZOO)
	await _snap("jeu_6_boutique")
	hud.close_panels()

	# --- Gestion « tycoon » : attractions, thème, visiteur, tableaux de bord, nuit ---
	world.place_building(Catalog.get_by_id(&"pirate_ship"), e + Vector2i(-8, -15))
	world.place_building(Catalog.get_by_id(&"th_pirate_mast"), e + Vector2i(-9, -10))
	world.place_building(Catalog.get_by_id(&"th_treasure"), e + Vector2i(-6, -10))
	world.place_building(Catalog.get_by_id(&"th_rocket"), e + Vector2i(7, -11))
	world.place_building(Catalog.get_by_id(&"th_mushroom"), e + Vector2i(-3, -13))
	world.place_building(Catalog.get_by_id(&"th_tower"), e + Vector2i(-1, -13))
	world.place_building(Catalog.get_by_id(&"th_cactus"), e + Vector2i(3, -13))
	world.place_building(Catalog.get_by_id(&"th_planet"), e + Vector2i(5, -13))
	for c in [Vector2i(-1, -9), Vector2i(1, -9), Vector2i(-1, -15), Vector2i(1, -14)]:
		world.place_building(Catalog.get_by_id(&"lamp"), e + c)
	var bench := world.place_building(Catalog.get_by_id(&"bench"), e + Vector2i(-3, -11))
	world.hire(Staff.Role.SECURITY)
	world.hire(Staff.Role.ENTERTAINER)
	world.buildings_changed.emit()
	for i in 12:
		GameState.history.append({"day": i + 1, "income": 900 + i * 140 + randi() % 300, "costs": 700 + i * 60,
			"profit": 200 + i * 80 - (400 if i == 4 else 0), "money": 12000 + i * 1500, "visitors": 40 + i * 9,
			"pop": 30 + i * 3})
	GameState.set_speed(4.0)
	await get_tree().create_timer(6.0).timeout
	GameState.set_speed(1.0)
	if bench:
		bench.vandalize()
	var vis: Visitor = null
	for c in world.objects.get_children():
		if c is Visitor and (c as Visitor).state != Visitor.State.LEAVING:
			vis = c
			break
	if vis:
		vis.think("Ce bateau pirate était génial !", true)
		vis.think("Les toilettes sont trop loin.", false)
		vis.nausea = 35.0
		main.get_node("BuildController").visitor_selected.emit(vis)
		cam.position = vis.global_position
		await _snap("jeu_7_visiteur")
		hud._clear_visitor()
	hud.close_panels()
	GameState.start_campaign("radio")
	GameState.take_loan(15000, world.park_value())
	GameState.set_research(2, "attractions")
	GameState.research_points = 900
	for page in ["charts", "marketing", "bank", "research"]:
		hud._open_panel(hud._dash)
		hud._show_dash_page(page)
		await _snap("jeu_8_tableau_" + page)
	hud.close_panels()
	hud._toggle_panel(hud._staff_panel)
	await _snap("jeu_9_personnel")
	hud.close_panels()
	cam.position = world.cell_center(e + Vector2i(-2, -12))
	cam.zoom = Vector2(1.3, 1.3)
	GameState._day_timer = GameState.DAY_LENGTH * 0.86
	GameState.set_speed(0.0)
	await _snap("jeu_10_nuit")
	GameState._day_timer = GameState.DAY_LENGTH * 0.3
	# Relief : une colline traversée par une allée, un lac creusé à côté
	var hc := e + Vector2i(10, -4)
	world.own_chunk_of(hc)
	world.own_chunk_of(hc + Vector2i(8, 0))
	for k in 3:
		for dx in range(-2 + k, 3 - k):
			for dy in range(-2 + k, 3 - k):
				world.terraform(hc + Vector2i(dx, dy), 1)
	for i in range(-4, 5):
		world.place_path(hc + Vector2i(0, i))
	world.place_building(Catalog.get_by_id(&"th_tower"), hc + Vector2i(1, 0))
	world.place_building(Catalog.get_by_id(&"tree"), hc + Vector2i(-1, -1))
	world.place_building(Catalog.get_by_id(&"tree"), hc + Vector2i(2, 1))
	for c in [Vector2i(-4, 1), Vector2i(-4, 2), Vector2i(-5, 1), Vector2i(-5, 2), Vector2i(-4, 3)]:
		world.terraform(hc + c, -1)
	cam.position = world.cell_center(hc)
	cam.zoom = Vector2(1.6, 1.6)
	main.get_node("BuildController").select_relief("up")
	await _snap("jeu_11_relief")
	main.get_node("BuildController").cancel()
	get_tree().quit()


func controller_select(main: Node, b: Building) -> void:
	var hud: Hud = main.get_node("HUD")
	hud.show_building(b)


func _snap(name: String) -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("  ", name)
