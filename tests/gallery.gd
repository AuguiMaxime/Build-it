extends Node
## Galerie : pose tous les bâtiments pour vérifier leur dessin (captures dans /tmp).
## xvfb-run godot --rendering-driver opengl3 --path . res://tests/gallery.tscn
func _ready() -> void:
	SaveGame.delete()
	GameState.reset()
	GameState.money = 10000000
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var hud: Hud = main.get_node("HUD")
	hud.close_panels()
	hud._bottom.visible = false
	hud._top_left.visible = false
	hud._top_right.visible = false
	hud._objective_panel.visible = false
	var world: IsoWorld = main.get_node("World")
	for cx in 8:
		for cy in 8:
			world.owned_chunks[Vector2i(cx, cy)] = true
	world.highlighted_chunk = Vector2i(-1, -1) # force le redessin du terrain
	var x := 2
	var y := 2
	var row_h := 0
	var placed: Array[Building] = []
	for d in Catalog.all():
		if x + d.size.x > 60:
			x = 2
			y += row_h + 1
			row_h = 0
		var b := world.place_building(d, Vector2i(x, y), true)
		if b:
			b.running = d.is_ride()
			placed.append(b)
		x += d.size.x + 1
		row_h = maxi(row_h, d.size.y)
	# Vitrine des 4 orientations pour quelques bâtiments à façade
	y += row_h + 2
	var showcase := [&"hotdog", &"burger", &"restaurant", &"cinema4d", &"haunted_house", &"pirate_ship", &"ferris_wheel", &"coaster"]
	for id in showcase:
		var d := Catalog.get_by_id(id)
		x = 2
		var h := 0
		for r in 4:
			var b := world.place_building(d, Vector2i(x, y), true, r)
			if b:
				b.running = d.is_ride()
			x += d.footprint(r).x + 1
			h = maxi(h, d.footprint(r).y)
		y += h + 1
	print("vitrine jusqu'à y=", y)
	world.set_process(false) # pas de visiteurs
	var cam: TouchCamera = main.get_node("Camera")
	var shots := [[Vector2i(10, 4), 1.0, "a"], [Vector2i(30, 4), 1.0, "b"], [Vector2i(50, 6), 1.0, "c"], [Vector2i(14, 12), 1.0, "d"], [Vector2i(40, 12), 1.0, "e"],
		[Vector2i(8, 24), 1.0, "r1"], [Vector2i(10, 34), 1.0, "r2"], [Vector2i(10, 44), 0.9, "r3"]]
	for s in shots:
		cam.position = world.cell_center(s[0])
		cam.zoom = Vector2(s[1], s[1])
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/gal_%s.png" % s[2])
	print("rows end y=", y)
	get_tree().quit()
