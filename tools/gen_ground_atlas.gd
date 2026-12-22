extends SceneTree
## Génère l'atlas des tuiles de sol (64x32, losanges isométriques).
##
## Lancement : godot --headless --path . -s res://tools/gen_ground_atlas.gd
## Sortie : assets/tiles/ground_atlas.png
##
## Colonnes (doivent correspondre à IsoWorld.TILE_*) :
##   0 = herbe, 1 = herbe variante, 2 = chemin pavé, 3 = entrée du parc
## L'herbe reste assez unie : le shader du sol (shaders/ground.gdshader) y ajoute
## les variations à grande échelle en coordonnées monde, sans couture de tuile.

const TW := 64
const TH := 32

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 1234
	var img := Image.create(TW * 4, TH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_grass(img, 0, 11)
	_grass(img, 1, 29)
	_pavers(img, 2, Color("d9c7a3"), Color("a8916c"), 3)
	_pavers(img, 3, Color("c96b52"), Color("8e4434"), 4)
	img.save_png("res://assets/tiles/ground_atlas.png")
	print("écrit : res://assets/tiles/ground_atlas.png")
	quit()


## Coordonnées iso locales (u, v) dans [0, 1] d'un pixel du losange, ou (-1, -1) dehors
func _uv(x: int, y: int) -> Vector2:
	var fx := (x + 0.5 - TW * 0.5) / (TW * 0.5)
	var fy := (y + 0.5) / (TH * 0.5) - 1.0
	# u le long de l'arête haut -> droite, v le long de haut -> gauche
	var u := (fx + fy + 1.0) * 0.5
	var v := (fy - fx + 1.0) * 0.5
	# Marge d'un demi-pixel pour éviter les joints entre tuiles
	if u < -0.02 or u > 1.02 or v < -0.02 or v > 1.02:
		return Vector2(-1, -1)
	return Vector2(clampf(u, 0, 1), clampf(v, 0, 1))


func _grass(img: Image, col: int, seed: int) -> void:
	_rng.seed = seed
	var base := Color("7fb24a")
	for y in TH:
		for x in TW:
			var q := _uv(x, y)
			if q.x < 0:
				continue
			var n := _rng.randf_range(-0.035, 0.035)
			img.set_pixel(col * TW + x, y, Color(base.r + n * 0.6, base.g + n, base.b + n * 0.4))
	# Touffes : petit trait sombre surmonté d'un pixel clair
	for i in 9:
		var x := _rng.randi_range(10, TW - 11)
		var y := _rng.randi_range(6, TH - 7)
		if _uv(x, y).x < 0.08 or _uv(x, y).y < 0.08 or _uv(x, y).x > 0.92 or _uv(x, y).y > 0.92:
			continue
		var px := col * TW + x
		img.set_pixel(px, y, base.darkened(0.18))
		img.set_pixel(px + 1, y, base.darkened(0.12))
		img.set_pixel(px, y - 1, base.lightened(0.12))


## Pavés alignés sur la grille iso : n x n pierres décalées une rangée sur deux
func _pavers(img: Image, col: int, stone: Color, mortar: Color, n: int) -> void:
	var shades := {}
	for y in TH:
		for x in TW:
			var q := _uv(x, y)
			if q.x < 0:
				continue
			var row := int(q.y * n * 0.999)
			var fu := q.x * n + (0.5 if row % 2 else 0.0)
			var cell := Vector2i(int(floorf(fu)), row)
			if not shades.has(cell):
				shades[cell] = _rng.randf_range(-0.07, 0.07)
			var s: float = shades[cell]
			var lu := fu - floorf(fu) # position dans la pierre (0..1)
			var lv := q.y * n - row
			var c := stone.lightened(s) if s > 0 else stone.darkened(-s)
			# Joints
			var edge := minf(minf(lu, 1.0 - lu) * 2.2, minf(lv, 1.0 - lv) * 2.0)
			if edge < 0.16:
				c = mortar
			elif lu < 0.24 or lv < 0.24:
				c = c.lightened(0.08) # arête éclairée (lumière venant de la gauche)
			elif lu > 0.8 or lv > 0.8:
				c = c.darkened(0.08)
			img.set_pixel(col * TW + x, y, c)
