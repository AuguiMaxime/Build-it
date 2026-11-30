class_name TerrainGen
extends RefCounted
## Génère la carte d'une mission : roches (montagne), eau (lacs, rivière, mer, île)
## et forêt. L'entrée et l'allée de départ restent toujours libres, et le terrain
## de départ reste en grande partie constructible.


static func generate(world: IsoWorld, m: Dictionary) -> void:
	var kind: String = m.get("terrain", "plaine")
	var seed_v: int = int(m.get("seed", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.06
	var noise2 := FastNoiseLite.new()
	noise2.seed = seed_v + 17
	noise2.frequency = 0.035
	var size := IsoWorld.MAP_SIZE
	var e := world.entrance_cell

	apply_theme(world, kind)

	for x in size.x:
		for y in size.y:
			var c := Vector2i(x, y)
			if _protected(world, c):
				continue
			var start := world.is_owned(c)
			var n := noise.get_noise_2d(x, y)
			var n2 := noise2.get_noise_2d(x, y)
			var dist_e := Vector2(c - e).length()
			match kind:
				"plaine":
					if n2 > 0.55 and not start:
						world.add_rock(c, 8.0 + (n2 - 0.55) * 80.0)
					elif n > 0.45 and rng.randf() < 0.5:
						world.add_tree(c)
				"foret":
					var thr := 0.15 if not start else 0.4
					if n > thr and rng.randf() < 0.55:
						world.add_tree(c)
					elif n2 > 0.6 and not start:
						world.add_water(c)
				"lac":
					var lake := n2 > (0.28 if not start else 0.5)
					if lake:
						world.add_water(c)
					elif n > 0.5 and rng.randf() < 0.4:
						world.add_tree(c)
				"montagne":
					# Les sommets montent en s'éloignant de l'entrée
					var ridge := 1.0 - absf(n2) * 2.0
					var thr := 0.86 - dist_e / 220.0
					if start:
						thr += 0.2
					if ridge > thr:
						world.add_rock(c, clampf(8.0 + (ridge - thr) * 110.0, 8.0, 46.0))
					elif n > 0.6 and not start:
						world.add_water(c)
					elif n > 0.2 and rng.randf() < 0.35:
						world.add_tree(c)
				"riviere":
					var center_x := size.x * 0.5 + sin(y * 0.16 + seed_v) * 12.0 + n2 * 8.0
					var w := 1.6 + n * 1.2
					if absf(x - center_x) < w and y < e.y - 4:
						world.add_water(c)
					elif n2 > 0.45 and rng.randf() < 0.6:
						world.add_tree(c)
				"cote":
					var shore := 14.0 + n2 * 10.0 + y * 0.12
					if x < shore and not (start and x > shore - 3.0):
						world.add_water(c)
					elif x < shore + 2.5 and rng.randf() < 0.2:
						world.add_tree(c) # palmiers du bord de mer
					elif n > 0.55 and not start:
						world.add_rock(c, 8.0 + (n - 0.55) * 60.0)
				"ile":
					var center := Vector2(size.x * 0.5, size.y * 0.66)
					var r := 17.0 + n2 * 9.0
					if Vector2(c).distance_to(center) > r and not start:
						world.add_water(c)
					elif n > 0.5 and rng.randf() < 0.4:
						world.add_tree(c)
				"savane":
					if n > 0.3 and rng.randf() < 0.3:
						world.add_tree(c)
					elif n2 > 0.45 and not start:
						world.add_rock(c, 8.0 + (n2 - 0.45) * 60.0)
					elif n2 < -0.5 and not start:
						world.add_water(c)
	world.terrain_changed()


## Teinte du sol selon le terrain (aussi appelée au chargement d'une mission)
static func apply_theme(world: IsoWorld, kind: String) -> void:
	match kind:
		"savane":
			world.ground.modulate = Color(1.12, 1.02, 0.72)
		"montagne":
			world.ground.modulate = Color(0.92, 1.0, 0.95)
		"ile", "cote":
			world.ground.modulate = Color(1.0, 1.04, 0.92)
		_:
			world.ground.modulate = Color.WHITE


## L'entrée, l'allée de départ et leurs abords ne reçoivent jamais d'obstacle.
static func _protected(world: IsoWorld, c: Vector2i) -> bool:
	var e := world.entrance_cell
	if c.y >= e.y - 9 and absi(c.x - e.x) <= 2:
		return true
	return c.y >= e.y - 3 and absi(c.x - e.x) <= 5
