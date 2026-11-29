extends Node
## État global de la partie : argent, popularité, temps, statistiques.
## Autoload accessible partout via `GameState`.

signal money_changed(value: int)
signal stats_changed
signal day_passed(day: int)
signal notify(text: String)

const START_MONEY := 6000
const DAY_LENGTH := 60.0 ## secondes de jeu par journée
const MIN_FEE := 0
const MAX_FEE := 50

var money: int = START_MONEY
var popularity: float = 25.0 ## 0..100, pilote le flux de visiteurs
var entry_fee: int = 8
var day: int = 1
var speed: float = 1.0

var visitors_in_park: int = 0
var visitors_total: int = 0
## Moyenne glissante du bonheur des visiteurs qui repartent (0..100)
var avg_happiness: float = 50.0

## Scores fournis par le monde à chaque changement de bâtiments
var ride_score: float = 0.0
var decor_score: float = 0.0

var income_today: int = 0
var expense_today: int = 0
var income_yesterday: int = 0
var expense_yesterday: int = 0

var _day_timer: float = 0.0


func _process(delta: float) -> void:
	_day_timer += delta
	if _day_timer >= DAY_LENGTH:
		_day_timer -= DAY_LENGTH
		_end_day()

	# La popularité tend doucement vers une cible calculée.
	popularity = move_toward(popularity, popularity_target(), delta * 0.6)
	stats_changed.emit()


func popularity_target() -> float:
	var t := 0.5 * avg_happiness \
		+ 0.35 * minf(100.0, ride_score) \
		+ 0.15 * minf(100.0, decor_score)
	# Un prix d'entrée trop élevé abîme la réputation.
	t -= maxf(0.0, entry_fee - 15) * 1.2
	return clampf(t, 0.0, 100.0)


func day_progress() -> float:
	return _day_timer / DAY_LENGTH


func can_afford(amount: int) -> bool:
	return money >= amount


func spend(amount: int) -> bool:
	if amount > money:
		notify.emit("Pas assez d'argent !")
		return false
	money -= amount
	expense_today += amount
	money_changed.emit(money)
	return true


## Dépense forcée (entretien...) : peut passer en négatif.
func charge(amount: int) -> void:
	money -= amount
	expense_today += amount
	money_changed.emit(money)


func earn(amount: int) -> void:
	if amount <= 0:
		return
	money += amount
	income_today += amount
	money_changed.emit(money)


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
	income_today = 0
	expense_today = 0
	day += 1
	day_passed.emit(day)
	var net := income_yesterday - expense_yesterday
	notify.emit("Jour %d — bilan d'hier : %s%d $" % [day, "+" if net >= 0 else "", net])
