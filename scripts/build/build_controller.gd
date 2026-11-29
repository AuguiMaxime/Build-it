class_name BuildController
extends Node
## Gère les modes de construction : placer un bâtiment, tracer des chemins, détruire.

signal mode_changed(hint: String)
## Toucher un bâtiment hors mode construction (null = touché dans le vide)
signal building_selected(b: Building)

enum Mode { NONE, PLACE, PATH, BULLDOZE }

const BuildingScript := preload("res://scripts/world/building.gd")

var mode: Mode = Mode.NONE
var world: IsoWorld
var camera: TouchCamera

var _selected: BuildingData
var _ghost: Building
var _last_painted := Vector2i(-999, -999)


func setup(w: IsoWorld, cam: TouchCamera) -> void:
	world = w
	camera = cam
	camera.tapped.connect(_on_tap)
	camera.painted.connect(_on_paint)


func select_building(d: BuildingData) -> void:
	_clear_ghost()
	_selected = d
	_set_mode(Mode.PLACE, "%s (%d $) : touchez pour placer, touchez à nouveau pour construire" % [d.display_name, d.cost])


func select_path() -> void:
	_clear_ghost()
	_set_mode(Mode.PATH, "Chemin (%d $/case) : glissez pour tracer, 2 doigts pour bouger" % Catalog.PATH_COST)


func select_bulldoze() -> void:
	_clear_ghost()
	_set_mode(Mode.BULLDOZE, "Bulldozer : glissez pour détruire (50 % remboursés)")


func cancel() -> void:
	_clear_ghost()
	_set_mode(Mode.NONE, "")


func _set_mode(m: Mode, hint: String) -> void:
	mode = m
	if m != Mode.NONE:
		building_selected.emit(null)
	camera.paint_mode = m == Mode.PATH or m == Mode.BULLDOZE
	_last_painted = Vector2i(-999, -999)
	mode_changed.emit(hint)


func _on_tap(world_pos: Vector2) -> void:
	var cell := world.world_to_cell(world_pos)
	if mode == Mode.NONE:
		building_selected.emit(world.building_at(cell))
		return
	if mode != Mode.PLACE:
		return
	# On centre l'emprise sur la case touchée.
	var origin := cell - (_selected.size - Vector2i.ONE) / 2
	if _ghost and _ghost.origin == origin:
		if world.can_place(_selected, origin):
			world.place_building(_selected, origin)
			_clear_ghost()
		return
	if _ghost == null:
		_ghost = BuildingScript.new()
		_ghost.setup(_selected, origin, world, true)
		_ghost.z_index = 10
		world.add_child(_ghost)
	else:
		_ghost.move_to(origin)
	_ghost.ghost_valid = world.can_place(_selected, origin)
	_ghost.queue_redraw()


func _on_paint(world_pos: Vector2) -> void:
	var cell := world.world_to_cell(world_pos)
	if cell == _last_painted:
		return
	_last_painted = cell
	match mode:
		Mode.PATH:
			world.place_path(cell)
		Mode.BULLDOZE:
			world.bulldoze(cell)


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
