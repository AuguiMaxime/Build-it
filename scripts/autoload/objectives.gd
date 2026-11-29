extends Node
## Campagne d'objectifs : guide le joueur, donne des récompenses et une victoire.
## Autoload accessible via `Objectives`. Le monde est fourni par main.gd.

signal objective_completed(index: int, reward: int)
signal campaign_won

var world: IsoWorld
var index: int = 0
var won := false

## Chaque objectif : texte, récompense, condition (Callable -> bool),
## progression optionnelle (Callable -> String).
var _goals: Array[Dictionary] = []
var _check_timer := 0.0


func _ready() -> void:
	_goals = [
		_goal("Construire une première attraction", 500,
			func() -> bool: return _count_kind(BuildingData.Kind.RIDE) >= 1),
		_goal("Accueillir 20 visiteurs", 500,
			func() -> bool: return GameState.visitors_total >= 20,
			func() -> String: return "%d/20" % GameState.visitors_total),
		_goal("Ouvrir un stand de nourriture et un de boissons", 400,
			func() -> bool: return _has_relief("hunger_relief") and _has_relief("thirst_relief")),
		_goal("Installer des toilettes et une poubelle", 400,
			func() -> bool: return _count_id(&"toilets") >= 1 and _count_id(&"bin") >= 1),
		_goal("Embaucher un agent d'entretien", 300,
			func() -> bool: return world.staff_count(Staff.Role.CLEANER) >= 1),
		_goal("Atteindre 40 de popularité", 1000,
			func() -> bool: return GameState.popularity >= 40.0,
			func() -> String: return "%d/40" % int(GameState.popularity)),
		_goal("Avoir 3 attractions différentes", 1200,
			func() -> bool: return _distinct_rides() >= 3,
			func() -> String: return "%d/3" % _distinct_rides()),
		_goal("Embaucher un mécanicien", 500,
			func() -> bool: return world.staff_count(Staff.Role.MECHANIC) >= 1),
		_goal("Avoir 40 visiteurs en même temps", 1500,
			func() -> bool: return GameState.visitors_in_park >= 40,
			func() -> String: return "%d/40" % GameState.visitors_in_park),
		_goal("Construire la grande roue", 2000,
			func() -> bool: return _count_id(&"ferris_wheel") >= 1),
		_goal("Réaliser 1 500 $ de bénéfice en une journée", 2500,
			func() -> bool: return GameState.net_yesterday() >= 1500,
			func() -> String: return "hier : %d $" % GameState.net_yesterday()),
		_goal("Atteindre 20 000 $", 3000,
			func() -> bool: return GameState.money >= 20000,
			func() -> String: return "%d/20 000 $" % GameState.money),
		_goal("Atteindre 70 de popularité", 5000,
			func() -> bool: return GameState.popularity >= 70.0,
			func() -> String: return "%d/70" % int(GameState.popularity)),
		_goal("Construire les montagnes russes", 5000,
			func() -> bool: return _count_id(&"coaster") >= 1),
		_goal("Parc légendaire : 120 visiteurs et 85 de popularité", 20000,
			func() -> bool: return GameState.visitors_in_park >= 120 and GameState.popularity >= 85.0,
			func() -> String: return "%d/120 · pop %d/85" % [GameState.visitors_in_park, int(GameState.popularity)]),
	]


func reset() -> void:
	index = 0
	won = false


func count() -> int:
	return _goals.size()


func current() -> Dictionary:
	return _goals[index] if index < _goals.size() else {}


func current_text() -> String:
	if won or index >= _goals.size():
		return "Parc légendaire ! Jeu libre."
	var g := _goals[index]
	var txt := "Objectif %d/%d : %s" % [index + 1, _goals.size(), g.text]
	if g.progress.is_valid():
		txt += " (%s)" % g.progress.call()
	return txt + " — +%d $" % g.reward


func _process(delta: float) -> void:
	if world == null or won or not is_instance_valid(world):
		return
	_check_timer -= delta
	if _check_timer > 0.0:
		return
	_check_timer = 0.5
	if index < _goals.size() and _goals[index].check.call():
		var reward: int = _goals[index].reward
		GameState.earn(reward, "objectifs")
		objective_completed.emit(index, reward)
		index += 1
		if index >= _goals.size():
			won = true
			campaign_won.emit()


func _goal(text: String, reward: int, check: Callable, progress := Callable()) -> Dictionary:
	return {"text": text, "reward": reward, "check": check, "progress": progress}


func _count_kind(kind: BuildingData.Kind) -> int:
	var n := 0
	for b in world.buildings:
		if b.data.kind == kind:
			n += 1
	return n


func _count_id(id: StringName) -> int:
	var n := 0
	for b in world.buildings:
		if b.data.id == id:
			n += 1
	return n


func _has_relief(field: String) -> bool:
	for b in world.buildings:
		if b.data.kind == BuildingData.Kind.SHOP and b.data.get(field) > 0.0:
			return true
	return false


func _distinct_rides() -> int:
	var ids := {}
	for b in world.buildings:
		if b.data.kind == BuildingData.Kind.RIDE:
			ids[b.data.id] = true
	return ids.size()
