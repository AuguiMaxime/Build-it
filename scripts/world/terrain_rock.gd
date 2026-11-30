class_name TerrainRock
extends Node2D
## Bloc de roche d'une case (montagne, falaise). Placé dans le conteneur trié en Y
## pour se masquer correctement avec les bâtiments et les visiteurs.

var h := 12.0
var snow := false
var seed_v := 0


func setup(at: Vector2, height: float, cell_seed: int, snowy: bool) -> void:
	position = at
	h = height
	seed_v = cell_seed
	snow = snowy
	queue_redraw()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var base := Color("8a8478").lerp(Color("6f6a63"), rng.randf())
	var hw := 32.0
	var hh := 16.0
	# Sommet légèrement irrégulier
	var j := func() -> float: return rng.randf_range(-2.5, 2.5)
	var t0 := Vector2(0, -2 * hh - h + j.call())
	var t1 := Vector2(hw, -hh - h + j.call())
	var t2 := Vector2(0, -h + j.call())
	var t3 := Vector2(-hw, -hh - h + j.call())
	var g1 := Vector2(hw, -hh)
	var g2 := Vector2(0, 0)
	var g3 := Vector2(-hw, -hh)
	# Faces latérales (gauche plus claire, droite plus sombre)
	draw_colored_polygon(PackedVector2Array([t3, t2, g2, g3]), base.darkened(0.18))
	draw_colored_polygon(PackedVector2Array([t2, t1, g1, g2]), base.darkened(0.38))
	# Strates
	for k in range(1, int(h / 7.0) + 1):
		var y := -k * 7.0 + rng.randf_range(-1.5, 1.5)
		draw_line(Vector2(-hw, -hh + y), Vector2(0, y), base.darkened(0.3), 1.0)
		draw_line(Vector2(0, y), Vector2(hw, -hh + y), base.darkened(0.5), 1.0)
	var top_col := Color("f5f6fa") if snow else (Color("7cb342") if h < 14.0 else base.lightened(0.12))
	draw_colored_polygon(PackedVector2Array([t0, t1, t2, t3]), top_col)
	if not snow and h >= 14.0:
		# Cailloux et touffes sur le dessus
		for i in 3:
			var q := t0.lerp(t2, rng.randf_range(0.25, 0.75)) + Vector2(rng.randf_range(-12, 12), 0)
			draw_circle(q, rng.randf_range(2.0, 3.5), base.lightened(0.25))
	elif snow:
		# Bord de neige qui coule sur les faces
		draw_colored_polygon(PackedVector2Array([t3, t2, t2 + Vector2(0, 5), t3.lerp(t2, 0.5) + Vector2(0, 7), t3 + Vector2(0, 4)]), Color("eef2f7"))
		draw_colored_polygon(PackedVector2Array([t2, t1, t1 + Vector2(0, 4), t2.lerp(t1, 0.5) + Vector2(0, 6), t2 + Vector2(0, 5)]), Color("d7dee8"))
	draw_polyline(PackedVector2Array([t3, t0, t1]), top_col.lightened(0.2), 1.0)
