extends Node
## État global de la partie : argent, popularité, temps, finances, avis des visiteurs.
## Autoload accessible partout via `GameState`.

signal money_changed(value: int)
signal stats_changed
signal day_passed(day: int)
signal notify(text: String)

const START_MONEY := 6000
const DAY_LENGTH := 60.0 ## secondes de jeu par journée
const MIN_FEE := 0
const MAX_FEE := 50

## Catégories de finances (clé -> libellé)
const INCOME_LABELS := {
	"entrees": "Entrées du parc",
	"attractions": "Tickets d'attractions",
	"boutiques": "Boutiques",
	"objectifs": "Récompenses",
	"reventes": "Reventes",
	"hors_ligne": "Gains hors-ligne",
}
const EXPENSE_LABELS := {
	"construction": "Construction",
	"entretien": "Entretien",
	"salaires": "Salaires",
	"reparations": "Réparations",
}
## Plaintes des visiteurs (clé -> libellé)
const COMPLAINT_LABELS := {
	"faim": "J'ai faim",
	"soif": "J'ai soif",
	"toilettes": "Il me faut des toilettes",
	"fatigue": "Je suis fatigué, pas de banc",
	"sale": "Le parc est sale",
	"cher": "C'est trop cher",
	"file": "Les files sont trop longues",
	"ennui": "Il n'y a rien à faire",
	"panne": "Mon attraction est en panne",
	"entree": "L'entrée est trop chère",
}

var money: int = START_MONEY
var popularity: float = 25.0 ## 0..100, pilote le flux de visiteurs
var entry_fee: int = 8
var day: int = 1
var speed: float = 1.0

var visitors_in_park: int = 0
var visitors_total: int = 0
## Moyenne glissante du bonheur des visiteurs qui repartent (0..100)
var avg_happiness: float = 50.0

## Scores fournis par le monde
var ride_score: float = 0.0
var decor_score: float = 0.0
var cleanliness: float = 100.0 ## 0..100

var income_today: Dictionary = {}
var expense_today: Dictionary = {}
var income_yesterday: Dictionary = {}
var expense_yesterday: Dictionary = {}
var complaints: Dictionary = {} ## clé -> nombre (jour en cours + veille, décroissant)

var _day_timer: float = 0.0

## Champs persistés dans la sauvegarde.
const SAVED_FIELDS := [
	"money", "popularity", "entry_fee", "day", "visitors_total", "avg_happiness",
	"income_today", "expense_today", "income_yesterday", "expense_yesterday",
	"complaints", "_day_timer",
]


func reset() -> void:
	money = START_MONEY
	popularity = 25.0
	entry_fee = 8
	day = 1
	visitors_in_park = 0
	visitors_total = 0
	avg_happiness = 50.0
	ride_score = 0.0
	decor_score = 0.0
	cleanliness = 100.0
	income_today = {}
	expense_today = {}
	income_yesterday = {}
	expense_yesterday = {}
	complaints = {}
	_day_timer = 0.0
	set_speed(1.0)


func to_dict() -> Dictionary:
	var d := {}
	for f in SAVED_FIELDS:
		d[f] = get(f)
	return d


func from_dict(d: Dictionary) -> void:
	for f in SAVED_FIELDS:
		if not d.has(f):
			continue
		var cur = get(f)
		match typeof(cur):
			TYPE_INT:
				set(f, int(d[f]))
			TYPE_FLOAT:
				set(f, float(d[f]))
			TYPE_DICTIONARY:
				# Ancien format (v1) : simples entiers -> ignorés
				if typeof(d[f]) == TYPE_DICTIONARY:
					var dict := {}
					for k in d[f]:
						dict[k] = int(d[f][k])
					set(f, dict)
	money_changed.emit(money)
	stats_changed.emit()


func _process(delta: float) -> void:
	_day_timer += delta
	if _day_timer >= DAY_LENGTH:
		_day_timer -= DAY_LENGTH
		_end_day()

	# La popularité tend doucement vers une cible calculée.
	popularity = move_toward(popularity, popularity_target(), delta * 0.6)
	stats_changed.emit()


func popularity_target() -> float:
	var t := 0.45 * avg_happiness \
		+ 0.30 * minf(100.0, ride_score) \
		+ 0.10 * minf(100.0, decor_score) \
		+ 0.15 * cleanliness
	# Un prix d'entrée trop élevé abîme la réputation.
	t -= maxf(0.0, entry_fee - 15) * 1.2
	return clampf(t, 0.0, 100.0)


func day_progress() -> float:
	return _day_timer / DAY_LENGTH


func can_afford(amount: int) -> bool:
	return money >= amount


func spend(amount: int, category := "construction") -> bool:
	if amount > money:
		notify.emit("Pas assez d'argent !")
		return false
	_add_expense(amount, category)
	return true


## Dépense forcée (entretien, salaires...) : peut passer en négatif.
func charge(amount: int, category: String) -> void:
	_add_expense(amount, category)


func earn(amount: int, category: String) -> void:
	if amount <= 0:
		return
	money += amount
	income_today[category] = income_today.get(category, 0) + amount
	money_changed.emit(money)


func _add_expense(amount: int, category: String) -> void:
	money -= amount
	expense_today[category] = expense_today.get(category, 0) + amount
	money_changed.emit(money)


static func total(d: Dictionary) -> int:
	var s := 0
	for k in d:
		s += int(d[k])
	return s


func net_yesterday() -> int:
	return total(income_yesterday) - total(expense_yesterday)


func complain(key: String) -> void:
	complaints[key] = complaints.get(key, 0) + 1


## Les n plaintes les plus fréquentes : [[clé, nombre], ...]
func top_complaints(n: int) -> Array:
	var arr := []
	for k in complaints:
		if complaints[k] > 0:
			arr.append([k, complaints[k]])
	arr.sort_custom(func(a, b): return a[1] > b[1])
	return arr.slice(0, n)


func set_speed(value: float) -> void:
	speed = value
	Engine.time_scale = value


func change_fee(delta_fee: int) -> void:
	entry_fee = clampi(entry_fee + delta_fee, MIN_FEE, MAX_FEE)
	stats_changed.emit()


func visitor_entered() -> void:
	visitors_in_park += 1
	visitors_total += 1


func visitor_left(happiness: float) -> void:
	visitors_in_park = maxi(0, visitors_in_park - 1)
	avg_happiness = lerpf(avg_happiness, happiness, 0.15)


func _end_day() -> void:
	income_yesterday = income_today
	expense_yesterday = expense_today
	income_today = {}
	expense_today = {}
	# Les plaintes s'estompent : on garde la moitié de l'historique
	for k in complaints.keys():
		complaints[k] = int(complaints[k] / 2)
	day += 1
	day_passed.emit(day)
	var net := net_yesterday()
	notify.emit("Jour %d — bilan d'hier : %s%d $" % [day, "+" if net >= 0 else "", net])
