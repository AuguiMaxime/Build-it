class_name Visitor
extends Node2D
## Un visiteur : choisit où aller selon ses envies et ses besoins, fait la queue,
## paie, salit (ou pas) le parc, se plaint, puis repart.

enum State { IDLE, WALKING, QUEUED, RIDING, LEAVING }

const SPEED := 42.0 ## px/s
const MAX_STAY := 300.0 ## s de jeu avant de vouloir rentrer
const NEED_DISCOMFORT := 70.0 ## au-dessus, le besoin fait baisser le bonheur
const NEED_COMPLAIN := 90.0 ## au-dessus, le visiteur se plaint

## Vitesse d'augmentation des besoins (par seconde de jeu)
const RATES := {"hunger": 0.8, "thirst": 1.1, "bladder": 0.7, "fatigue": 0.5}
const NEED_COMPLAINT := {"hunger": "faim", "thirst": "soif", "bladder": "toilettes", "fatigue": "fatigue"}

var world: IsoWorld
var state: State = State.IDLE
var cell: Vector2i
var cash: int
var happiness: float = 60.0 ## 0..100
var needs := {"hunger": 0.0, "thirst": 0.0, "bladder": 0.0, "fatigue": 0.0} ## 0..100
var target: Building
var has_trash := false

var _path: PackedVector2Array
var _path_idx := 0
var _target_cell: Vector2i
var _patience := 0.0
var _stay := 0.0
var _think := 0.0
var _trash_timer := 0.0
var _visited: Dictionary = {} ## id -> nb de fois
var _complained: Dictionary = {}
var _offset: Vector2
var _shirt: Color


func setup(w: IsoWorld, start: Vector2i) -> void:
	world = w
	cell = start
	cash = randi_range(30, 130)
	for k in needs:
		needs[k] = randf_range(0.0, 35.0)
	_offset = Vector2(randf_range(-8, 8), randf_range(-3, 3))
	_shirt = Color.from_hsv(randf(), 0.6, 0.9)
	position = world.cell_center(cell) + _offset
	if GameState.entry_fee > 15:
		happiness -= (GameState.entry_fee - 15) * 1.0
		complain_once("entree")


func _process(delta: float) -> void:
	_stay += delta
	if state != State.RIDING:
		var walking := state == State.WALKING or state == State.LEAVING
		for k in needs:
			var rate: float = RATES[k] * (1.6 if k == "fatigue" and walking else 1.0)
			needs[k] = minf(100.0, needs[k] + delta * rate)
			if needs[k] > NEED_DISCOMFORT:
				happiness -= delta * 0.5
			if needs[k] > NEED_COMPLAIN:
				complain_once(NEED_COMPLAINT[k])
		happiness -= delta * 0.2 # l'ennui guette
	happiness = clampf(happiness, 0.0, 100.0)

	if has_trash and state != State.RIDING and state != State.QUEUED:
		_trash_timer -= delta
		if _trash_timer <= 0.0:
			has_trash = false
			world.add_litter(cell)

	match state:
		State.IDLE:
			_think -= delta
			if _think <= 0.0:
				_choose_next()
		State.WALKING, State.LEAVING:
			_walk(delta)
		State.QUEUED:
			_patience -= delta
			happiness -= delta * 0.5
			if _patience <= 0.0 or not is_instance_valid(target):
				if is_instance_valid(target):
					target.leave_queue(self)
				happiness -= 5.0
				complain_once("file")
				_go_idle()

	if state == State.IDLE or state == State.WALKING:
		if happiness < 12.0 or _stay > MAX_STAY or cash <= 1:
			_leave()
	queue_redraw()


func complain_once(key: String) -> void:
	if not _complained.has(key):
		_complained[key] = true
		GameState.complain(key)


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
			return
		_on_step()
	else:
		position = position.move_toward(goal, step)


## À chaque case : saleté, poubelles.
func _on_step() -> void:
	var litter := world.litter_at(cell)
	if litter > 0:
		happiness -= 0.6 * litter
		if litter >= 2:
			complain_once("sale")
	if has_trash and world.bin_near(cell):
		has_trash = false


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
		if target.broken:
			complain_once("panne")
		_go_idle()


## Intérêt pour un bâtiment (0 = aucun).
func _score(b: Building) -> float:
	if not b.is_open() or b.ticket_price > cash or b.is_queue_full():
		return 0.0
	var d := b.data
	var need_score: float = (needs.hunger * maxf(0.0, d.hunger_relief)
		+ needs.thirst * maxf(0.0, d.thirst_relief)
		+ needs.bladder * maxf(0.0, d.bladder_relief)
		+ needs.fatigue * maxf(0.0, d.fatigue_relief)) / 80.0
	var fun := 0.0
	if d.kind == BuildingData.Kind.RIDE:
		var urgent: float = needs.values().max()
		fun = d.appeal / (1.0 + _visited.get(d.id, 0) * 1.5) * (1.0 - urgent / 200.0)
	var s: float = fun + need_score
	if s <= 0.0:
		return 0.0
	return s * b.value_factor() * randf_range(0.6, 1.4)


func _choose_next() -> void:
	var best: Building = null
	var best_score := 0.0
	var best_path := PackedVector2Array()
	var best_cell := cell
	for b in world.buildings:
		var score := _score(b)
		if score <= best_score:
			continue
		# Accès accessible le plus proche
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
		complain_once("ennui")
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
	if is_instance_valid(target) and state == State.QUEUED:
		target.leave_queue(self)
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
	var d := b.data
	happiness += d.appeal
	needs.hunger = clampf(needs.hunger - d.hunger_relief, 0.0, 100.0)
	needs.thirst = clampf(needs.thirst - d.thirst_relief, 0.0, 100.0)
	needs.bladder = clampf(needs.bladder - d.bladder_relief, 0.0, 100.0)
	needs.fatigue = clampf(needs.fatigue - d.fatigue_relief, 0.0, 100.0)
	# Soulager un besoin pressant fait vraiment plaisir
	happiness += (d.hunger_relief + d.thirst_relief + d.bladder_relief + d.fatigue_relief) * 0.08
	if d.leaves_trash:
		has_trash = true
		_trash_timer = randf_range(4.0, 12.0)
	_visited[d.id] = _visited.get(d.id, 0) + 1
	cell = _target_cell
	position = world.cell_center(cell) + _offset
	_go_idle()


func on_building_broken(_b: Building) -> void:
	happiness -= 6.0
	complain_once("panne")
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
	if has_trash:
		draw_rect(Rect2(2.5, -8, 2.5, 3), Color.WHITE)
	# Petite bulle d'humeur
	var mood := Color.RED.lerp(Color.GREEN, happiness / 100.0)
	draw_circle(Vector2(0, -21), 1.8, mood)
