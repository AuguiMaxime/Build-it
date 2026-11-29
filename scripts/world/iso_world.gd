class_name IsoWorld
extends Node2D
## Le parc : grille isométrique, chemins, bâtiments, pathfinding, déchets,
## personnel et spawn des visiteurs.

signal buildings_changed
signal staff_changed

const MAP_SIZE := Vector2i(40, 40)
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

var entrance_cell := Vector2i(MAP_SIZE.x / 2, MAP_SIZE.y - 1)
var buildings: Array[Building] = []
var staff: Array[Staff] = []

var ground: TileMapLayer
## Conteneur trié en Y : bâtiments + visiteurs se masquent correctement.
var objects: Node2D

var _astar := AStarGrid2D.new()
var _occupied: Dictionary = {} ## Vector2i -> Building
var _spawn_timer := 0.0
var _litter: Dictionary = {} ## Vector2i -> nb de déchets
var _litter_claims: Dictionary = {} ## Vector2i -> Staff
var _litter_layer: Node2D


func _ready() -> void:
	ground = TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = _build_tileset()
	add_child(ground)

	_litter_layer = Node2D.new()
	_litter_layer.name = "Litter"
	_litter_layer.draw.connect(_draw_litter)
	add_child(_litter_layer)

	objects = Node2D.new()
	objects.name = "Objects"
	objects.y_sort_enabled = true
	add_child(objects)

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

	# Entrée + petit bout d'allée de départ
	_set_walkable(entrance_cell, TILE_ENTRANCE)
	for i in range(1, 7):
		_set_walkable(entrance_cell + Vector2i(0, -i), TILE_PATH)

	GameState.day_passed.connect(_on_day_passed)
	buildings_changed.connect(_update_park_scores)


func _process(delta: float) -> void:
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
	_astar.set_point_solid(cell, false)


# --- Requêtes sur la grille -----------------------------------------------------

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < MAP_SIZE.x and cell.y < MAP_SIZE.y


func is_walkable(cell: Vector2i) -> bool:
	if not in_bounds(cell):
		return false
	var t := ground.get_cell_atlas_coords(cell).x
	return t == TILE_PATH or t == TILE_ENTRANCE


func is_free(cell: Vector2i) -> bool:
	return in_bounds(cell) and not _occupied.has(cell) and not is_walkable(cell)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return ground.local_to_map(ground.to_local(world_pos))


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

func can_place(data: BuildingData, origin: Vector2i) -> bool:
	for c in footprint_cells(origin, data.size):
		if not is_free(c):
			return false
	return true


## free = true : pas de paiement (utilisé au chargement d'une sauvegarde).
func place_building(data: BuildingData, origin: Vector2i, free := false) -> Building:
	if not can_place(data, origin):
		return null
	if not free and not GameState.spend(data.cost, "construction"):
		return null
	var b: Building = BuildingScript.new()
	b.setup(data, origin, self)
	for c in b.cells():
		_occupied[c] = b
	objects.add_child(b)
	buildings.append(b)

	buildings_changed.emit()
	if not free and data.is_usable() and access_cells(b).is_empty():
		GameState.notify.emit("%s n'est relié à aucun chemin !" % data.display_name)
	return b


func place_path(cell: Vector2i) -> bool:
	if not is_free(cell):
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
	if is_walkable(cell) and cell != entrance_cell:
		ground.set_cell(cell, 0, Vector2i(TILE_GRASS, 0))
		_astar.set_point_solid(cell, true)
		clean(cell)
		return true
	return false


func demolish(b: Building) -> void:
	for c in b.cells():
		_occupied.erase(c)
	buildings.erase(b)
	GameState.earn(b.data.cost / 2, "reventes")
	b.demolish()
	buildings_changed.emit()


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
	_litter.clear()
	_litter_layer.queue_redraw()


func restore_path(cell: Vector2i) -> void:
	if in_bounds(cell) and not _occupied.has(cell):
		_set_walkable(cell, TILE_PATH)


# --- Visiteurs & économie --------------------------------------------------------

func max_visitors() -> int:
	var rides := 0
	for b in buildings:
		if b.data.kind == BuildingData.Kind.RIDE:
			rides += 1
	return 5 + rides * 6 + int(GameState.popularity * 1.5)


func _spawn_interval() -> float:
	# Plus le parc est populaire, plus les visiteurs arrivent vite.
	var base := lerpf(6.0, 0.6, GameState.popularity / 100.0)
	# Un prix d'entrée élevé décourage.
	var fee_factor := 1.0 + GameState.entry_fee / 25.0
	return base * fee_factor


func _try_spawn_visitor() -> void:
	if GameState.visitors_in_park >= max_visitors():
		return
	var v: Visitor = VisitorScript.new()
	v.setup(self, entrance_cell)
	objects.add_child(v)
	GameState.visitor_entered()
	GameState.earn(GameState.entry_fee, "entrees")


func _on_day_passed(_day: int) -> void:
	var total := 0
	for b in buildings:
		total += b.data.upkeep
	if total > 0:
		GameState.charge(total, "entretien")
	var salaries := 0
	for st in staff:
		salaries += Catalog.STAFF[Staff.role_key(st.role)].salary
	if salaries > 0:
		GameState.charge(salaries, "salaires")


func _update_park_scores() -> void:
	var ride := 0.0
	var decor := 0.0
	var seen := {}
	for b in buildings:
		match b.data.kind:
			BuildingData.Kind.RIDE:
				# La variété compte : un doublon rapporte moitié moins.
				ride += b.data.appeal * (0.5 if seen.has(b.data.id) else 1.0)
				seen[b.data.id] = true
			BuildingData.Kind.SHOP, BuildingData.Kind.SERVICE:
				ride += b.data.appeal
			BuildingData.Kind.DECOR:
				decor += b.data.appeal
	GameState.ride_score = ride
	GameState.decor_score = decor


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
		if r <= 0:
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
		var center := cell_center(c)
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
