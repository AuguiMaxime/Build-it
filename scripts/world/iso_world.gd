class_name IsoWorld
extends Node2D
## Le parc : grille isométrique, chemins, bâtiments, pathfinding, déchets,
## personnel et spawn des visiteurs.

signal buildings_changed
signal staff_changed

const MAP_SIZE := Vector2i(64, 64)
## Terrain vendu par parcelles de CHUNK x CHUNK cases
const CHUNK := 8
const LAND_BASE_PRICE := 1500
const LAND_PRICE_GROWTH := 1.35
const TILE_SIZE := Vector2i(64, 32)
const ATLAS_PATH := "res://assets/tiles/ground_atlas.png"

## Colonnes de l'atlas de sol (voir tools/gen_placeholder_tiles.py)
const TILE_GRASS := 0
const TILE_GRASS_ALT := 1
const TILE_PATH := 2
const TILE_ENTRANCE := 3

const VisitorScript := preload("res://scripts/world/visitor.gd")
const BuildingScript := preload("res://scripts/world/building.gd")
const StaffScript := preload("res://scripts/world/staff.gd")
const MAX_LITTER := 3 ## déchets max par case

## Terrain naturel
const T_ROCK := 1
const T_WATER := 2
const ROCK_CLEAR_COST := 250 ## dégager un rocher au bulldozer
const BRIDGE_COST := 60 ## un chemin posé sur l'eau devient un pont
const ZOO_RADIUS := 3 ## distance (cases) à laquelle un enclos "voit" plantes, eau, rochers
const NOISE_RADIUS := 5 ## une attraction à sensations plus proche dérange les animaux
## Terrassement : hauteur d'un niveau (px), hauteur max, prix par niveau et par case
const LEVEL := 10
const MAX_HEIGHT := 6
const TERRAFORM_COST := 30
const FEED_DECAY := 1.1 ## nourriture perdue par seconde de jeu (≈ 1,5 jour sans soigneur)

var entrance_cell := Vector2i(MAP_SIZE.x / 2, MAP_SIZE.y - 1)
var buildings: Array[Building] = []
var staff: Array[Staff] = []
var _staff_cache_timer := 0.0
var _security_cells: Array[Vector2i] = []
var _entertainer_cells: Array[Vector2i] = []

var ground: TileMapLayer
## Habillage visuel (sol, bordures d'allées, fond, étalonnage)
var map_style: MapStyle
## Conteneur trié en Y : bâtiments + visiteurs se masquent correctement.
var objects: Node2D

var _astar := AStarGrid2D.new()
var _occupied: Dictionary = {} ## Vector2i -> Building
var _spawn_timer := 0.0
var _litter: Dictionary = {} ## Vector2i -> nb de déchets
var _litter_claims: Dictionary = {} ## Vector2i -> Staff
var _litter_layer: Node2D
var _grid_layer: Node2D
var _ratings_timer := 0.0
var _auto_timer := 3.0
var _broken_since: Dictionary = {} ## Building -> temps de jeu écoulé depuis la panne
var _land_layer: Node2D
var _water_layer: Node2D
var _water_timer := 0.0
var _zoo_timer := 1.0
## Terrain naturel : Vector2i -> T_ROCK / T_WATER
var terrain: Dictionary = {}
var _rock_height: Dictionary = {} ## Vector2i -> hauteur (px)
var _rock_nodes: Dictionary = {} ## Vector2i -> TerrainRock
var bridges: Dictionary = {} ## Vector2i -> true
## Relief : Vector2i -> niveau (1..MAX_HEIGHT). Deux cases voisines ne diffèrent jamais de plus d'1 niveau.
var heights: Dictionary = {}
var _relief_layer: Node2D
## Parcelles possédées : Vector2i (coordonnées de parcelle) -> true
var owned_chunks: Dictionary = {}
var land_bought := 0
## Parcelle mise en évidence (achat en cours), (-1,-1) = aucune
var highlighted_chunk := Vector2i(-1, -1):
	set(v):
		highlighted_chunk = v
		if _land_layer:
			_land_layer.queue_redraw()
var show_land_prices := false:
	set(v):
		show_land_prices = v
		if _land_layer:
			_land_layer.queue_redraw()
## Affiche la grille de construction
var show_grid := false:
	set(v):
		show_grid = v
		if _grid_layer:
			_grid_layer.visible = v


func _ready() -> void:
	ground = TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = _build_tileset()
	add_child(ground)

	_grid_layer = Node2D.new()
	_grid_layer.name = "Grid"
	_grid_layer.visible = false
	_grid_layer.draw.connect(_draw_grid)
	add_child(_grid_layer)

	_water_layer = Node2D.new()
	_water_layer.name = "Water"
	_water_layer.draw.connect(_draw_water)
	add_child(_water_layer)

	_relief_layer = Node2D.new()
	_relief_layer.name = "Relief"
	_relief_layer.draw.connect(_draw_relief)
	add_child(_relief_layer)

	_land_layer = Node2D.new()
	_land_layer.name = "Land"
	_land_layer.draw.connect(_draw_land)
	add_child(_land_layer)

	_litter_layer = Node2D.new()
	_litter_layer.name = "Litter"
	_litter_layer.draw.connect(_draw_litter)
	add_child(_litter_layer)

	objects = Node2D.new()
	objects.name = "Objects"
	objects.y_sort_enabled = true
	add_child(objects)

	map_style = MapStyle.new()
	add_child(map_style)
	map_style.setup(self)

	_astar.region = Rect2i(Vector2i.ZERO, MAP_SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.update()
	_astar.fill_solid_region(_astar.region, true)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for x in MAP_SIZE.x:
		for y in MAP_SIZE.y:
			var t := TILE_GRASS_ALT if rng.randf() < 0.25 else TILE_GRASS
			ground.set_cell(Vector2i(x, y), 0, Vector2i(t, 0))

	# Terrain de départ : 2x2 parcelles autour de l'entrée
	var ec := entrance_cell / CHUNK
	for cx in [ec.x - 1, ec.x]:
		for cy in [ec.y - 1, ec.y]:
			owned_chunks[Vector2i(cx, cy)] = true

	# Entrée + petit bout d'allée de départ
	_set_walkable(entrance_cell, TILE_ENTRANCE)
	for i in range(1, 7):
		_set_walkable(entrance_cell + Vector2i(0, -i), TILE_PATH)

	GameState.day_passed.connect(_on_day_passed)
	buildings_changed.connect(update_themes)
	buildings_changed.connect(update_ratings)
	update_ratings()


func _process(delta: float) -> void:
	_ratings_timer -= delta
	if _ratings_timer <= 0.0:
		_ratings_timer = 1.0
		update_ratings()
	_auto_timer -= delta
	if _auto_timer <= 0.0:
		_auto_timer = 3.0
		_auto_manage(3.0)
	_staff_cache_timer -= delta
	if _staff_cache_timer <= 0.0:
		_staff_cache_timer = 1.0
		_security_cells.clear()
		_entertainer_cells.clear()
		for st in staff:
			if st.role == Staff.Role.SECURITY:
				_security_cells.append(st.cell)
			elif st.role == Staff.Role.ENTERTAINER:
				_entertainer_cells.append(st.cell)
	_zoo_timer -= delta
	if _zoo_timer <= 0.0:
		_zoo_timer = 1.0
		update_zoo(1.0)
	if not terrain.is_empty() or not bridges.is_empty():
		_water_timer -= delta
		if _water_timer <= 0.0:
			_water_timer = 0.12
			_water_layer.queue_redraw()
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = _spawn_interval()
		_try_spawn_visitor()


# --- Tuiles ------------------------------------------------------------------

func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE
	var src := TileSetAtlasSource.new()
	src.texture = load(ATLAS_PATH)
	src.texture_region_size = TILE_SIZE
	for i in 4:
		src.create_tile(Vector2i(i, 0))
	ts.add_source(src, 0)
	return ts


func _set_walkable(cell: Vector2i, tile: int) -> void:
	ground.set_cell(cell, 0, Vector2i(tile, 0))
	if map_style:
		map_style.paths_changed()
	_astar.set_point_solid(cell, false)


# --- Requêtes sur la grille -----------------------------------------------------

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < MAP_SIZE.x and cell.y < MAP_SIZE.y


func is_walkable(cell: Vector2i) -> bool:
	if not in_bounds(cell):
		return false
	var t := ground.get_cell_atlas_coords(cell).x
	return t == TILE_PATH or t == TILE_ENTRANCE


func is_free(cell: Vector2i, ignore: Building = null) -> bool:
	if not in_bounds(cell) or not is_owned(cell) or is_walkable(cell) or terrain.has(cell):
		return false
	var occ: Building = _occupied.get(cell)
	return occ == null or occ == ignore


func world_to_cell(world_pos: Vector2) -> Vector2i:
	var local := ground.to_local(world_pos)
	var flat := ground.local_to_map(local)
	if heights.is_empty():
		return flat
	# Une case surélevée est dessinée plus haut : on prend la case visible la plus en avant
	var best := flat
	var best_depth := flat.x + flat.y if height_of(flat) == 0 else -999
	for k in range(1, MAX_HEIGHT + 1):
		var c := ground.local_to_map(local + Vector2(0, k * LEVEL))
		if height_of(c) == k and c.x + c.y > best_depth:
			best = c
			best_depth = c.x + c.y
	return best


func height_of(cell: Vector2i) -> int:
	return heights.get(cell, 0)


## Décalage vertical (px) d'une case surélevée
func height_px(cell: Vector2i) -> float:
	return heights.get(cell, 0) * LEVEL


## Hauteur sous une position « au sol » (visiteurs, personnel)
func lift_at(local_pos: Vector2) -> float:
	if heights.is_empty():
		return 0.0
	return height_px(ground.local_to_map(local_pos))


func cell_center(cell: Vector2i) -> Vector2:
	return ground.map_to_local(cell)


func building_at(cell: Vector2i) -> Building:
	return _occupied.get(cell)


## Losange englobant d'une emprise : [haut, droite, bas, gauche] en coordonnées locales.
func footprint_polygon(origin: Vector2i, size: Vector2i) -> PackedVector2Array:
	var hw := TILE_SIZE.x * 0.5
	var hh := TILE_SIZE.y * 0.5
	var pts: Array[Vector2] = []
	for c in [origin, origin + Vector2i(size.x - 1, 0), origin + Vector2i(0, size.y - 1), origin + size - Vector2i.ONE]:
		var p := cell_center(c)
		pts.append_array([p + Vector2(0, -hh), p + Vector2(hw, 0), p + Vector2(0, hh), p + Vector2(-hw, 0)])
	var top := pts[0]
	var right := pts[0]
	var bottom := pts[0]
	var left := pts[0]
	for p in pts:
		if p.y < top.y: top = p
		if p.x > right.x: right = p
		if p.y > bottom.y: bottom = p
		if p.x < left.x: left = p
	return PackedVector2Array([top, right, bottom, left])


## Cases juste devant la façade d'un bâtiment (là où doit passer le chemin).
func front_cells(origin: Vector2i, data: BuildingData, rot: int) -> Array[Vector2i]:
	var f := data.footprint(rot)
	var out: Array[Vector2i] = []
	match rot:
		0:
			for i in f.x: out.append(origin + Vector2i(i, f.y))
		1:
			for j in f.y: out.append(origin + Vector2i(f.x, j))
		2:
			for i in f.x: out.append(origin + Vector2i(i, -1))
		_:
			for j in f.y: out.append(origin + Vector2i(-1, j))
	return out


## Meilleure orientation : celle dont la façade touche le plus de chemin (-1 si aucune).
func best_rotation(origin_center: Vector2i, data: BuildingData) -> int:
	var best := -1
	var best_n := 0
	for r in 4:
		var origin := origin_center - (data.footprint(r) - Vector2i.ONE) / 2
		var n := 0
		for c in front_cells(origin, data, r):
			if is_walkable(c):
				n += 1
		if n > best_n:
			best_n = n
			best = r
	return best


func footprint_cells(origin: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in size.x:
		for y in size.y:
			cells.append(origin + Vector2i(x, y))
	return cells


## Cases de chemin adjacentes à un bâtiment = ses accès.
func access_cells(b: Building) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for c in b.cells():
		for n in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var nc: Vector2i = c + n
			if is_walkable(nc) and not result.has(nc):
				result.append(nc)
	return result


func find_path(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not (in_bounds(from) and in_bounds(to)):
		return out
	if _astar.is_point_solid(from) or _astar.is_point_solid(to):
		return out
	for c in _astar.get_id_path(from, to):
		out.append(cell_center(c))
	return out


# --- Construction ---------------------------------------------------------------

func can_place(data: BuildingData, origin: Vector2i, ignore: Building = null, rot := 0) -> bool:
	var h := height_of(origin)
	for c in footprint_cells(origin, data.footprint(rot)):
		if not is_free(c, ignore) or height_of(c) != h:
			return false
	return true


## free = true : pas de paiement (utilisé au chargement d'une sauvegarde).
func place_building(data: BuildingData, origin: Vector2i, free := false, rot := 0) -> Building:
	if not can_place(data, origin, null, rot):
		return null
	if not free and not GameState.spend(data.cost, "construction"):
		return null
	var b: Building = BuildingScript.new()
	b.setup(data, origin, self, false, rot)
	for c in b.cells():
		_occupied[c] = b
	objects.add_child(b)
	buildings.append(b)

	buildings_changed.emit()
	if not free and data.is_usable() and access_cells(b).is_empty():
		GameState.notify.emit("%s n'est relié à aucun chemin !" % data.display_name)
	if not free:
		Sfx.play("build")
	return b


func place_path(cell: Vector2i) -> bool:
	if terrain.get(cell, 0) == T_WATER and is_owned(cell) and not _occupied.has(cell):
		# Pont : plus cher qu'une allée normale
		if not GameState.spend(BRIDGE_COST, "construction"):
			return false
		terrain.erase(cell)
		bridges[cell] = true
		_set_walkable(cell, TILE_PATH)
		_water_layer.queue_redraw()
		return true
	if terrain.get(cell, 0) == T_ROCK and is_owned(cell):
		GameState.notify.emit("Rochers : dégagez-les avec Détruire (%s)" % UiTheme.money(ROCK_CLEAR_COST))
		return false
	if not is_free(cell):
		if in_bounds(cell) and not is_owned(cell) and not is_walkable(cell):
			GameState.notify.emit("Terrain non acheté")
		return false
	if not GameState.spend(Catalog.PATH_COST, "construction"):
		return false
	_set_walkable(cell, TILE_PATH)
	return true


## Détruit ce qui se trouve sur la case. Rembourse 50 % des bâtiments.
func bulldoze(cell: Vector2i) -> bool:
	var b := building_at(cell)
	if b:
		demolish(b)
		return true
	if terrain.get(cell, 0) == T_ROCK:
		if not is_owned(cell):
			GameState.notify.emit("Terrain non acheté")
			return false
		if not GameState.spend(ROCK_CLEAR_COST, "terrain"):
			return false
		remove_rock(cell)
		return true
	if bridges.has(cell):
		ground.set_cell(cell, 0, Vector2i(TILE_GRASS, 0))
		map_style.paths_changed()
		_astar.set_point_solid(cell, true)
		bridges.erase(cell)
		terrain[cell] = T_WATER
		clean(cell)
		_water_layer.queue_redraw()
		return true
	if is_walkable(cell) and cell != entrance_cell:
		ground.set_cell(cell, 0, Vector2i(TILE_GRASS, 0))
		map_style.paths_changed()
		_astar.set_point_solid(cell, true)
		clean(cell)
		return true
	return false


func demolish(b: Building, refund_ratio := 0.5) -> void:
	if not b.natural:
		Sfx.play("demolish", -3.0)
	for c in b.cells():
		_occupied.erase(c)
	buildings.erase(b)
	var refund := int(b.total_invested() * refund_ratio)
	if refund_ratio >= 1.0:
		# Annulation : on rembourse comme si rien ne s'était passé
		GameState.money += refund
		GameState.expense_today["construction"] = maxi(0, GameState.expense_today.get("construction", 0) - refund)
		GameState.money_changed.emit(GameState.money)
	else:
		GameState.earn(refund, "reventes")
	b.demolish()
	buildings_changed.emit()


## Déplace un bâtiment existant (gratuit). Les visiteurs en file repartent.
func move_building(b: Building, origin: Vector2i, rot := -1) -> bool:
	if rot < 0:
		rot = b.rot
	if not can_place(b.data, origin, b, rot):
		return false
	for c in b.cells():
		_occupied.erase(c)
	b.release_all(0.0)
	b.rot = rot
	b.move_to(origin)
	for c in b.cells():
		_occupied[c] = b
	buildings_changed.emit()
	return true


func upgrade_building(b: Building) -> bool:
	if not b.can_upgrade():
		return false
	if not GameState.spend(b.upgrade_cost(), "ameliorations"):
		return false
	b.upgrade()
	buildings_changed.emit()
	return true


# --- Terrain ------------------------------------------------------------------------

func is_owned(cell: Vector2i) -> bool:
	return owned_chunks.has(Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK))))


func chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK)), floori(cell.y / float(CHUNK)))


func chunk_count() -> Vector2i:
	return MAP_SIZE / CHUNK


func land_price() -> int:
	var mult := float(GameState.mod("land_price", 1.0))
	return int(round(LAND_BASE_PRICE * pow(LAND_PRICE_GROWTH, land_bought) * mult / 100.0)) * 100


## Achetable : dans la carte, pas encore à nous, voisine d'une parcelle possédée.
func can_buy_chunk(ch: Vector2i) -> bool:
	var n := chunk_count()
	if ch.x < 0 or ch.y < 0 or ch.x >= n.x or ch.y >= n.y or owned_chunks.has(ch):
		return false
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if owned_chunks.has(ch + d):
			return true
	return false


func buy_chunk(ch: Vector2i) -> bool:
	if not can_buy_chunk(ch):
		return false
	if not GameState.spend(land_price(), "terrain"):
		return false
	owned_chunks[ch] = true
	land_bought += 1
	_land_layer.queue_redraw()
	return true


func own_chunk_of(cell: Vector2i) -> void:
	owned_chunks[chunk_of(cell)] = true
	if _land_layer:
		_land_layer.queue_redraw()


func _draw_land() -> void:
	var n := chunk_count()
	var price := land_price()
	for cx in n.x:
		for cy in n.y:
			var ch := Vector2i(cx, cy)
			if owned_chunks.has(ch):
				continue
			var poly := footprint_polygon(ch * CHUNK, Vector2i(CHUNK, CHUNK))
			var buyable := can_buy_chunk(ch)
			_land_layer.draw_colored_polygon(poly, Color(0.05, 0.08, 0.12, 0.45 if buyable else 0.6))
			if ch == highlighted_chunk:
				_land_layer.draw_colored_polygon(poly, Color(1.0, 0.8, 0.2, 0.25))
			if buyable and (show_land_prices or ch == highlighted_chunk):
				var closed := poly.duplicate()
				closed.append(poly[0])
				_land_layer.draw_polyline(closed, Color(1.0, 0.8, 0.2, 0.9), 2.0)
				var center := (poly[0] + poly[2]) * 0.5
				var font := UiTheme.font_bold()
				var txt := UiTheme.money(price)
				var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				_land_layer.draw_string_outline(font, center + Vector2(-w * 0.5, 8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
				_land_layer.draw_string(font, center + Vector2(-w * 0.5, 8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiTheme.ACCENT)
				var ic := UiTheme.icon_font()
				_land_layer.draw_string(ic, center + Vector2(-14, -18), "", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.85))
	# Contour du terrain possédé
	for ch in owned_chunks:
		var poly := footprint_polygon(ch * CHUNK, Vector2i(CHUNK, CHUNK))
		for i in 4:
			var a := poly[i]
			var b := poly[(i + 1) % 4]
			# Bord de parcelle donnant sur un terrain non possédé
			var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
			if not owned_chunks.has(ch + dirs[i]):
				_land_layer.draw_line(a, b, Color(1, 1, 1, 0.35), 2.0)


func land_to_save() -> Array:
	var out := []
	for ch in owned_chunks:
		out.append([ch.x, ch.y])
	return out


## Toutes les cases de chemin (hors entrée), pour la sauvegarde.
func path_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in ground.get_used_cells_by_id(0, Vector2i(TILE_PATH, 0)):
		out.append(c)
	return out


## Remet le terrain à l'état "herbe + entrée" (avant un chargement).
func clear_paths() -> void:
	for c in path_cells():
		ground.set_cell(c, 0, Vector2i(TILE_GRASS, 0))
		_astar.set_point_solid(c, true)
	map_style.paths_changed()
	_litter.clear()
	_litter_layer.queue_redraw()


func restore_path(cell: Vector2i) -> void:
	if in_bounds(cell) and not _occupied.has(cell):
		_set_walkable(cell, TILE_PATH)


# --- Visiteurs & économie --------------------------------------------------------

## Capacité du parc : ce sont les attractions qui font venir le public.
func max_visitors() -> int:
	var f := sqrt(GameState.traffic_factor())
	return 8 + int((GameState.ride_appeal * 0.9 + GameState.popularity * 1.0) * f)


func _spawn_interval() -> float:
	# Plus le parc est populaire, plus les visiteurs arrivent vite.
	# Week-ends, beau temps et bonus de mission font venir plus de monde.
	var base := lerpf(6.0, 0.6, GameState.popularity / 100.0) / maxf(0.2, GameState.traffic_factor())
	# Une entrée plus chère que le "juste prix" décourage.
	var over := maxf(0.0, GameState.entry_fee - GameState.fair_entry_fee())
	return base * (1.0 + over / 6.0)


func _try_spawn_visitor() -> void:
	if GameState.visitors_in_park >= max_visitors():
		return
	spawn_visitor()


## Visiteur le plus proche d'un point (pour l'inspecter au toucher), ou null
func visitor_near(world_pos: Vector2, radius := 16.0) -> Visitor:
	var best: Visitor = null
	var best_d := radius
	for n in objects.get_children():
		if n is Visitor and n.visible:
			var d: float = (n.position + Vector2(0, -9 - n._lift)).distance_to(world_pos)
			if d < best_d:
				best_d = d
				best = n
	return best


## Fait entrer un visiteur (force : même si le parc est plein, ex. car scolaire)
func spawn_visitor(force := false) -> void:
	if not force and GameState.visitors_in_park >= max_visitors():
		return
	var v: Visitor = VisitorScript.new()
	v.setup(self, entrance_cell)
	objects.add_child(v)
	GameState.visitor_entered()
	GameState.earn(GameState.effective_entry_fee(), "entrees")


func _on_day_passed(_day: int) -> void:
	var total := 0
	var food := 0
	for b in buildings:
		total += b.upkeep()
		if b.data.is_enclosure():
			food += b.food_cost()
	if total > 0:
		GameState.charge(total, "entretien")
	if food > 0:
		GameState.charge(food, "animaux")
	var salaries := 0
	for st in staff:
		salaries += Catalog.STAFF[Staff.role_key(st.role)].salary
	if salaries > 0:
		GameState.charge(salaries, "salaires")


func update_ratings() -> void:
	if ground == null:
		return
	var r := ParkRatings.compute(self)
	GameState.ratings = r.values
	GameState.advice = r.advice
	GameState.ride_appeal = r.appeal


## Gestion automatique : personnel suffisant et pannes réparées sans intervention.
func _auto_manage(dt: float) -> void:
	if GameState.auto_hire:
		var rides := 0
		var trash_shops := 0
		for b in buildings:
			if b.can_break():
				rides += 1
			if b.data.leaves_trash:
				trash_shops += 1
		var want_mech := ceili(rides / 5.0)
		var want_clean := ceili(path_cells().size() / 45.0) if trash_shops > 0 else 0
		var want_keep := ceili(enclosure_count(true) / 4.0)
		var want_sec := floori(path_cells().size() / 120.0)
		if staff_count(Staff.Role.KEEPER) < want_keep and GameState.money > 300:
			hire(Staff.Role.KEEPER)
			GameState.notify.emit("Soigneur embauché automatiquement")
		elif staff_count(Staff.Role.MECHANIC) < want_mech and GameState.money > 400:
			hire(Staff.Role.MECHANIC)
			GameState.notify.emit("Mécanicien embauché automatiquement")
		elif staff_count(Staff.Role.CLEANER) < want_clean and GameState.money > 300:
			hire(Staff.Role.CLEANER)
			GameState.notify.emit("Agent d'entretien embauché automatiquement")
		elif staff_count(Staff.Role.SECURITY) < want_sec and GameState.money > 600:
			hire(Staff.Role.SECURITY)
			GameState.notify.emit("Agent de sécurité embauché automatiquement")
	for b in _broken_since.keys():
		if not is_instance_valid(b) or not b.broken:
			_broken_since.erase(b)
	for b in buildings:
		if b.broken:
			_broken_since[b] = _broken_since.get(b, 0.0) + dt
			# Personne ne s'en occupe depuis un moment : on paie un dépanneur
			if GameState.auto_repair and _broken_since[b] > 9.0 and not b.mechanic_assigned \
					and GameState.can_afford(b.repair_cost()):
				GameState.spend(b.repair_cost(), "reparations")
				b.repair()
				_broken_since.erase(b)


## Petit texte qui s'envole (gains, etc.)
func float_text(at: Vector2, text: String, color: Color) -> void:
	var ft := FloatingText.new()
	ft.setup(text, color)
	ft.position = at
	ft.z_index = 20
	add_child(ft)


func _draw_grid() -> void:
	var col := Color(1, 1, 1, 0.08)
	# Lignes le long des deux axes iso
	for i in MAP_SIZE.x + 1:
		var p0 := _corner(Vector2i(i, 0))
		var p1 := _corner(Vector2i(i, MAP_SIZE.y))
		_grid_layer.draw_line(p0, p1, col, 1.0)
	for j in MAP_SIZE.y + 1:
		var p0 := _corner(Vector2i(0, j))
		var p1 := _corner(Vector2i(MAP_SIZE.x, j))
		_grid_layer.draw_line(p0, p1, col, 1.0)


## Coin "haut" d'une case (intersection de la grille)
func _corner(c: Vector2i) -> Vector2:
	return cell_center(c) + Vector2(0, -TILE_SIZE.y * 0.5)


# --- Terrain naturel ------------------------------------------------------------------

func add_rock(cell: Vector2i, height: float, snow := false) -> void:
	if not in_bounds(cell) or _occupied.has(cell) or is_walkable(cell):
		return
	terrain[cell] = T_ROCK
	_rock_height[cell] = height
	var r := TerrainRock.new()
	r.setup(cell_center(cell) + Vector2(0, TILE_SIZE.y * 0.5), height, absi(hash(cell)), snow or height >= 40.0)
	objects.add_child(r)
	_rock_nodes[cell] = r


func remove_rock(cell: Vector2i) -> void:
	terrain.erase(cell)
	_rock_height.erase(cell)
	if _rock_nodes.has(cell):
		_rock_nodes[cell].queue_free()
		_rock_nodes.erase(cell)


func add_water(cell: Vector2i) -> void:
	if not in_bounds(cell) or _occupied.has(cell) or is_walkable(cell):
		return
	terrain[cell] = T_WATER


## Arbre sauvage de la carte (gratuit, rien à rembourser si on le coupe)
func add_tree(cell: Vector2i) -> void:
	if not in_bounds(cell) or terrain.has(cell) or _occupied.has(cell) or is_walkable(cell):
		return
	var d := Catalog.get_by_id(&"palm" if ground.modulate.b < 0.95 else &"tree")
	var b: Building = BuildingScript.new()
	b.setup(d, cell, self, false, 0)
	b.natural = true
	_occupied[cell] = b
	objects.add_child(b)
	buildings.append(b)


## À appeler après une génération ou un chargement de terrain
func terrain_changed() -> void:
	_water_layer.queue_redraw()
	buildings_changed.emit()


func clear_terrain() -> void:
	for c in _rock_nodes:
		_rock_nodes[c].queue_free()
	_rock_nodes.clear()
	_rock_height.clear()
	terrain.clear()
	bridges.clear()
	_water_layer.queue_redraw()


func terrain_to_save() -> Array:
	var out := []
	for c in terrain:
		out.append([c.x, c.y, terrain[c], int(_rock_height.get(c, 0))])
	return out


func bridges_to_save() -> Array:
	var out := []
	for c in bridges:
		out.append([c.x, c.y])
	return out


func restore_terrain(arr: Array, bridge_arr: Array) -> void:
	clear_terrain()
	for e in arr:
		var c := Vector2i(int(e[0]), int(e[1]))
		if int(e[2]) == T_ROCK:
			add_rock(c, float(e[3]))
		else:
			add_water(c)
	for e in bridge_arr:
		bridges[Vector2i(int(e[0]), int(e[1]))] = true
	terrain_changed()


func _draw_water() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var hw := TILE_SIZE.x * 0.5
	var hh := TILE_SIZE.y * 0.5
	var deep := Color("2e86de")
	var shallow := Color("54a0ff")
	var cells: Array = []
	for c in terrain:
		if terrain[c] == T_WATER:
			cells.append(c)
	cells.append_array(bridges.keys())
	for c in cells:
		var p := cell_center(c)
		var poly := PackedVector2Array([p + Vector2(0, -hh), p + Vector2(hw, 0), p + Vector2(0, hh), p + Vector2(-hw, 0)])
		var k := 0.5 + 0.5 * sin(t * 1.3 + c.x * 0.7 + c.y * 0.4)
		_water_layer.draw_colored_polygon(poly, deep.lerp(shallow, k * 0.5))
		# Berges : bord sableux là où la case voisine n'est pas de l'eau
		var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
		for i in 4:
			var nb: Vector2i = c + dirs[i]
			if terrain.get(nb, 0) != T_WATER and not bridges.has(nb) and in_bounds(nb):
				_water_layer.draw_line(poly[i], poly[(i + 1) % 4], Color("e8d9a8"), 3.0)
		# Reflets qui ondulent
		if (c.x * 7 + c.y * 13) % 3 == 0:
			var q := p + Vector2(sin(t + c.y) * 8.0, cos(t * 0.8 + c.x) * 3.0)
			_water_layer.draw_line(q + Vector2(-6, 0), q + Vector2(6, 0), Color(1, 1, 1, 0.35), 1.5)
		if bridges.has(c):
			# Tablier en bois du pont
			var deck := PackedVector2Array([p + Vector2(0, -hh * 0.9), p + Vector2(hw * 0.9, 0), p + Vector2(0, hh * 0.9), p + Vector2(-hw * 0.9, 0)])
			_water_layer.draw_colored_polygon(deck, Color("a1784c"))
			for j in range(1, 6):
				var a := deck[0].lerp(deck[3], j / 6.0)
				var b := deck[1].lerp(deck[2], j / 6.0)
				_water_layer.draw_line(a, b, Color("7a5530"), 1.0)
			_water_layer.draw_polyline(PackedVector2Array([deck[3], deck[2], deck[1]]), Color("6d4c2a"), 2.0)


# --- Zoo --------------------------------------------------------------------------------

## Enclos qui contiennent des animaux
## Valeur totale du parc (sert à la banque)
func park_value() -> int:
	var v := 0
	for b in buildings:
		v += b.total_invested()
	return v


func enclosure_count(needing_food := false) -> int:
	var n := 0
	for b in buildings:
		if b.data.is_enclosure() and not b.animals.is_empty():
			n += 1
	return n


func animal_count() -> int:
	var n := 0
	for b in buildings:
		if b.data.is_enclosure():
			n += b.animals.size()
	return n


## Bien-être moyen des animaux, pondéré par leur nombre (100 s'il n'y en a pas)
func average_welfare() -> float:
	var s := 0.0
	var n := 0
	for b in buildings:
		if b.data.is_enclosure() and not b.animals.is_empty():
			s += b.welfare * b.animals.size()
			n += b.animals.size()
	return 100.0 if n == 0 else s / n


## Achète un animal et le met dans l'enclos
func add_animal(b: Building, id: StringName) -> bool:
	var info := Animals.info(id)
	if info.is_empty() or not b.data.is_enclosure():
		return false
	if not Progress.is_animal_unlocked(id):
		GameState.notify.emit("%s : à débloquer dans la Boutique" % info.name)
		return false
	if not GameState.spend(int(info.price), "animaux"):
		return false
	b.animals.append(id)
	Sfx.play("animal", -2.0, 0.15, 0.15)
	b.welfare = minf(b.welfare, 70.0)
	update_zoo(0.0)
	float_text(b.global_position + Vector2(0, -50), "+1 %s" % info.name.to_lower(), UiTheme.GOOD)
	b.queue_redraw()
	buildings_changed.emit()
	return true


## Revend un animal (moitié du prix)
func remove_animal(b: Building, id: StringName) -> bool:
	var i := b.animals.find(id)
	if i < 0:
		return false
	b.animals.remove_at(i)
	GameState.earn(int(Animals.info(id).price) / 2, "reventes")
	update_zoo(0.0)
	b.queue_redraw()
	buildings_changed.emit()
	return true


func habitat_cost(b: Building) -> int:
	return Animals.HABITAT_BASE_COST + Animals.HABITAT_CELL_COST * b.space_total()


func set_habitat(b: Building, h: String) -> bool:
	if b.habitat == h or not Animals.HABITATS.has(h):
		return false
	if not GameState.spend(habitat_cost(b), "construction"):
		return false
	b.habitat = h
	update_zoo(0.0)
	b.queue_redraw()
	return true


## Met à jour la nourriture et le bien-être de chaque enclos.
func update_zoo(dt: float) -> void:
	for b in buildings:
		if not b.data.is_enclosure():
			continue
		if b.animals.is_empty():
			b.fed = 100.0
			b.welfare = 100.0
			b.needs_met = zoo_needs(b)
			b.problems = PackedStringArray()
			b.species_welfare = {}
			continue
		b.fed = maxf(0.0, b.fed - FEED_DECAY * dt)
		var env := zoo_needs(b)
		b.needs_met = env
		var problems: PackedStringArray = []
		var space_f := minf(1.0, float(b.space_total()) / maxf(1.0, b.space_used()))
		if space_f < 1.0:
			problems.append("Trop d'animaux : %d cases pour %d demandées" % [b.space_total(), b.space_used()])
		var food_f := clampf(b.fed / 40.0, 0.0, 1.0)
		if food_f < 1.0:
			problems.append("Les animaux ont faim : embauchez un soigneur")
		var has_predator := false
		for id in b.animals:
			if Animals.info(id).role == "predateur":
				has_predator = true
		var total := 0.0
		var per := {}
		for id in b.animals:
			if per.has(id):
				continue
			var info := Animals.info(id)
			var f: Array[float] = [space_f, food_f]
			if b.habitat == info.habitat:
				f.append(1.0)
			else:
				f.append(0.4)
				problems.append("%s : il faut un sol %s" % [info.name, Animals.HABITATS[info.habitat].label.to_lower()])
			for k in info.needs:
				var v := 0.0
				if k == "plantes":
					v = minf(1.0, float(env.plantes) / float(info.needs[k]))
				else:
					v = 1.0 if env.get(k, false) else 0.0
				f.append(v)
				if v < 1.0:
					problems.append("%s : il manque %s" % [info.name, BuildingData.NEEDS[k].label.to_lower()])
			var count := b.animal_count(id)
			var group: int = info.group
			if count < group:
				f.append(float(count) / group)
				problems.append("%s : vit en groupe (au moins %d)" % [info.name, group])
			var scared: bool = has_predator and info.role == "proie"
			if scared:
				problems.append("%s : terrorisé par un prédateur !" % info.name)
			var w := 0.0
			for x in f:
				w += x
			w = 100.0 * w / f.size()
			if scared:
				w = minf(w, 20.0)
			per[id] = w
			total += w * count
		b.species_welfare = per
		b.problems = problems
		var target := total / b.animals.size()
		b.welfare = target if dt == 0.0 else move_toward(b.welfare, target, 4.0 * dt)


## Ce que l'environnement de l'enclos offre : {plantes: nombre, eau, rochers, calme}
func zoo_needs(b: Building) -> Dictionary:
	var plants := 0
	var water := false
	var rocks := false
	var noisy := false
	var o := b.origin
	var f := b.fsize()
	for other in buildings:
		if other == b:
			continue
		var d := _rect_distance(o, f, other.origin, other.fsize())
		var art := other.data.art
		if d <= ZOO_RADIUS:
			if art in [&"tree", &"palm", &"hedge", &"flowers", &"garden", &"arch"]:
				plants += 1
			elif art in [&"pond", &"fountain"]:
				water = true
			elif art in [&"rocks", &"statue"]:
				rocks = true
		if d <= NOISE_RADIUS and other.data.category == BuildingData.Category.THRILL:
			noisy = true
	if not (water and rocks):
		for x in range(o.x - ZOO_RADIUS, o.x + f.x + ZOO_RADIUS):
			for y in range(o.y - ZOO_RADIUS, o.y + f.y + ZOO_RADIUS):
				var t: int = terrain.get(Vector2i(x, y), 0)
				if t == T_WATER:
					water = true
				elif t == T_ROCK:
					rocks = true
	# Le sol de l'enclos apporte aussi des choses (bassin, rochers, arbre)
	var gives: Dictionary = Animals.HABITATS.get(b.habitat, {}).get("gives", {})
	plants += int(gives.get("plantes", 0))
	water = water or gives.has("eau")
	rocks = rocks or gives.has("rochers")
	return {"plantes": plants, "eau": water, "rochers": rocks, "calme": not noisy}


## Distance (en cases, Tchebychev) entre deux rectangles d'emprise
static func _rect_distance(o1: Vector2i, s1: Vector2i, o2: Vector2i, s2: Vector2i) -> int:
	var dx := maxi(0, maxi(o2.x - (o1.x + s1.x - 1), o1.x - (o2.x + s2.x - 1)))
	var dy := maxi(0, maxi(o2.y - (o1.y + s1.y - 1), o1.y - (o2.y + s2.y - 1)))
	return maxi(dx, dy)


# --- Déchets ----------------------------------------------------------------------

func litter_at(cell: Vector2i) -> int:
	return _litter.get(cell, 0)


func litter_cells() -> Array:
	return _litter.keys()


func total_litter() -> int:
	var n := 0
	for c in _litter:
		n += _litter[c]
	return n


func add_litter(cell: Vector2i, amount := 1) -> void:
	if not is_walkable(cell):
		return
	_litter[cell] = mini(MAX_LITTER, litter_at(cell) + amount)
	_update_cleanliness()


func clean(cell: Vector2i) -> void:
	if _litter.erase(cell):
		_litter_claims.erase(cell)
		_update_cleanliness()


func is_litter_claimed(cell: Vector2i) -> bool:
	return _litter_claims.has(cell) and is_instance_valid(_litter_claims[cell])


func claim_litter(cell: Vector2i, by: Staff) -> void:
	_litter_claims[cell] = by


func unclaim_litter(cell: Vector2i) -> void:
	_litter_claims.erase(cell)


## Une poubelle couvre-t-elle cette case ?
func bin_near(cell: Vector2i) -> bool:
	for b in buildings:
		var r := b.data.bin_radius
		if r <= 0 or b.vandalized:
			continue
		var o := b.origin
		if cell.x >= o.x - r and cell.x <= o.x + r and cell.y >= o.y - r and cell.y <= o.y + r:
			return true
	return false


func _update_cleanliness() -> void:
	# Propreté relative à la taille du parc (nb de cases de chemin)
	var paths := maxi(20, path_cells().size())
	GameState.cleanliness = clampf(100.0 - 100.0 * total_litter() / (paths * 0.6), 0.0, 100.0)
	_litter_layer.queue_redraw()


func _draw_litter() -> void:
	for c in _litter:
		var center := cell_center(c) - Vector2(0, height_px(c))
		var h := absi(hash(c))
		for i in _litter[c]:
			var ox := float((h >> (i * 4)) % 24) - 12.0
			var oy := float((h >> (i * 4 + 2)) % 10) - 5.0
			var p := center + Vector2(ox, oy)
			_litter_layer.draw_rect(Rect2(p, Vector2(4, 3)), Color(0.95, 0.95, 0.9))
			_litter_layer.draw_rect(Rect2(p + Vector2(1, 3), Vector2(3, 1)), Color(0, 0, 0, 0.3))


# --- Personnel ---------------------------------------------------------------------

func staff_count(role: Staff.Role) -> int:
	var n := 0
	for st in staff:
		if st.role == role:
			n += 1
	return n


func hire(role: Staff.Role) -> void:
	var st: Staff = StaffScript.new()
	st.setup(self, role, entrance_cell)
	objects.add_child(st)
	staff.append(st)
	staff_changed.emit()


func fire(role: Staff.Role) -> bool:
	for i in range(staff.size() - 1, -1, -1):
		if staff[i].role == role:
			var st := staff[i]
			staff.remove_at(i)
			st.dismiss()
			staff_changed.emit()
			return true
	return false


func litter_to_save() -> Array:
	var out := []
	for c in _litter:
		out.append([c.x, c.y, _litter[c]])
	return out


func restore_litter(arr: Array) -> void:
	for e in arr:
		var c := Vector2i(int(e[0]), int(e[1]))
		if is_walkable(c):
			_litter[c] = clampi(int(e[2]), 1, MAX_LITTER)
	_update_cleanliness()



## Un agent de sécurité patrouille-t-il à moins de `radius` cases ?
func security_near(c: Vector2i, radius := 6) -> bool:
	for p in _security_cells:
		if absi(p.x - c.x) <= radius and absi(p.y - c.y) <= radius:
			return true
	return false


## Une mascotte divertit-elle cette zone ?
func entertainer_near(c: Vector2i, radius := 4) -> bool:
	for p in _entertainer_cells:
		if absi(p.x - c.x) <= radius and absi(p.y - c.y) <= radius:
			return true
	return false


## Objet cassable le plus proche d'une case (pour le vandalisme)
func vandal_target(c: Vector2i, radius := 2) -> Building:
	for b in buildings:
		if b.can_vandalize() and absi(b.origin.x - c.x) <= radius and absi(b.origin.y - c.y) <= radius:
			return b
	return null


func vandalized_count() -> int:
	var n := 0
	for b in buildings:
		if b.vandalized:
			n += 1
	return n


## Bien-être moyen des enclos peuplés
func avg_welfare() -> float:
	var s := 0.0
	var n := 0
	for b in buildings:
		if b.data.is_enclosure() and not b.animals.is_empty():
			s += b.welfare
			n += 1
	return s / n if n > 0 else 0.0



## Zones à thème : chaque décor du même thème à moins de 4 cases d'une attraction = +10 % (max +30 %)
func update_themes() -> void:
	var themed: Array[Building] = []
	for b in buildings:
		if b.data.theme != &"" and not b.vandalized:
			themed.append(b)
	for b in buildings:
		if not b.data.is_ride():
			continue
		var counts := {}
		var lo := b.origin - Vector2i(4, 4)
		var hi := b.origin + b.data.size + Vector2i(3, 3)
		for d in themed:
			if d.origin.x >= lo.x and d.origin.x <= hi.x and d.origin.y >= lo.y and d.origin.y <= hi.y:
				counts[d.data.theme] = int(counts.get(d.data.theme, 0)) + 1
		var best: StringName = &""
		var n := 0
		for k in counts:
			if counts[k] > n:
				n = counts[k]
				best = k
		b.theme_name = best
		b.theme_bonus = minf(0.3, 0.1 * n)



# --- Terrassement -------------------------------------------------------------------

## Monte (+1) ou creuse (-1) une case. Creuser une case plate et vide crée de l'eau ;
## monter une case d'eau la comble. Les voisines suivent pour garder des pentes douces.
func terraform(cell: Vector2i, delta: int) -> bool:
	if delta < 0 and height_of(cell) == 0:
		return _dig_water(cell)
	if delta > 0 and terrain.get(cell, 0) == T_WATER:
		return _fill_water(cell)
	return set_height(cell, clampi(height_of(cell) + delta, 0, MAX_HEIGHT))


## Met une case à la hauteur voulue (aplanir) en adoucissant les alentours.
func set_height(cell: Vector2i, target: int) -> bool:
	if not in_bounds(cell):
		return false
	target = clampi(target, 0, MAX_HEIGHT)
	if height_of(cell) == target:
		return false
	var changes := {cell: target}
	var queue: Array[Vector2i] = [cell]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		var hp: int = changes[p]
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = p + d
			if not in_bounds(n):
				continue
			var hn: int = changes.get(n, height_of(n))
			if hn > hp + 1:
				changes[n] = hp + 1
				queue.append(n)
			elif hn < hp - 1:
				changes[n] = hp - 1
				queue.append(n)
	# Vérifications : terrain acheté, pas de rocher ni d'eau, bâtiments d'une case seulement
	var cost := 0
	var movers: Array[Building] = []
	for c in changes:
		var reason := _terraform_block(c)
		if reason != "":
			GameState.notify.emit(reason)
			return false
		var b: Building = _occupied.get(c)
		if b and not movers.has(b):
			movers.append(b)
		cost += absi(int(changes[c]) - height_of(c)) * TERRAFORM_COST
	if not GameState.spend(cost, "construction"):
		return false
	for c in changes:
		if int(changes[c]) <= 0:
			heights.erase(c)
		else:
			heights[c] = int(changes[c])
	for b in movers:
		b.move_to(b.origin)
	_relief_layer.queue_redraw()
	_litter_layer.queue_redraw()
	return true


## Raison qui empêche de modifier le relief d'une case ("" = possible)
func _terraform_block(c: Vector2i) -> String:
	if not is_owned(c):
		return "Terrain non acheté"
	if c == entrance_cell:
		return "On ne touche pas à l'entrée"
	if terrain.get(c, 0) == T_ROCK:
		return "Des rochers gênent : dégagez-les d'abord"
	if terrain.get(c, 0) == T_WATER or bridges.has(c):
		return "Un lac gêne : comblez-le d'abord"
	var b: Building = _occupied.get(c)
	if b and b.data.footprint(b.rot) != Vector2i.ONE:
		return "Un bâtiment gêne : %s" % b.data.display_name
	return ""


func _dig_water(cell: Vector2i) -> bool:
	if not in_bounds(cell) or not is_owned(cell) or cell == entrance_cell:
		return false
	if _occupied.has(cell) or is_walkable(cell) or terrain.has(cell):
		GameState.notify.emit("Videz la case avant de creuser un lac")
		return false
	if not GameState.spend(TERRAFORM_COST * 2, "construction"):
		return false
	terrain[cell] = T_WATER
	_astar.set_point_solid(cell, true)
	_water_layer.queue_redraw()
	buildings_changed.emit()
	return true


func _fill_water(cell: Vector2i) -> bool:
	if not is_owned(cell) or _occupied.has(cell):
		return false
	if not GameState.spend(TERRAFORM_COST * 2, "construction"):
		return false
	terrain.erase(cell)
	_water_layer.queue_redraw()
	buildings_changed.emit()
	return true


func heights_to_save() -> Array:
	var out := []
	for c in heights:
		out.append([c.x, c.y, heights[c]])
	return out


func restore_heights(arr: Array) -> void:
	heights.clear()
	for e in arr:
		heights[Vector2i(int(e[0]), int(e[1]))] = int(e[2])
	_relief_layer.queue_redraw()


## Dessin du relief : chaque case surélevée = un bloc (dessus + deux flancs de terre)
func _draw_relief() -> void:
	if heights.is_empty():
		return
	var cells: Array = heights.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x + a.y < b.x + b.y or (a.x + a.y == b.x + b.y and a.x < b.x))
	var hw := TILE_SIZE.x * 0.5
	var hh := TILE_SIZE.y * 0.5
	var tex: Texture2D = (ground.tile_set.get_source(0) as TileSetAtlasSource).texture
	var earth := Color("a47148")
	for c in cells:
		var h: int = heights[c]
		var ctr := cell_center(c)
		var up := Vector2(0, -h * LEVEL)
		var R := ctr + Vector2(hw, 0)
		var B := ctr + Vector2(0, hh)
		var L := ctr + Vector2(-hw, 0)
		_relief_layer.draw_colored_polygon(PackedVector2Array([R + up, B + up, B, R]), earth.darkened(0.25))
		_relief_layer.draw_colored_polygon(PackedVector2Array([L + up, B + up, B, L]), earth)
		for k in range(1, h):
			var o := Vector2(0, -k * LEVEL)
			_relief_layer.draw_polyline(PackedVector2Array([L + o, B + o, R + o]), Color(0, 0, 0, 0.12), 1.0)
		var lip := Vector2(0, 3)
		_relief_layer.draw_colored_polygon(PackedVector2Array([L + up, B + up, R + up, R + up + lip, B + up + lip, L + up + lip]), Color("5a9e3a"))
		var tile := ground.get_cell_atlas_coords(c).x
		if tile < 0:
			tile = TILE_GRASS
		_relief_layer.draw_texture_rect_region(tex, Rect2(ctr + up - Vector2(hw, hh), Vector2(TILE_SIZE)),
				Rect2(tile * TILE_SIZE.x, 0, TILE_SIZE.x, TILE_SIZE.y))
		_relief_layer.draw_colored_polygon(PackedVector2Array([ctr + up + Vector2(0, -hh), R + up, B + up, L + up]), Color(1, 1, 0.85, 0.035 * h))
