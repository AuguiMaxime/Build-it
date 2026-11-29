extends Node
## Test de fumée : construit un petit parc, simule quelques jours et affiche les stats.
## godot --headless --path . res://tests/smoke_test.tscn

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var world: IsoWorld = main.get_node("World")
	var e := world.entrance_cell
	# Allée principale + transversale
	for i in range(7, 16):
		assert(world.place_path(e + Vector2i(0, -i)))
	for x in range(-6, 7):
		world.place_path(e + Vector2i(x, -10))
	var carousel := world.place_building(Catalog.get_by_id(&"carousel"), e + Vector2i(1, -6))
	var hotdog := world.place_building(Catalog.get_by_id(&"hotdog"), e + Vector2i(-1, -4))
	world.place_building(Catalog.get_by_id(&"tree"), e + Vector2i(-2, -8))
	assert(carousel != null and hotdog != null)
	assert(not world.access_cells(carousel).is_empty())
	assert(not world.can_place(Catalog.get_by_id(&"carousel"), e + Vector2i(1, -6)))
	print("Argent après construction : ", GameState.money)
	GameState.set_speed(8.0)
	var t := 0.0
	while t < 150.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if int(t) % 25 == 0 and int(t) != int(t - get_process_delta_time()):
			print("t=%3d jour=%d argent=%d visiteurs=%d pop=%.1f bonheur=%.1f file manège=%d" % [t, GameState.day, GameState.money, GameState.visitors_in_park, GameState.popularity, GameState.avg_happiness, carousel.queue.size()])
	# Capture d'écran optionnelle : -- --shot=/chemin/image.png (nécessite un affichage)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			GameState.set_speed(1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.trim_prefix("--shot="))
	# Bulldozer
	assert(world.bulldoze(carousel.origin))
	await get_tree().process_frame
	print("Après destruction : bâtiments=%d" % world.buildings.size())
	print("SMOKE OK")
	get_tree().quit()
