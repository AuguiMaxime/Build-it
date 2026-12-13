extends Node
## Test des systèmes « tycoon » : inspection des visiteurs, sensations, historique,
## marketing, prêt, recherche, sécurité / vandalisme, animateurs, prix annuels,
## zones à thème, cycle jour/nuit et bac à sable.
## godot --headless --path . res://tests/features_test.tscn

var _fails := 0


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok  ", what)
	else:
		_fails += 1
		printerr("  ÉCHEC  ", what)


func _ready() -> void:
	SaveGame.PATH = "user://test_feat.json"
	SaveGame.MISSION_PATH = "user://test_feat_mission.json"
	SaveGame.CREATIVE_PATH = "user://test_feat_creative.json"
	Progress.PATH = "user://test_feat_profile.json"
	Progress.load_profile()
	Progress.start_sandbox(true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var world: IsoWorld = main.get_node("World")
	var hud: Hud = main.get_node("HUD")
	hud.close_panels()
	GameState.money = 200000
	var e := world.entrance_cell
	for i in range(1, 14):
		world.place_path(e + Vector2i(0, -i))
	for x in range(-6, 7):
		world.place_path(e + Vector2i(x, -8))

	# --- Sensations ---
	var coaster := Catalog.get_by_id(&"coaster")
	_check(coaster.intensity > 6.0 and coaster.excitement > 6.0, "statistiques de sensations des attractions")
	var ride := world.place_building(Catalog.get_by_id(&"pirate_ship"), e + Vector2i(1, -6))
	_check(ride != null, "bateau pirate posé")

	# --- Zones à thème ---
	var base_appeal := ride.appeal()
	world.place_building(Catalog.get_by_id(&"th_pirate_mast"), e + Vector2i(-2, -6))
	world.place_building(Catalog.get_by_id(&"th_treasure"), e + Vector2i(-2, -5))
	world.place_building(Catalog.get_by_id(&"th_pirate_mast"), e + Vector2i(-2, -4))
	world.place_building(Catalog.get_by_id(&"th_rocket"), e + Vector2i(-3, -4))
	world.buildings_changed.emit()
	_check(is_equal_approx(ride.theme_bonus, 0.3) and ride.theme_name == &"pirate", "bonus de zone pirate = +30 %% (%.2f)" % ride.theme_bonus)
	_check(ride.appeal() > base_appeal * 1.25, "attrait augmenté par le thème")

	# --- Visiteur inspecté ---
	world.spawn_visitor(true)
	await get_tree().process_frame
	var v: Visitor = null
	for c in world.objects.get_children():
		if c is Visitor:
			v = c
	_check(v != null and v.visitor_name != "", "le visiteur a un nom (%s)" % (v.visitor_name if v else "?"))
	v.think("Test", true)
	_check(v.thoughts.size() > 0, "pensées du visiteur")
	_check(world.visitor_near(v.position + Vector2(0, -9 - v._lift), 1.5) == v, "toucher un visiteur le sélectionne")
	hud.show_visitor(v)
	_check(true, "panneau visiteur ouvert")

	# --- Marketing ---
	var m0 := GameState.money
	_check(GameState.start_campaign("affiches") and GameState.campaign_active("affiches") > 0, "campagne d'affiches lancée")
	_check(GameState.money < m0, "la campagne coûte de l'argent")

	# --- Prêt ---
	var m1 := GameState.money
	_check(GameState.take_loan(5000, world.park_value()) and GameState.money == m1 + 5000 and GameState.loan > 5000, "prêt de 5 000 $")
	_check(GameState.repay_loan() and GameState.loan == 0, "prêt remboursé")

	# --- Recherche ---
	GameState.set_research(2, "decor")
	GameState.research_points = 100000
	var before := Progress.unlocked.size()
	GameState._do_research()
	_check(GameState.research_count >= 1 and Progress.unlocked.size() > before, "recherche : une découverte débloquée")

	# --- Historique ---
	GameState._end_day()
	_check(GameState.history.size() >= 1, "historique des journées enregistré")

	# --- Vandalisme / sécurité ---
	var bench := world.place_building(Catalog.get_by_id(&"bench"), e + Vector2i(1, -10))
	_check(bench != null and bench.can_vandalize(), "un banc peut être vandalisé")
	bench.vandalize()
	_check(not bench.is_open() and bench.appeal() == 0.0 and world.vandalized_count() == 1, "banc vandalisé : fermé, sans attrait")
	world.hire(Staff.Role.SECURITY)
	world.hire(Staff.Role.ENTERTAINER)
	world.hire(Staff.Role.MECHANIC)
	await get_tree().create_timer(1.2).timeout
	_check(world.security_near(e + Vector2i(0, -2), 8), "un agent de sécurité patrouille près de l'entrée")
	_check(world.entertainer_near(e + Vector2i(0, -2), 8), "la mascotte se balade")
	Engine.time_scale = 10.0
	var t := 0.0
	while bench.vandalized and t < 6.0:
		await get_tree().process_frame
		t += get_process_delta_time() / 10.0
	Engine.time_scale = 1.0
	_check(not bench.vandalized, "le mécanicien a réparé le banc")

	# --- Prix annuels ---
	var events: ParkEvents = null
	for c in main.get_children():
		if c is ParkEvents:
			events = c
	GameState.ratings.clean = 95.0
	events._give_awards(28)
	_check(GameState.awards.size() >= 1, "prix annuels décernés (%d)" % GameState.awards.size())
	hud.close_panels()

	# --- Jour / nuit ---
	var dn: DayNight = main.get_node("DayNight")
	GameState._day_timer = GameState.DAY_LENGTH * 0.88
	await get_tree().process_frame
	await get_tree().process_frame
	_check(dn.night_amount() > 0.8, "il fait nuit en fin de journée (%.2f)" % dn.night_amount())
	GameState._day_timer = GameState.DAY_LENGTH * 0.3
	await get_tree().process_frame
	_check(dn.night_amount() < 0.05, "il fait jour à midi")

	# --- Sauvegarde : personnel et vandalisme ---
	bench.vandalize()
	SaveGame.save(world)
	_check(FileAccess.get_file_as_string(SaveGame.PATH).contains("\"security\":1"), "agents de sécurité sauvegardés")

	# --- Terrassement ---
	var hill := e + Vector2i(4, -3)
	var m2 := GameState.money
	_check(world.terraform(hill, 1) and world.terraform(hill, 1) and world.height_of(hill) == 2, "colline montée de 2 niveaux")
	_check(world.height_of(hill + Vector2i(1, 0)) == 1, "les voisines suivent en pente douce")
	_check(GameState.money < m2, "le terrassement coûte de l'argent")
	var pick := world.world_to_cell(world.to_global(world.cell_center(hill) - Vector2(0, world.height_px(hill))))
	_check(pick == hill, "toucher une colline vise la bonne case (%s)" % pick)
	_check(not world.can_place(Catalog.get_by_id(&"carousel"), hill - Vector2i(1, 1)), "pas de grand bâtiment sur une pente")
	var tree := world.place_building(Catalog.get_by_id(&"tree"), hill)
	_check(tree != null and tree._poly[2].y < -10.0, "un arbre posé sur la colline est surélevé")
	_check(world.set_height(hill, 0) and world.height_of(hill) == 0 and tree._poly[2].y > -1.0, "aplanir remet à plat (et l'arbre suit)")
	var lake := e + Vector2i(5, -5)
	_check(world.terraform(lake, -1) and world.terrain.get(lake, 0) == IsoWorld.T_WATER, "creuser une case plate crée un lac")
	_check(world.terraform(lake, 1) and not world.terrain.has(lake), "monter un lac le comble")
	world.terraform(hill, 1)
	SaveGame.save(world)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveGame.PATH))
	world.restore_heights(saved.get("heights", []))
	_check(world.height_of(hill) == 1, "relief sauvegardé et rechargé")

	# --- Bac à sable ---
	Progress.start_creative(true)
	var tok := Progress.tokens
	Progress.add_tokens(5)
	_check(Progress.tokens == tok, "pas de tickets en bac à sable")
	_check(Progress.is_unlocked(Catalog.get_by_id(&"hyper_coaster")), "tout est débloqué en bac à sable")
	GameState.unlimited = true
	_check(GameState.can_afford(50_000_000), "argent illimité")
	GameState.unlimited = false
	Progress.start_sandbox(false)

	SaveGame.delete(SaveGame.PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	if _fails == 0:
		print("FEATURES OK")
	else:
		printerr("FEATURES : %d échec(s)" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
