extends Node
## État global de la partie : argent, popularité, temps, finances, avis des visiteurs.
## Autoload accessible partout via `GameState`.

signal money_changed(value: int)
signal stats_changed
signal day_passed(day: int)
signal notify(text: String)
signal review_added(review: Dictionary)

const START_MONEY := 6000
## Faillite : la partie est perdue après autant de jours de suite dans le rouge
const BANKRUPT_DAYS := 5
const DAY_LENGTH := 60.0 ## secondes de jeu par journée
const MIN_FEE := 0
const MAX_FEE := Economy.MAX_FEE

## Catégories de finances (clé -> libellé)
const INCOME_LABELS := {
	"entrees": "Entrées du parc",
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
	"ameliorations": "Améliorations",
	"terrain": "Terrains",
	"animaux": "Animaux et nourriture",
	"marketing": "Marketing",
	"emprunt": "Remboursement d'emprunt",
	"recherche": "Recherche",
}

## Campagnes de marketing : prix, durée (jours), affluence en plus, popularité visée en plus
const MARKETING := {
	"affiches": {"label": "Affiches en ville", "icon": "\ue8d2", "cost": 600, "days": 5, "traffic": 0.15, "pop": 2.0,
		"desc": "Des affiches dans les villes voisines."},
	"radio": {"label": "Spots radio", "icon": "\ue03e", "cost": 1800, "days": 5, "traffic": 0.3, "pop": 4.0,
		"desc": "Une semaine de pubs sur les radios locales."},
	"reseaux": {"label": "Réseaux sociaux", "icon": "\ue80d", "cost": 3500, "days": 7, "traffic": 0.4, "pop": 6.0,
		"desc": "Des vidéos sponsorisées qui font le buzz."},
	"tele": {"label": "Pub à la télé", "icon": "\ue333", "cost": 9000, "days": 7, "traffic": 0.7, "pop": 10.0,
		"desc": "Votre parc au journal de 20 h : succès garanti."},
	"gratuit": {"label": "Entrée gratuite", "icon": "\ue54e", "cost": 0, "days": 3, "traffic": 0.9, "pop": 5.0,
		"desc": "3 jours d'entrée offerte : foule assurée, mais pas de recettes d'entrée."},
}
## Recherche : budget quotidien par niveau, et ce sur quoi elle porte
const RESEARCH_BUDGETS := [0, 150, 400, 900]
const RESEARCH_FOCUS := {
	"attractions": {"label": "Attractions", "cats": [BuildingData.Category.FAMILY, BuildingData.Category.THRILL]},
	"commerces": {"label": "Commerces", "cats": [BuildingData.Category.FOOD, BuildingData.Category.DRINK, BuildingData.Category.SHOP, BuildingData.Category.SERVICE]},
	"zoo": {"label": "Zoo", "cats": [BuildingData.Category.ZOO]},
	"decor": {"label": "Décor", "cats": [BuildingData.Category.DECOR]},
}
signal research_discovered(name: String)

## Emprunt : on rembourse 115 % sur 30 jours
const LOAN_RATE := 1.15
const LOAN_DAYS := 30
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
	"animaux": "Les animaux ont l'air malheureux",
	"pluie": "Il pleut, rien n'est couvert",
	"entree": "L'entrée est trop chère",
	"rien_achete": "Rien d'intéressant à acheter",
	"malade": "J'ai été malade dans un manège",
	"intense": "Les attractions sont trop intenses",
	"gentillet": "Les attractions sont trop gentillettes",
	"vandalisme": "Des bancs et poubelles sont cassés",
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
## Bac à sable : l'argent ne manque jamais (remis à niveau chaque jour)
var unlimited := false
const UNLIMITED_MONEY := 9_999_999
## Prix annuels reçus : [{day, key}]
var awards: Array = []

## Jauges du parc, recalculées par le monde (voir ParkRatings)
var ratings: Dictionary = {}
var advice: Array = []
var ride_appeal: float = 0.0
var cleanliness: float = 100.0 ## 0..100

## Gestion automatique (pour un parc qui tourne tout seul)
var auto_hire := true ## embauche le personnel nécessaire
var auto_repair := true ## répare les pannes si aucun mécanicien n'est dispo

var income_today: Dictionary = {}
var expense_today: Dictionary = {}
var income_yesterday: Dictionary = {}
var expense_yesterday: Dictionary = {}
var complaints: Dictionary = {} ## clé -> nombre (jour en cours + veille, décroissant)

## Avis des visiteurs, façon Google : les plus récents d'abord
const MAX_REVIEWS := 40
var reviews: Array = []
var review_count: int = 0
var review_sum: int = 0
## Moyenne glissante des notes récentes (réagit aux changements du parc)
var review_recent: float = 0.0

var _day_timer: float = 0.0
## Jours consécutifs terminés avec une caisse négative
var days_in_red: int = 0
## Historique jour par jour (60 derniers) : {day, income, costs, profit, money, visitors, pop}
var history: Array = []
var _visitors_at_dawn: int = 0
## Campagnes en cours : [{id, days}]
var campaigns: Array = []
## Emprunt : reste à rembourser et mensualité quotidienne
var loan: int = 0
var loan_daily: int = 0
var research_level: int = 0
var research_points: int = 0
var research_focus: String = "attractions"
var research_count: int = 0
signal bankrupt
## false dans le menu : le temps ne s'écoule pas
var active := false

## Bonus / malus de la mission en cours (voir Campaigns.modifier_lines)
var mods: Dictionary = {}

## Calendrier : jour de la semaine du jour 1 (0 = lundi)
const WEEKDAYS := ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]
## Affluence selon le jour de la semaine
const WEEKDAY_TRAFFIC := [0.8, 0.85, 1.1, 0.9, 1.0, 1.45, 1.35]
var start_weekday: int = 0

## Météo du jour
const WEATHER := {
	"soleil": {"label": "Soleil", "icon": "\ue430", "color": Color("feca57"), "visitors": 1.15, "thirst": 1.1},
	"nuages": {"label": "Nuageux", "icon": "\ue2bd", "color": Color("c8d6e5"), "visitors": 1.0, "thirst": 1.0},
	"pluie": {"label": "Pluie", "icon": "\uf1ad", "color": Color("74b9ff"), "visitors": 0.6, "thirst": 0.7},
	"canicule": {"label": "Canicule", "icon": "\ue80e", "color": Color("ff7f50"), "visitors": 0.85, "thirst": 1.8},
	"neige": {"label": "Neige", "icon": "\ueb3b", "color": Color("dff9fb"), "visitors": 0.7, "thirst": 0.6},
}
var weather: String = "soleil"
## Affluence liée à un événement du jour (festival, influenceuse...)
var event_traffic: float = 1.0

## Champs persistés dans la sauvegarde.
const SAVED_FIELDS := [
	"money", "popularity", "entry_fee", "day", "visitors_total", "avg_happiness",
	"income_today", "expense_today", "income_yesterday", "expense_yesterday",
	"complaints", "_day_timer", "auto_hire", "auto_repair", "reviews", "review_count", "review_sum", "review_recent",
	"weather", "start_weekday", "days_in_red", "history", "_visitors_at_dawn", "campaigns", "loan", "loan_daily", "research_level", "research_points", "research_focus", "research_count", "awards",
]


func reset() -> void:
	money = START_MONEY
	popularity = 25.0
	entry_fee = 8
	day = 1
	visitors_in_park = 0
	visitors_total = 0
	avg_happiness = 50.0
	awards = []
	unlimited = false
	ratings = {}
	advice = []
	ride_appeal = 0.0
	cleanliness = 100.0
	auto_hire = true
	auto_repair = true
	income_today = {}
	expense_today = {}
	income_yesterday = {}
	expense_yesterday = {}
	complaints = {}
	reviews = []
	review_count = 0
	review_sum = 0
	review_recent = 0.0
	_day_timer = 0.0
	mods = {}
	history = []
	_visitors_at_dawn = 0
	campaigns = []
	loan = 0
	loan_daily = 0
	research_level = 0
	research_points = 0
	research_focus = "attractions"
	research_count = 0
	event_traffic = 1.0
	days_in_red = 0
	start_weekday = 0
	weather = "soleil"
	set_speed(1.0)


## Prépare une nouvelle partie de mission (après reset)
func apply_mission(m: Dictionary) -> void:
	mods = m.get("mods", {})
	money = int(m.get("money", START_MONEY))
	popularity = float(mods.get("start_pop", 25.0))
	start_weekday = int(mods.get("start_weekday", 0))
	weather = "soleil"
	money_changed.emit(money)


func mod(key: String, default: Variant) -> Variant:
	return mods.get(key, default)


func weekday() -> int:
	return (day - 1 + start_weekday) % 7


func weekday_name(short := false) -> String:
	var n: String = WEEKDAYS[weekday()]
	n = TranslationServer.translate(n)
	return n.substr(0, 3) + "." if short else n


func is_weekend() -> bool:
	return weekday() >= 5


func weather_info() -> Dictionary:
	return WEATHER.get(weather, WEATHER.soleil)


## Multiplicateur d'affluence : jour de la semaine, météo, bonus de mission.
func traffic_factor() -> float:
	var f: float = WEEKDAY_TRAFFIC[weekday()] * weather_info().visitors * float(mod("visitors", 1.0)) * event_traffic
	f *= 1.0 + campaign_traffic()
	if is_weekend():
		f *= float(mod("weekend", 1.0))
	return f


func thirst_factor() -> float:
	return weather_info().thirst * float(mod("thirst", 1.0))


func _roll_weather() -> void:
	var table: Dictionary = Campaigns.CLIMATES.get(String(mod("climate", "tempere")), Campaigns.CLIMATES.tempere)
	var total_w := 0
	for k in table:
		total_w += int(table[k])
	var r := randi() % maxi(1, total_w)
	for k in table:
		r -= int(table[k])
		if r < 0:
			weather = k
			return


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
			TYPE_BOOL:
				set(f, bool(d[f]))
			TYPE_STRING:
				set(f, str(d[f]))
			TYPE_ARRAY:
				if typeof(d[f]) == TYPE_ARRAY:
					set(f, d[f])
	money_changed.emit(money)
	stats_changed.emit()


func _process(delta: float) -> void:
	if not active:
		return
	_day_timer += delta
	if _day_timer >= DAY_LENGTH:
		_day_timer -= DAY_LENGTH
		_end_day()

	# La popularité tend doucement vers une cible calculée.
	popularity = move_toward(popularity, popularity_target(), delta * 0.6)
	stats_changed.emit()


func popularity_target() -> float:
	var t := ParkRatings.popularity_from(ratings) + campaign_pop()
	# Un prix d'entrée au-dessus du "juste prix" abîme la réputation.
	t -= maxf(0.0, entry_fee - fair_entry_fee()) * 1.5
	return clampf(t, 0.0, 100.0)


func fair_entry_fee() -> int:
	return ParkRatings.fair_entry_fee(ratings)


func rating(key: String) -> float:
	return ratings.get(key, 0.0)


## Note du parc en étoiles (0..5, par demi-étoiles)
func stars() -> float:
	return round(popularity / 10.0) / 2.0


func day_progress() -> float:
	return _day_timer / DAY_LENGTH


func can_afford(amount: int) -> bool:
	return unlimited or money >= amount


func spend(amount: int, category := "construction") -> bool:
	if amount > money and not unlimited:
		notify.emit("Pas assez d'argent !")
		Sfx.play("error", -4.0, 0.3)
		return false
	_add_expense(amount, category)
	return true


## Dépense automatique (entretien, salaires, nourriture...) : toujours payée,
## la caisse peut passer dans le rouge. On ne peut alors plus rien acheter, et
## après BANKRUPT_DAYS jours de suite dans le rouge, c'est la faillite.
func charge(amount: int, category: String) -> void:
	if amount <= 0:
		return
	var was_positive := money >= 0
	_add_expense(amount, category)
	if was_positive and money < 0:
		notify.emit("Caisse dans le rouge ! Réduisez les coûts ou revendez des bâtiments.")


func _earn_sound(amount: int) -> void:
	if amount >= 5:
		Sfx.play("cash", -16.0, 0.5, 0.08)


func earn(amount: int, category: String) -> void:
	if amount <= 0:
		return
	money += amount
	income_today[category] = income_today.get(category, 0) + amount
	money_changed.emit(money)
	if category == "boutiques" and active:
		_earn_sound(amount)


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


## Bénéfice d'exploitation d'hier : recettes (hors reventes) moins les coûts
## courants (entretien, salaires, animaux), sans compter les constructions.
func operating_yesterday() -> int:
	var inc := total(income_yesterday) - int(income_yesterday.get("reventes", 0))
	var run := 0
	for k in ["entretien", "salaires", "animaux"]:
		run += int(expense_yesterday.get(k, 0))
	return inc - run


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


func add_review(r: Dictionary) -> void:
	reviews.push_front(r)
	if reviews.size() > MAX_REVIEWS:
		reviews.resize(MAX_REVIEWS)
	review_count += 1
	review_sum += int(r.stars)
	review_recent = float(r.stars) if review_count == 1 else lerpf(review_recent, float(r.stars), 0.08)
	review_added.emit(r)


## Note moyenne affichée (récente, sur 5)
func review_score() -> float:
	return review_recent


## Répartition des notes parmi les avis gardés : [nb 1★, ..., nb 5★]
func review_distribution() -> Array:
	var dist := [0, 0, 0, 0, 0]
	for r in reviews:
		dist[clampi(int(r.stars), 1, 5) - 1] += 1
	return dist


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
	# Historique de la journée qui se termine
	var inc := total(income_today) - int(income_today.get("reventes", 0))
	var run := 0
	for k in ["entretien", "salaires", "animaux", "emprunt", "marketing", "recherche"]:
		run += int(expense_today.get(k, 0))
	history.append({"day": day, "income": inc, "costs": run, "profit": inc - run, "money": money,
		"visitors": visitors_total - _visitors_at_dawn, "pop": int(popularity)})
	if history.size() > 60:
		history.pop_front()
	_visitors_at_dawn = visitors_total
	# Campagnes : un jour de moins
	for c in campaigns:
		c.days = int(c.days) - 1
	campaigns = campaigns.filter(func(c): return int(c.days) > 0)
	income_yesterday = income_today
	expense_yesterday = expense_today
	income_today = {}
	expense_today = {}
	# Les plaintes s'estompent : on garde la moitié de l'historique
	for k in complaints.keys():
		complaints[k] = int(complaints[k] / 2)
	day += 1
	_roll_weather()
	day_passed.emit(day)
	_pay_loan()
	_do_research()
	if unlimited:
		money = maxi(money, UNLIMITED_MONEY)
		days_in_red = 0
		return
	# Les dépenses du jour (entretien, salaires...) viennent d'être payées
	if money < 0:
		days_in_red += 1
		if days_in_red >= BANKRUPT_DAYS:
			bankrupt.emit()
			return
		notify.emit("Caisse dans le rouge : faillite dans %d jour(s) si ça continue !" % (BANKRUPT_DAYS - days_in_red))
		return
	days_in_red = 0
	var net := net_yesterday()
	var info := weather_info()
	notify.emit("%s, jour %d (%s) — bilan d'hier : %s%d $" % [weekday_name(), day, info.label.to_lower(), "+" if net >= 0 else "", net])



# --- Marketing -------------------------------------------------------------------------

func campaign_active(id: String) -> int:
	for c in campaigns:
		if c.id == id:
			return int(c.days)
	return 0


func campaign_traffic() -> float:
	var t := 0.0
	for c in campaigns:
		t += float(MARKETING[c.id].traffic)
	return t


func campaign_pop() -> float:
	var p := 0.0
	for c in campaigns:
		p += float(MARKETING[c.id].pop)
	return p


func start_campaign(id: String) -> bool:
	if campaign_active(id) > 0:
		notify.emit("Cette campagne est déjà en cours")
		return false
	var m: Dictionary = MARKETING[id]
	if int(m.cost) > 0 and not spend(int(m.cost), "marketing"):
		return false
	campaigns.append({"id": id, "days": int(m.days)})
	notify.emit("Campagne lancée : %s (%d jours)" % [m.label, int(m.days)])
	stats_changed.emit()
	return true


## Prix d'entrée réellement payé (0 pendant une campagne « entrée gratuite »)
func effective_entry_fee() -> int:
	return 0 if campaign_active("gratuit") > 0 else entry_fee


# --- Emprunt ----------------------------------------------------------------------------

## Montant empruntable : selon la valeur du parc, moins ce qu'on doit déjà
func max_loan(park_value: int) -> int:
	var cap := 10000 + int(park_value * 0.5)
	return maxi(0, int((cap - loan / LOAN_RATE) / 1000.0) * 1000)


func take_loan(amount: int, park_value: int) -> bool:
	if amount <= 0 or amount > max_loan(park_value):
		notify.emit("La banque refuse : parc pas assez solide pour ce montant")
		return false
	money += amount
	money_changed.emit(money)
	loan += int(amount * LOAN_RATE)
	loan_daily = int(ceil(loan / float(LOAN_DAYS)))
	notify.emit("Emprunt accordé : +%s, à rembourser %s par jour" % [UiTheme.money(amount), UiTheme.money(loan_daily)])
	stats_changed.emit()
	return true


## Rembourse tout ce qui reste d'un coup
func repay_loan() -> bool:
	if loan <= 0:
		return false
	if not spend(loan, "emprunt"):
		return false
	loan = 0
	loan_daily = 0
	notify.emit("Emprunt remboursé !")
	stats_changed.emit()
	return true


func _pay_loan() -> void:
	if loan <= 0:
		return
	var pay := mini(loan_daily, loan)
	charge(pay, "emprunt")
	loan -= pay
	if loan <= 0:
		loan = 0
		loan_daily = 0
		notify.emit("Dernière échéance payée : emprunt terminé")



# --- Recherche ---------------------------------------------------------------------------

func research_cost() -> int:
	return 1500 + 700 * research_count


## Ce qui reste à découvrir pour le domaine choisi : ids de bâtiments ou "animal_<id>"
func research_candidates(focus: String) -> Array:
	var out := []
	var cats: Array = RESEARCH_FOCUS[focus].cats
	for d in Catalog.all():
		if cats.has(d.category) and not Progress.is_unlocked(d):
			out.append(String(d.id))
	if focus == "zoo":
		for a in Animals.ORDER:
			if not Progress.is_animal_unlocked(a):
				out.append("animal_" + String(a))
	return out


func set_research(level: int, focus: String) -> void:
	research_level = clampi(level, 0, RESEARCH_BUDGETS.size() - 1)
	research_focus = focus
	stats_changed.emit()


func _do_research() -> void:
	var budget: int = RESEARCH_BUDGETS[research_level]
	if budget <= 0 or money < 0:
		return
	var cands := research_candidates(research_focus)
	if cands.is_empty():
		return
	charge(budget, "recherche")
	research_points += budget
	if research_points < research_cost():
		return
	research_points -= research_cost()
	research_count += 1
	# On découvre de préférence ce qui est le moins cher (progression régulière)
	cands.sort_custom(func(a, b): return _cand_cost(a) < _cand_cost(b))
	var pick: String = cands[randi() % mini(3, cands.size())]
	Progress.unlock(StringName(pick))
	var nm := _cand_name(pick)
	notify.emit("Découverte de la recherche : %s !" % nm)
	research_discovered.emit(nm)


func _cand_cost(id: String) -> int:
	if id.begins_with("animal_"):
		return int(Animals.info(StringName(id.trim_prefix("animal_"))).price)
	var d := Catalog.get_by_id(StringName(id))
	return d.cost if d else 0


func _cand_name(id: String) -> String:
	if id.begins_with("animal_"):
		return Animals.info(StringName(id.trim_prefix("animal_"))).name
	var d := Catalog.get_by_id(StringName(id))
	return d.display_name if d else id
