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
		_gauge_goal("food", 50, 400),
		_gauge_goal("drink", 50, 400),
		_gauge_goal("comfort", 50, 400),
		_goal("Embaucher un agent d'entretien", 300,
			func() -> bool: return world.staff_count(Staff.Role.CLEANER) >= 1),
		_goal("Atteindre 2 étoiles", 1000,
			func() -> bool: return GameState.stars() >= 2.0),
		_gauge_goal("variety", 50, 1200),
		_goal("Ouvrir une boutique", 600,
			func() -> bool: return _count_category(BuildingData.Category.SHOP) >= 1),
		_goal("Acheter une nouvelle parcelle de terrain", 800,
			func() -> bool: return world.land_bought >= 1),
		_goal("Embaucher un mécanicien", 500,
			func() -> bool: return world.staff_count(Staff.Role.MECHANIC) >= 1),
		_goal("Avoir 40 visiteurs en même temps", 1500,
			func() -> bool: return GameState.visitors_in_park >= 40,
			func() -> String: return "%d/40" % GameState.visitors_in_park),
		_gauge_goal("beauty", 60, 1500),
		_goal("Améliorer un bâtiment au niveau 2", 1000,
			func() -> bool: return world.buildings.any(func(b): return b.level >= 2)),
		_goal("Obtenir 4 de note moyenne sur 30 avis", 2000,
			func() -> bool: return GameState.review_count >= 30 and GameState.review_score() >= 4.0,
			func() -> String: return "%.1f · %d avis" % [GameState.review_score(), GameState.review_count]),
		_goal("Construire une attraction à sensations", 2000,
			func() -> bool: return _count_category(BuildingData.Category.THRILL) >= 1),
		_goal("Réaliser 1 500 $ de bénéfice en une journée", 2500,
			func() -> bool: return GameState.net_yesterday() >= 1500,
			func() -> String: return "hier : %d $" % GameState.net_yesterday()),
		_goal("Atteindre 3 étoiles et demie", 3000,
			func() -> bool: return GameState.stars() >= 3.5),
		_goal("Posséder 10 parcelles de terrain", 4000,
			func() -> bool: return world.owned_chunks.size() >= 10,
			func() -> String: return "%d/10" % world.owned_chunks.size()),
		_goal("Toutes les jauges au-dessus de 60", 5000,
			func() -> bool: return _min_gauge() >= 60.0,
			func() -> String: return "la plus basse : %d" % int(_min_gauge())),
		_goal("Atteindre 50 000 $", 5000,
			func() -> bool: return GameState.money >= 50000,
			func() -> String: return UiTheme.money(GameState.money)),
		_goal("Parc légendaire : 4 étoiles et demie et 150 visiteurs", 25000,
			func() -> bool: return GameState.stars() >= 4.5 and GameState.visitors_in_park >= 150,
			func() -> String: return "%d/150" % GameState.visitors_in_park),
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


func _gauge_goal(key: String, target: int, reward: int) -> Dictionary:
	var label: String = ParkRatings.GAUGES[key].label
	return _goal("Jauge %s à %d" % [label, target], reward,
		func() -> bool: return GameState.rating(key) >= target,
		func() -> String: return "%d/%d" % [int(GameState.rating(key)), target])


func _min_gauge() -> float:
	var m := 100.0
	for k in ParkRatings.GAUGES:
		m = minf(m, GameState.rating(k))
	return m


func _count_category(cat: BuildingData.Category) -> int:
	var n := 0
	for b in world.buildings:
		if b.data.category == cat:
			n += 1
	return n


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
