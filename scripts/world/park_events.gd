class_name ParkEvents
extends Node
## Événements aléatoires : chaque matin, il peut se passer quelque chose dans le parc
## (bonne ou mauvaise surprise). Certains dépendent de l'état du parc : une inspection
## sanitaire récompense un parc propre et sanctionne un parc sale, etc.

const CHANCE := 0.3 ## probabilité d'un événement chaque jour (à partir du jour 3)

var world: IsoWorld
var hud: Hud


func setup(w: IsoWorld, h: Hud) -> void:
	world = w
	hud = h
	GameState.day_passed.connect(_on_day)


func _on_day(day: int) -> void:
	GameState.event_traffic = 1.0
	if day < 3 or randf() > CHANCE or Objectives.mission_over:
		return
	var pool := _available()
	if pool.is_empty():
		return
	# Tirage pondéré
	var total := 0.0
	for e in pool:
		total += e.w
	var r := randf() * total
	for e in pool:
		r -= e.w
		if r <= 0.0:
			e.run.call()
			return


func _available() -> Array:
	var list := [
		{"w": 3.0, "run": _influencer}, {"w": 3.0, "run": _school_bus}, {"w": 2.0, "run": _festival},
		{"w": 2.0, "run": _inspection}, {"w": 2.0, "run": _critic}, {"w": 1.5, "run": _grant},
		{"w": 2.0, "run": _storm}, {"w": 1.0, "run": _heatwave_promo},
	]
	if world.animal_count() > 0:
		list.append({"w": 2.0, "run": _sick_animal})
		list.append({"w": 1.5, "run": _baby_animal})
	return list


func _show(title: String, text: String, good: bool) -> void:
	Sfx.play("unlock" if good else "error")
	hud.show_dialog(title, text)


func _influencer() -> void:
	GameState.popularity = minf(100.0, GameState.popularity + 6.0)
	GameState.event_traffic = 1.4
	_show("Une influenceuse au parc !", "Une star des réseaux sociaux filme sa visite. Popularité +6 et beaucoup plus de monde aujourd'hui.", true)


func _school_bus() -> void:
	var n := 12 + randi() % 10
	for i in n:
		world.spawn_visitor(true)
	_show("Sortie scolaire", "Un car de %d écoliers arrive à l'entrée. Les attractions familiales et les stands de bonbons vont tourner !" % n, true)


func _festival() -> void:
	GameState.event_traffic = 1.6
	_show("Festival en ville", "Un festival attire les foules dans la région : affluence +60 % aujourd'hui. Préparez les stands !", true)


func _inspection() -> void:
	var clean := GameState.rating("clean")
	if clean >= 60.0:
		GameState.popularity = minf(100.0, GameState.popularity + 4.0)
		_show("Inspection sanitaire", "L'inspecteur repart enchanté : propreté %d. Popularité +4." % int(clean), true)
	else:
		var fine := 400 + int(world.buildings.size() * 10)
		GameState.charge(fine, "entretien")
		GameState.popularity = maxf(0.0, GameState.popularity - 5.0)
		_show("Inspection sanitaire", "Le parc est sale (propreté %d) : amende de %s et popularité −5. Embauchez des agents d'entretien !" % [int(clean), UiTheme.money(fine)], false)


func _critic() -> void:
	var food := GameState.rating("food")
	if food >= 65.0:
		GameState.popularity = minf(100.0, GameState.popularity + 5.0)
		for i in 3:
			GameState.add_review({"name": "Critique culinaire", "stars": 5, "text": "Une restauration étonnante pour un parc : je recommande !", "profile": "touriste", "day": GameState.day})
		_show("Critique gastronomique", "Un critique a goûté vos stands et a adoré. Popularité +5 et 3 avis 5 étoiles.", true)
	else:
		GameState.popularity = maxf(0.0, GameState.popularity - 4.0)
		GameState.add_review({"name": "Critique culinaire", "stars": 2, "text": "Trop peu de choix et des files interminables pour manger.", "profile": "touriste", "day": GameState.day})
		_show("Critique gastronomique", "Un critique a trouvé l'offre de restauration insuffisante. Popularité −4.", false)


func _grant() -> void:
	var value := 0
	for b in world.buildings:
		value += b.total_invested()
	var amount := 800 + int(value * 0.04)
	GameState.earn(amount, "reventes")
	_show("Subvention de la mairie", "La mairie soutient votre parc qui fait vivre la région : %s offerts !" % UiTheme.money(amount), true)


func _storm() -> void:
	GameState.weather = "pluie"
	GameState.event_traffic = 0.7
	var rides: Array = []
	for b in world.buildings:
		if b.can_break() and not b.broken:
			rides.append(b)
	rides.shuffle()
	var n := mini(2, rides.size())
	for i in n:
		rides[i].condition = 0.0
		rides[i]._break_down()
	_show("Orage !", "Un orage éclate : moins de visiteurs aujourd'hui et %d attraction(s) en panne. Les mécaniciens sont attendus." % n, false)


func _heatwave_promo() -> void:
	GameState.weather = "canicule"
	_show("Coup de chaleur", "Il fait très chaud aujourd'hui : les visiteurs vont avoir très soif. Les stands de boissons vont faire le plein !", true)


func _sick_animal() -> void:
	var pens: Array = []
	for b in world.buildings:
		if b.data.is_enclosure() and not b.animals.is_empty():
			pens.append(b)
	var b: Building = pens[randi() % pens.size()]
	var cost := 200 + b.animals.size() * 40
	GameState.charge(cost, "animaux")
	b.welfare = maxf(0.0, b.welfare - 25.0)
	_show("Visite du vétérinaire", "Un animal de l'enclos « %s » est tombé malade : soins à %s. Le bien-être de l'enclos baisse un moment." % [b.data.display_name, UiTheme.money(cost)], false)


func _baby_animal() -> void:
	var pens: Array = []
	for b in world.buildings:
		if b.data.is_enclosure() and b.welfare >= 80.0 and b.space_used() < b.space_total():
			for id in b.animals:
				if b.animal_count(id) >= 2:
					pens.append([b, id])
					break
	if pens.is_empty():
		return
	var pick: Array = pens[randi() % pens.size()]
	var b: Building = pick[0]
	b.animals.append(pick[1])
	b.queue_redraw()
	world.buildings_changed.emit()
	GameState.popularity = minf(100.0, GameState.popularity + 3.0)
	_show("Une naissance au zoo !", "Les animaux sont si bien traités qu'un bébé %s est né ! Le public accourt : popularité +3." % Animals.info(pick[1]).name.to_lower(), true)
