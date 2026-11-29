class_name Visitor
extends Node2D
## Un visiteur : choisit une attraction, y marche, fait la queue, paie, repart.

enum State { IDLE, WALKING, QUEUED, RIDING, LEAVING }

const SPEED := 42.0 ## px/s
const MAX_STAY := 240.0 ## s de jeu avant de vouloir rentrer

var world: IsoWorld
var state: State = State.IDLE
var cell: Vector2i
var cash: int
var happiness: float = 60.0 ## 0..100
var hunger: float ## 0..100
var target: Building

var _path: PackedVector2Array
var _path_idx := 0
var _target_cell: Vector2i
var _patience := 0.0
var _stay := 0.0
var _think := 0.0
var _visited: Dictionary = {} ## id -> nb de fois
var _offset: Vector2
var _shirt: Color


func setup(w: IsoWorld, start: Vector2i) -> void:
	world = w
	cell = start
	cash = randi_range(25, 110)
	hunger = randf_range(0.0, 35.0)
	_offset = Vector2(randf_range(-8, 8), randf_range(-3, 3))
	_shirt = Color.from_hsv(randf(), 0.6, 0.9)
	position = world.cell_center(cell) + _offset


func _process(delta: float) -> void:
	_stay += delta
	if state != State.RIDING:
		hunger = minf(100.0, hunger + delta * 1.0)
		happiness -= delta * (0.25 + (0.8 if hunger > 70.0 else 0.0))
	happiness = clampf(happiness, 0.0, 100.0)

	match state:
		State.IDLE:
			_think -= delta
			if _think <= 0.0:
				_choose_next()
		State.WALKING, State.LEAVING:
			_walk(delta)
		State.QUEUED:
			_patience -= delta
			happiness -= delta * 0.6
			if _patience <= 0.0 or not is_instance_valid(target):
				if is_instance_valid(target):
					target.leave_queue(self)
				happiness -= 5.0
				_go_idle()

	if state != State.LEAVING and state != State.RIDING and state != State.QUEUED:
		if happiness < 12.0 or _stay > MAX_STAY or cash <= 2:
			_leave()
	queue_redraw()


func _walk(delta: float) -> void:
	if _path_idx >= _path.size():
		_arrived()
		return
	var goal := _path[_path_idx] + _offset
	var step := SPEED * delta
	if position.distance_to(goal) <= step:
		position = goal
		cell = world.world_to_cell(_path[_path_idx])
		_path_idx += 1
		# Le chemin a pu être détruit sous nos pieds.
		if not world.is_walkable(cell):
			_despawn()
	else:
		position = position.move_toward(goal, step)


func _arrived() -> void:
	if state == State.LEAVING:
		_despawn()
		return
	if not is_instance_valid(target):
		_go_idle()
		return
	if target.try_enqueue(self):
		state = State.QUEUED
		_patience = 20.0 + randf() * 15.0
	else:
		happiness -= 4.0
		_go_idle()


func _choose_next() -> void:
	var best: Building = null
	var best_score := 0.0
	var best_path := PackedVector2Array()
	var best_cell := cell
	for b in world.buildings:
		if b.data.kind == BuildingData.Kind.DECOR or b.ticket_price > cash or b.is_queue_full():
			continue
		var score: float
		if b.data.kind == BuildingData.Kind.SHOP:
			score = hunger * 0.6 * (b.data.hunger_relief / 50.0)
		else:
			score = b.data.appeal / (1.0 + _visited.get(b.data.id, 0) * 1.5)
		score *= b.value_factor() * randf_range(0.6, 1.4)
		if score <= best_score:
			continue
		# Accès le plus proche accessible
		for ac in world.access_cells(b):
			var p := world.find_path(cell, ac)
			if not p.is_empty():
				best = b
				best_score = score
				best_path = p
				best_cell = ac
				break
	if best == null:
		# Rien à faire : on flâne un peu, puis on s'ennuie.
		happiness -= 3.0
		_think = 3.0
		return
	target = best
	_target_cell = best_cell
	_follow(best_path)
	state = State.WALKING


func _follow(p: PackedVector2Array) -> void:
	_path = p
	_path_idx = 0


func _go_idle() -> void:
	target = null
	state = State.IDLE
	_think = randf_range(0.5, 2.0)


func _leave() -> void:
	target = null
	var p := world.find_path(cell, world.entrance_cell)
	if p.is_empty():
		_despawn()
		return
	_follow(p)
	state = State.LEAVING


func _despawn() -> void:
	GameState.visitor_left(happiness)
	queue_free()


# --- Appelés par Building ---------------------------------------------------------

func pay(amount: int) -> bool:
	if amount > cash:
		return false
	cash -= amount
	return true


func on_boarded(_b: Building) -> void:
	state = State.RIDING
	visible = false


func on_rejected() -> void:
	happiness -= 3.0
	_go_idle()


func on_ride_finished(b: Building) -> void:
	visible = true
	happiness += b.data.appeal
	hunger = maxf(0.0, hunger - b.data.hunger_relief)
	_visited[b.data.id] = _visited.get(b.data.id, 0) + 1
	cell = _target_cell
	position = world.cell_center(cell) + _offset
	_go_idle()


func on_building_removed(_b: Building) -> void:
	visible = true
	happiness -= 8.0
	if state == State.RIDING:
		cell = _target_cell
		position = world.cell_center(cell) + _offset
	_go_idle()


# --- Rendu placeholder ---------------------------------------------------------------

func _draw() -> void:
	draw_circle(Vector2(0, 0), 3.0, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-2.5, -11, 5, 8), _shirt)
	draw_circle(Vector2(0, -14), 3.0, Color("f5cba7"))
	# Petite bulle d'humeur
	var mood := Color.RED.lerp(Color.GREEN, happiness / 100.0)
	draw_circle(Vector2(0, -21), 1.8, mood)
