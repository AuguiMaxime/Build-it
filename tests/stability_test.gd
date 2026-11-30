extends Node
## Simule 20 jours d'un parc équipé, sans intervention, pour vérifier qu'il reste stable.
## godot --headless --path . res://tests/stability_test.tscn
func _ready() -> void:
	SaveGame.PATH = "user://test_save.json" # ne touche pas à la vraie partie
	SaveGame.MISSION_PATH = "user://test_save_mission.json"
	Progress.PATH = "user://test_save_profile.json"
	Progress.load_profile()
	Progress.start_sandbox(false)
	SaveGame.delete()
	GameState.reset()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	GameState.money = 30000
	main.get_node("HUD").close_panels()
	var world: IsoWorld = main.get_node("World")
	var e := world.entrance_cell
	for i in range(7, 15):
		world.place_path(e + Vector2i(0, -i))
	for x in range(-7, 8):
		world.place_path(e + Vector2i(x, -8))
		world.place_path(e + Vector2i(x, -13))
	for y in range(-13, -7):
		world.place_path(e + Vector2i(-7, y))
		world.place_path(e + Vector2i(7, y))
	var plan := [[&"carousel", Vector2i(1, -12)], [&"bumper_cars", Vector2i(-6, -12)], [&"teacups", Vector2i(4, -12)],
		[&"hotdog", Vector2i(-1, -9)], [&"pizza", Vector2i(-1, -10)], [&"drinks", Vector2i(1, -9)], [&"drinks", Vector2i(1, -10)],
		[&"toilets", Vector2i(-1, -11)], [&"toilets", Vector2i(2, -11)], [&"bench", Vector2i(-2, -9)], [&"bench", Vector2i(2, -9)],
		[&"bench", Vector2i(-3, -9)], [&"bin", Vector2i(-4, -9)], [&"bin", Vector2i(4, -9)], [&"balloons", Vector2i(3, -9)],
		[&"souvenirs", Vector2i(-5, -9)], [&"hotdog", Vector2i(5, -9)], [&"coffee", Vector2i(6, -9)],
		[&"fountain", Vector2i(-6, -7)], [&"tree", Vector2i(-2, -7)], [&"tree", Vector2i(2, -7)], [&"flowers", Vector2i(-1, -6)],
		[&"flowers", Vector2i(1, -6)], [&"tree", Vector2i(3, -7)], [&"tree", Vector2i(-3, -7)], [&"hedge", Vector2i(4, -7)], [&"hedge", Vector2i(5, -7)]]
	for it in plan:
		var b := world.place_building(Catalog.get_by_id(it[0]), e + it[1])
		if b == null:
			print("échec ", it[0])
	print("Départ : %d $" % GameState.money)
	GameState.set_speed(8.0)
	var last_day := GameState.day
	while GameState.day < 21:
		await get_tree().process_frame
		if GameState.day != last_day:
			last_day = GameState.day
			var low := []
			for k in ParkRatings.GAUGES:
				if GameState.rating(k) < 50: low.append("%s %d" % [k, GameState.rating(k)])
			print("J%2d $%6d net%+5d vis %3d/%3d pop %2d heureux %2d note %.1f staff %d/%d basses: %s" % [GameState.day, GameState.money, GameState.net_yesterday(),
				GameState.visitors_in_park, world.max_visitors(), GameState.popularity, GameState.avg_happiness, GameState.review_score(),
				world.staff_count(Staff.Role.CLEANER), world.staff_count(Staff.Role.MECHANIC), ", ".join(low)])
	get_tree().quit()
