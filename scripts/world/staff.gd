class_name Staff
extends Node2D
## Personnel du parc qui circule sur les chemins.
## - Agent d'entretien : ramasse les déchets.
## - Mécanicien : répare les pannes, puis entretient les attractions usées.
## - Soigneur : nourrit les animaux du zoo.
## - Agent de sécurité : patrouille ; aucun visiteur n'ose casser quoi que ce soit près de lui.
## - Animateur (mascotte) : va divertir les files d'attente les plus longues.

enum Role { CLEANER, MECHANIC, KEEPER, SECURITY, ENTERTAINER }
enum State { IDLE, WALKING, WORKING }

const SPEED := 50.0
const CLEAN_TIME := 1.0
const REPAIR_TIME := 5.0
const INSPECT_BELOW := 80.0 ## le mécanicien entretient sous cet état
const FEED_TIME := 3.0
const FEED_BELOW := 70.0 ## le soigneur nourrit les enclos sous ce niveau

## Hauteur du relief sous le personnage (lissée)
var _lift := 0.0
var role: Role
var world: IsoWorld
var state: State = State.IDLE
var cell: Vector2i

var _path: PackedVector2Array
var _path_idx := 0
var _job_cell: Vector2i
var _job_building: Building
var _work_left := 0.0
var _think := 0.0
var _offset := Vector2(randf_range(-6, 6), randf_range(-2, 2))
## Apparence (purement visuelle)
var _look: Dictionary
var _dir := Vector2(1, 1)
var _phase := 0.0
var _moving := false
var _last_pos := Vector2.ZERO


func setup(w: IsoWorld, r: Role, start: Vector2i) -> void:
	world = w
	role = r
	cell = start
	position = world.cell_center(cell) + _offset


static func role_key(r: Role) -> String:
	match r:
		Role.CLEANER: return "cleaner"
		Role.KEEPER: return "keeper"
		Role.SECURITY: return "security"
		Role.ENTERTAINER: return "entertainer"
	return "mechanic"


func _process(delta: float) -> void:
	_lift = move_toward(_lift, world.lift_at(position), delta * 90.0)
	match state:
		State.IDLE:
			_think -= delta
			if _think <= 0.0:
				_think = 1.0
				_find_job()
		State.WALKING:
			_walk(delta)
		State.WORKING:
			_work_left -= delta
			if _work_left <= 0.0:
				_finish_job()
	var d := position - _last_pos
	_last_pos = position
	_moving = d.length_squared() > 0.0001
	if _moving:
		_dir = d.normalized()
		_phase += delta * 11.0
	queue_redraw()


func _walk(delta: float) -> void:
	if _path_idx >= _path.size():
		_start_work()
		return
	var goal := _path[_path_idx] + _offset
	var step := SPEED * delta
	if position.distance_to(goal) <= step:
		position = goal
		cell = world.world_to_cell(_path[_path_idx])
		_path_idx += 1
		if not world.is_walkable(cell):
			# Chemin détruit : on se replace à l'entrée
			cell = world.entrance_cell
			position = world.cell_center(cell) + _offset
			_release_job()
			state = State.IDLE
			return
		# Un agent ramasse tout ce qu'il croise
		if role == Role.CLEANER and world.litter_at(cell) > 0:
			world.clean(cell)
	else:
		position = position.move_toward(goal, step)


func _find_job() -> void:
	match role:
		Role.CLEANER: _find_litter()
		Role.KEEPER: _find_feeding()
		Role.SECURITY: _wander(9)
		Role.ENTERTAINER: _find_queue()
		_: _find_repair()


## L'animateur rejoint la file d'attente la plus longue
func _find_queue() -> void:
	var best: Building = null
	var best_q := 2
	for b in world.buildings:
		if b.queue.size() > best_q and b.data.is_ride():
			best = b
			best_q = b.queue.size()
	if best == null:
		_wander(6)
		return
	var acc := world.access_cells(best)
	if acc.is_empty():
		_wander(6)
		return
	var p := world.find_path(cell, acc[0])
	if p.size() < 2:
		state = State.WORKING
		_work_left = 6.0
		return
	_job_cell = Vector2i(-1, -1)
	_go(p)


func _find_feeding() -> void:
	var best: Building = null
	var best_fed := FEED_BELOW
	for b in world.buildings:
		if not b.data.is_enclosure() or b.keeper_assigned or b.animals.is_empty():
			continue
		if b.fed < best_fed:
			var acc := world.access_cells(b)
			if acc.is_empty():
				continue
			var p := world.find_path(cell, acc[0])
			if p.is_empty():
				continue
			best = b
			best_fed = b.fed
			_path = p
	if best == null:
		_wander()
		return
	best.keeper_assigned = true
	_job_building = best
	_go(_path)


func _find_litter() -> void:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for c in world.litter_cells():
		if world.is_litter_claimed(c):
			continue
		var d := float((c - cell).length_squared())
		if d < best_d:
			best_d = d
			best = c
	if best.x < 0:
		_wander()
		return
	var p := world.find_path(cell, best)
	if p.is_empty():
		_wander()
		return
	world.claim_litter(best, self)
	_job_cell = best
	_go(p)


func _find_repair() -> void:
	var best: Building = null
	var best_prio := -1.0
	for b in world.buildings:
		if (not b.can_break() and not b.vandalized) or b.mechanic_assigned:
			continue
		var prio := -1.0
		if b.vandalized:
			prio = 500.0 - (b.origin - cell).length()
		elif b.broken:
			prio = 1000.0 - (b.origin - cell).length()
		elif b.condition < INSPECT_BELOW and not b.running:
			prio = 100.0 - b.condition
		if prio > best_prio:
			var acc := world.access_cells(b)
			if acc.is_empty():
				continue
			var p := world.find_path(cell, acc[0])
			if p.is_empty():
				continue
			best = b
			best_prio = prio
			_path = p
	if best == null:
		_wander()
		return
	best.mechanic_assigned = true
	_job_building = best
	_go(_path)


func _wander(radius := 4) -> void:
	# Petite balade aléatoire sur les chemins proches
	var options: Array[Vector2i] = []
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := cell + Vector2i(dx, dy)
			if world.is_walkable(c):
				options.append(c)
	if options.is_empty():
		_think = 2.0
		return
	var p := world.find_path(cell, options.pick_random())
	if p.size() < 2:
		_think = 2.0
		return
	_job_cell = Vector2i(-1, -1)
	_go(p)


func _go(p: PackedVector2Array) -> void:
	_path = p
	_path_idx = 0
	state = State.WALKING


func _start_work() -> void:
	if role == Role.CLEANER:
		if _job_cell.x >= 0 and world.litter_at(cell) > 0:
			state = State.WORKING
			_work_left = CLEAN_TIME
			return
		_release_job()
		state = State.IDLE
		_think = 0.3
	elif role == Role.KEEPER:
		if is_instance_valid(_job_building):
			state = State.WORKING
			_work_left = FEED_TIME
		else:
			state = State.IDLE
	elif role == Role.SECURITY or role == Role.ENTERTAINER:
		# Pause pour surveiller / faire le spectacle
		state = State.WORKING
		_work_left = 6.0 if role == Role.ENTERTAINER else 2.5
	else:
		if is_instance_valid(_job_building):
			state = State.WORKING
			_work_left = REPAIR_TIME if _job_building.broken else REPAIR_TIME * 0.5
		else:
			state = State.IDLE


func _finish_job() -> void:
	if role == Role.CLEANER:
		world.clean(cell)
	elif role == Role.KEEPER:
		if is_instance_valid(_job_building):
			_job_building.fed = 100.0
	elif is_instance_valid(_job_building):
		var was_broken := _job_building.broken
		_job_building.repair()
		if was_broken:
			GameState.notify.emit("%s réparé" % _job_building.data.display_name)
	_release_job()
	state = State.IDLE
	_think = 0.2


func _release_job() -> void:
	if role == Role.CLEANER and _job_cell.x >= 0:
		world.unclaim_litter(_job_cell)
	if is_instance_valid(_job_building):
		if role == Role.KEEPER:
			_job_building.keeper_assigned = false
		else:
			_job_building.mechanic_assigned = false
	_job_building = null
	_job_cell = Vector2i(-1, -1)


func dismiss() -> void:
	_release_job()
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2(0, -_lift))
	if role == Role.ENTERTAINER:
		_draw_mascot()
		return
	var col: Color = {Role.CLEANER: Color("0984e3"), Role.KEEPER: Color("6ab04c"), Role.MECHANIC: Color("d63031"),
		Role.SECURITY: Color("2d3436")}[role]
	if _look.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(get_instance_id())
		_look = PersonArt.random_look(rng, "", col)
		# Tenue d'employé : uniforme de la couleur du métier et casquette assortie
		_look.shirt = col
		_look.pants = col.darkened(0.45)
		_look.skirt = false
		_look.hat = "cap"
		_look.hat_color = col.darkened(0.25) if role != Role.SECURITY else Color("1e272e")
		_look.height = 1.02
	PersonArt.shadow(self, Vector2.ZERO, 3.6)
	PersonArt.draw(self, _look, Vector2.ZERO, _dir, _phase, _moving)
	if state == State.WORKING:
		var t := Time.get_ticks_msec() / 120.0
		draw_line(Vector2(4, -8), Vector2(4 + cos(t) * 5, -8 + sin(t) * 3), Color.WHITE, 1.5)



## Animateur : une grosse mascotte ours qui se dandine
func _draw_mascot() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var bob := absf(sin(t * (8.0 if state == State.WORKING else 4.0))) * 2.0
	draw_circle(Vector2(0, 0), 5.0, Color(0, 0, 0, 0.3))
	var fur := Color("d68a3c")
	draw_circle(Vector2(0, -9 - bob), 6.0, fur)
	draw_circle(Vector2(0, -19 - bob), 5.5, fur)
	draw_circle(Vector2(-4.5, -23.5 - bob), 2.2, fur)
	draw_circle(Vector2(4.5, -23.5 - bob), 2.2, fur)
	draw_circle(Vector2(0, -17.5 - bob), 2.4, Color("f5d6a8"))
	draw_circle(Vector2(-2, -20 - bob), 0.9, Color.BLACK)
	draw_circle(Vector2(2, -20 - bob), 0.9, Color.BLACK)
	draw_circle(Vector2(0, -9 - bob), 3.5, Color("ff7675"))
	if state == State.WORKING:
		# Ballons qui flottent pendant le spectacle
		for i in 3:
			var p := Vector2(-6 + i * 6, -32 - bob - sin(t * 3.0 + i) * 2.0)
			draw_line(Vector2(0, -14 - bob), p, Color(1, 1, 1, 0.6), 1.0)
			draw_circle(p, 2.5, [Color("ff7675"), Color("74b9ff"), Color("feca57")][i])
