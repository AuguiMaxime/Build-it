class_name BuildController
extends Node
## Modes de construction : placer, déplacer, chemins, bulldozer, achat de terrain.
## Placement : un clic sur le terrain pose le bâtiment en aperçu (il ne se construit
## PAS tout seul). On peut le faire glisser ou recliquer ailleurs pour le déplacer,
## puis on valide avec le bouton "Construire".
## Juste après une construction, "Annuler" la rembourse intégralement.

signal mode_changed(hint: String)
## Toucher un bâtiment hors mode construction (null = touché dans le vide)
signal building_selected(b: Building)
signal visitor_selected(v: Visitor)
## État du fantôme / de la parcelle pour l'interface (bouton de validation)
signal ghost_changed(shown: bool, valid: bool)
## Une annulation est possible (ou ne l'est plus)
signal undo_changed(available: bool)

enum Mode { NONE, PLACE, MOVE, PATH, BULLDOZE, LAND, RELIEF }

const BuildingScript := preload("res://scripts/world/building.gd")
const UNDO_WINDOW := 12.0 ## secondes réelles pour annuler

var mode: Mode = Mode.NONE
var world: IsoWorld
var camera: TouchCamera

var _selected: BuildingData
var _ghost: Building
var _moving: Building
var _last_painted := Vector2i(-999, -999)
var _chunk := Vector2i(-1, -1)
var _undo_building: Building
var _undo_until := 0
## Orientation de l'aperçu ; automatique (face au chemin) tant qu'on n'a pas pivoté à la main
var _rot := 0
var _manual_rot := false
var _ghost_cell := Vector2i.ZERO
## Terrassement : "up" (monter), "down" (creuser), "flat" (aplanir à la hauteur de la 1re case touchée)
var relief_op := "up"
var _stroke_cells: Dictionary = {}
var _flat_target := 0


func setup(w: IsoWorld, cam: TouchCamera) -> void:
	world = w
	camera = cam
	camera.tapped.connect(_on_tap)
	camera.painted.connect(_on_paint)
	camera.paint_started.connect(_on_paint_started)
	camera.hovered.connect(_on_hover)
	camera.grabbed_drag.connect(_on_grab_drag)
	camera.grab_test = _is_on_ghost


func _process(_delta: float) -> void:
	if _undo_building and Time.get_ticks_msec() > _undo_until:
		_undo_building = null
		undo_changed.emit(false)


func selected_data() -> BuildingData:
	return _selected if mode == Mode.PLACE or mode == Mode.MOVE else null


## Montant affiché sur le bouton de validation
func pending_cost() -> int:
	match mode:
		Mode.PLACE:
			return _selected.cost
		Mode.LAND:
			return world.land_price()
	return 0


func select_building(d: BuildingData) -> void:
	_reset()
	_selected = d
	_rot = 0
	_manual_rot = false
	_set_mode(Mode.PLACE, "Cliquez sur le terrain pour poser le bâtiment")


func start_move(b: Building) -> void:
	_reset()
	_selected = b.data
	_moving = b
	_rot = b.rot
	_manual_rot = true
	b.modulate.a = 0.35
	_set_mode(Mode.MOVE, "Choisissez le nouvel emplacement, puis validez")
	_move_ghost(b.origin + (b.fsize() - Vector2i.ONE) / 2)


func select_path() -> void:
	_reset()
	_set_mode(Mode.PATH, "Glissez pour tracer des chemins (%d $/case)" % Catalog.PATH_COST)


func select_bulldoze() -> void:
	_reset()
	_set_mode(Mode.BULLDOZE, "Glissez pour détruire (50 % remboursés)")


func select_relief(op: String) -> void:
	_reset()
	relief_op = op
	var hints := {"up": "Glissez pour monter le terrain (%d $ par niveau)", "down": "Glissez pour creuser — une case plate devient un lac (%d $ par niveau)",
		"flat": "Glissez pour aplanir à la hauteur de la première case touchée (%d $ par niveau)"}
	_set_mode(Mode.RELIEF, hints[op] % IsoWorld.TERRAFORM_COST)


func select_land() -> void:
	_reset()
	world.show_land_prices = true
	_set_mode(Mode.LAND, "Touchez une parcelle à vendre pour agrandir le parc")


func cancel() -> void:
	_reset()
	_set_mode(Mode.NONE, "")


## Bouton de validation de l'interface.
func confirm() -> void:
	match mode:
		Mode.PLACE:
			if _ghost == null:
				return
			if not world.can_place(_selected, _ghost.origin, null, _rot):
				GameState.notify.emit("Emplacement occupé")
				return
			var b := world.place_building(_selected, _ghost.origin, false, _rot)
			if b:
				world.float_text(b.global_position + Vector2(0, -b.data.height - 10), "-%d $" % _selected.cost, UiTheme.BAD)
				_undo_building = b
				_undo_until = Time.get_ticks_msec() + int(UNDO_WINDOW * 1000)
				undo_changed.emit(true)
				# Construit : on enlève l'aperçu, un nouveau clic en posera un autre
				_clear_ghost()
				mode_changed.emit("Construit ! Cliquez ailleurs pour en poser un autre, ou fermez")
			else:
				_refresh_ghost()
		Mode.MOVE:
			if _ghost and world.move_building(_moving, _ghost.origin, _rot):
				GameState.notify.emit("%s déplacé" % _selected.display_name)
				cancel()
		Mode.LAND:
			if world.buy_chunk(_chunk):
				GameState.notify.emit("Nouveau terrain acheté !")
				_chunk = Vector2i(-1, -1)
				world.highlighted_chunk = _chunk
				ghost_changed.emit(false, false)


## Quart de tour de l'aperçu (bouton Pivoter ou touche R).
func rotate() -> void:
	if (mode != Mode.PLACE and mode != Mode.MOVE) or _selected == null:
		return
	_rot = (_rot + 1) % 4
	_manual_rot = true
	if _ghost:
		_move_ghost(_ghost_cell)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		rotate()


## Annule la dernière construction (remboursement complet).
func undo() -> void:
	if _undo_building and is_instance_valid(_undo_building) and _undo_building in world.buildings:
		var label := _undo_building.data.display_name
		world.demolish(_undo_building, 1.0)
		GameState.notify.emit("%s annulé, remboursé" % label)
	_undo_building = null
	undo_changed.emit(false)
	_refresh_ghost()


func _reset() -> void:
	_clear_ghost()
	if is_instance_valid(_moving):
		_moving.modulate.a = 1.0
	_moving = null
	_chunk = Vector2i(-1, -1)
	world.highlighted_chunk = _chunk
	world.show_land_prices = false


func _set_mode(m: Mode, hint: String) -> void:
	mode = m
	camera.paint_mode = m == Mode.PATH or m == Mode.BULLDOZE or m == Mode.RELIEF
	world.show_grid = m != Mode.NONE and m != Mode.LAND
	_last_painted = Vector2i(-999, -999)
	if m != Mode.NONE:
		building_selected.emit(null)
	mode_changed.emit(hint)
	ghost_changed.emit(_ghost != null, _ghost != null and _ghost.ghost_valid)


func _on_tap(world_pos: Vector2) -> void:
	var cell := world.world_to_cell(world_pos)
	match mode:
		Mode.NONE:
			var v := world.visitor_near(world_pos)
			if v:
				visitor_selected.emit(v)
				return
			building_selected.emit(world.building_at(cell))
		Mode.PLACE, Mode.MOVE:
			# Un clic pose (ou déplace) l'aperçu. On ne construit qu'avec le bouton.
			_move_ghost(cell)
			if mode == Mode.PLACE:
				mode_changed.emit("Glissez l'aperçu ou cliquez ailleurs pour le déplacer, puis « Construire »")
		Mode.LAND:
			var ch := world.chunk_of(cell)
			if world.can_buy_chunk(ch):
				_chunk = ch
				world.highlighted_chunk = ch
				ghost_changed.emit(true, GameState.can_afford(world.land_price()))
			else:
				GameState.notify.emit("Parcelle non disponible : elle doit toucher votre terrain")


func _on_hover(_world_pos: Vector2) -> void:
	pass # l'aperçu ne suit plus la souris : on le pose d'un clic


func _on_grab_drag(world_pos: Vector2) -> void:
	if mode == Mode.PLACE or mode == Mode.MOVE:
		_move_ghost(world.world_to_cell(world_pos))


func _is_on_ghost(world_pos: Vector2) -> bool:
	if (mode != Mode.PLACE and mode != Mode.MOVE) or _ghost == null:
		return false
	return world.world_to_cell(world_pos) in _ghost.cells()


## Cherche, en spirale, une case où le bâtiment tient (de préférence près d'un chemin).
func _nearest_free_cell(center: Vector2i) -> Vector2i:
	var half := (_selected.footprint(_rot) - Vector2i.ONE) / 2
	var fallback := Vector2i(-1, -1)
	for r in range(0, 14):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var cell := center + Vector2i(dx, dy)
				var origin := cell - half
				if not world.can_place(_selected, origin, null, _rot):
					continue
				if _touches_path(origin):
					return cell
				if fallback.x < 0:
					fallback = cell
	return fallback if fallback.x >= 0 else center


func _touches_path(origin: Vector2i) -> bool:
	if not _selected.is_usable():
		return true
	for c in world.footprint_cells(origin, _selected.footprint(_rot)):
		for n in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if world.is_walkable(c + n):
				return true
	return false


func _move_ghost(cell: Vector2i) -> void:
	_ghost_cell = cell
	# Orientation automatique : la façade se tourne vers le chemin le plus proche
	if not _manual_rot:
		var r := world.best_rotation(cell, _selected)
		if r >= 0:
			_rot = r
	# On centre l'emprise sur la case visée.
	var origin := cell - (_selected.footprint(_rot) - Vector2i.ONE) / 2
	if _ghost == null:
		_ghost = BuildingScript.new()
		_ghost.setup(_selected, origin, world, true, _rot)
		_ghost.z_index = 10
		world.add_child(_ghost)
	else:
		_ghost.rot = _rot
		_ghost.move_to(origin)
	_refresh_ghost()


func _refresh_ghost() -> void:
	if _ghost == null:
		return
	var ok := world.can_place(_selected, _ghost.origin, _moving, _rot)
	if mode == Mode.PLACE:
		ok = ok and GameState.can_afford(_selected.cost)
	_ghost.ghost_valid = ok
	_ghost.queue_redraw()
	ghost_changed.emit(true, ok)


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
		Mode.RELIEF:
			_relief(cell)


func _on_paint_started() -> void:
	_stroke_cells.clear()
	_last_painted = Vector2i(-999, -999)


func _relief(cell: Vector2i) -> void:
	# Chaque case n'est modifiée qu'une fois par geste ; « aplanir » vise la 1re case touchée
	if _stroke_cells.is_empty():
		_flat_target = world.height_of(cell)
	if _stroke_cells.has(cell):
		return
	_stroke_cells[cell] = true
	var before := GameState.money
	var ok := false
	match relief_op:
		"up": ok = world.terraform(cell, 1)
		"down": ok = world.terraform(cell, -1)
		_: ok = world.set_height(cell, _flat_target)
	if ok and GameState.money < before:
		world.float_text(world.cell_center(cell) - Vector2(0, world.height_px(cell) + 10), "-%d $" % (before - GameState.money), UiTheme.BAD)


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	ghost_changed.emit(false, false)
