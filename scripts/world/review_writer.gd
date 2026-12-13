class_name ReviewWriter
extends RefCounted
## Écrit l'avis "Google" d'un visiteur qui repart.
## La note et le texte dépendent de DEUX choses :
## - sa journée à lui (bonheur, plaintes, attraction préférée, profil) ;
## - l'état ACTUEL du parc (jauges) : un parc sale donne des avis "c'est dégueulasse",
##   un parc pauvre en attractions des avis "on s'ennuie un peu", etc.
## Les phrases sont assemblées en morceaux (intro + points forts / faibles + conclusion)
## pour varier au maximum, et on évite de répéter un avis récent.

const FIRST_NAMES := [
	"Julie", "Thomas", "Camille", "Lucas", "Emma", "Hugo", "Léa", "Nathan", "Chloé", "Louis",
	"Manon", "Gabriel", "Sarah", "Jules", "Inès", "Arthur", "Lina", "Raphaël", "Zoé", "Adam",
	"Nadia", "Karim", "Sophie", "Pierre", "Yasmine", "Marc", "Élodie", "Kevin", "Anaïs", "Mehdi",
	"Patrick", "Nathalie", "Sylvie", "Bernard", "Océane", "Dylan", "Clara", "Théo", "Amandine", "Bruno",
	"Fatou", "Lucie", "Romain", "Jade", "Enzo", "Maëlys", "Samir", "Isabelle", "Jérôme", "Margaux",
	"Christophe", "Laura", "Bastien", "Mélanie", "Yanis", "Pauline", "Hamza", "Céline", "Florian", "Nina",
]

## Ce que les visiteurs disent de chaque jauge, selon qu'elle est bonne, moyenne ou mauvaise.
const GAUGE_TALK := {
	"fun": {
		"good": ["les attractions sont géniales", "on n'a pas eu le temps de tout faire", "il y a de quoi s'amuser toute la journée",
			"les manèges sont top", "pas une minute d'ennui"],
		"meh": ["on s'ennuie un peu", "on fait vite le tour", "il manque quelques attractions", "c'est un peu court",
			"au bout de deux heures on avait tout fait"],
		"bad": ["il n'y a quasiment rien à faire", "trois manèges qui se battent en duel", "on s'est ennuyés à mourir",
			"c'est pas un parc, c'est un parking", "zéro attraction digne de ce nom"],
	},
	"variety": {
		"good": ["il y en a pour tous les goûts", "petits et grands y trouvent leur compte", "bon mélange entre sensations et familial"],
		"meh": ["toujours le même genre d'attractions", "c'est un peu répétitif", "ça manque de diversité"],
		"bad": ["aucune vraie sensation forte", "que des manèges pour bébés", "tout se ressemble"],
	},
	"food": {
		"good": ["on mange bien", "la restauration est au top", "plein de choix pour manger", "les hot-dogs sont excellents"],
		"meh": ["c'est un peu juste côté restauration", "longue attente pour manger", "pas beaucoup de choix pour manger"],
		"bad": ["impossible de trouver à manger", "on a eu faim toute la journée", "un seul stand de bouffe pour tout le parc"],
	},
	"drink": {
		"good": ["il y a des boissons partout", "on trouve toujours de quoi se désaltérer"],
		"meh": ["pas assez de points d'eau", "il faut chercher pour trouver une boisson"],
		"bad": ["on mourait de soif", "pas une buvette en vue", "rien à boire, en plein été"],
	},
	"comfort": {
		"good": ["toilettes propres et nombreuses", "plein de bancs pour souffler", "on s'y sent bien"],
		"meh": ["pas assez de bancs", "la queue aux toilettes est interminable", "on ne sait pas où s'asseoir"],
		"bad": ["les toilettes sont introuvables", "aucun endroit pour se poser", "les enfants n'en pouvaient plus et pas un banc"],
	},
	"clean": {
		"good": ["le parc est nickel", "les allées sont impeccables", "très propre, bravo au personnel"],
		"meh": ["quelques papiers qui traînent", "c'est un peu sale par endroits", "il manque des poubelles"],
		"bad": ["le parc est dégueulasse", "des déchets partout", "ça sent mauvais", "on marche dans les détritus", "c'est une décharge"],
	},
	"beauty": {
		"good": ["le parc est magnifique", "très fleuri, très joli", "un cadre superbe", "plein de verdure, c'est reposant"],
		"meh": ["c'est un peu bétonné", "ça manque un peu de verdure", "c'est pas très joli"],
		"bad": ["c'est moche", "pas un arbre", "on dirait un terrain vague"],
	},
	"reliability": {
		"good": ["tout fonctionne", "les attractions sont bien entretenues"],
		"meh": ["une attraction était en panne", "certains manèges ont l'air fatigués"],
		"bad": ["la moitié des manèges est en panne", "rien ne marche", "des pannes partout"],
	},
	"shops": {
		"good": ["super boutique de souvenirs", "les enfants sont repartis avec des ballons"],
		"meh": ["il y a peu de boutiques", "pas grand-chose à ramener"],
		"bad": ["aucune boutique", "pas un seul souvenir à acheter"],
	},
}

## Importance de chaque sujet pour un visiteur (un parc sale choque plus qu'un manque de boutiques)
const WEIGHT := {"fun": 1.0, "clean": 1.0, "food": 0.9, "drink": 0.8, "comfort": 0.8,
	"reliability": 0.8, "variety": 0.6, "beauty": 0.5, "shops": 0.3}

## Plaintes personnelles du visiteur (sa journée à lui)
const COMPLAINT_TEXT := {
	"faim": ["j'ai eu faim tout l'après-midi", "pas trouvé à manger"],
	"soif": ["j'ai eu soif", "pas trouvé à boire"],
	"toilettes": ["galère pour trouver des toilettes", "j'ai cherché les toilettes pendant une heure"],
	"fatigue": ["je suis rentré épuisé", "pas un banc pour souffler"],
	"sale": ["des déchets partout", "c'était sale"],
	"cher": ["tout est hors de prix", "les prix sont abusés", "20 balles le hot-dog, sérieux ?"],
	"file": ["des files d'attente interminables", "on a passé la journée à attendre"],
	"ennui": ["on s'est ennuyés", "rien à faire"],
	"panne": ["mon manège préféré était en panne", "panne au moment où c'était mon tour"],
	"entree": ["l'entrée est beaucoup trop chère", "l'entrée coûte une fortune pour ce qu'il y a"],
	"rien_achete": ["rien d'intéressant à acheter"],
}

const PROFILE_OPENERS := {
	"famille": ["Venus en famille.", "Sortie avec les enfants.", "Journée en famille.", "Avec nos deux petits.", ""],
	"ado": ["Venu avec les potes.", "Sortie entre amis.", "Franchement…", "", ""],
	"gourmand": ["Je juge toujours un parc à sa bouffe.", "", ""],
	"senior": ["Avec mon épouse.", "Visite tranquille avec mon mari.", "Pour les petits-enfants.", ""],
	"touriste": ["De passage dans la région.", "En vacances dans le coin.", "Visite pendant nos congés.", ""],
}

const FAV_LINES := ["Mention spéciale pour %s.", "Gros coup de cœur pour %s.", "%s, c'est une tuerie !",
	"On a enchaîné %s plusieurs fois.", "%s vaut le déplacement à lui seul."]
const FAMILY_FAV := ["Les enfants ont adoré %s.", "Les petits ne voulaient plus quitter %s."]
const CLOSERS := {
	5: ["On reviendra, c'est sûr !", "Je recommande à 100 %.", "Parfait !", "Bravo à toute l'équipe.", "Meilleur parc de la région.", ""],
	4: ["Très bonne journée.", "On reviendra.", "Je recommande.", "Bon rapport qualité-prix.", ""],
	3: ["Bof.", "Peut mieux faire.", "Sans plus.", "À revoir dans quelques mois.", "Correct, sans plus.", ""],
	2: ["Déçus.", "On ne reviendra pas.", "Dommage.", "Pas terrible.", ""],
	1: ["À éviter.", "Fuyez.", "Remboursez !", "Plus jamais.", "Honteux."],
}
const SOFT_BUT := ["Seul bémol :", "Petit bémol :", "Par contre,", "Mais bon,"]

## Derniers textes, pour éviter les doublons
static var _recent: Array = []
## Sujet déjà cité dans l'avis en cours (pour ne pas le répéter)
static var _used := ""


## Note : bonheur du visiteur + état actuel du parc, avec un peu de hasard.
static func stars_for(v: Visitor) -> int:
	var personal := v.happiness / 20.0 - v.complaints().size() * 0.25
	var park := GameState.popularity / 20.0
	var s := 0.55 * personal + 0.45 * park + randf_range(-0.6, 0.6)
	# Une jauge catastrophique fait toujours perdre une étoile
	if _worst_value() < 25.0:
		s -= 0.8
	return clampi(int(round(s)), 1, 5)


static func write(v: Visitor) -> Dictionary:
	var stars := stars_for(v)
	var text := ""
	for attempt in 4:
		text = _compose(v, stars)
		if not _recent.has(text):
			break
	_recent.push_front(text)
	if _recent.size() > 20:
		_recent.resize(20)
	return {
		"name": "%s %s." % [FIRST_NAMES.pick_random(), char(65 + randi() % 26)],
		"stars": stars,
		"text": text,
		"profile": v.profile,
		"day": GameState.day,
	}


static func _compose(v: Visitor, stars: int) -> String:
	_used = ""
	var parts: Array[String] = []
	var opener: String = _t(PROFILE_OPENERS.get(v.profile, [""]).pick_random())
	if opener != "" and randf() < 0.6:
		parts.append(opener)
	var fav := _t(v.favorite_name())
	var best := _best_gauges()
	var worst := _worst_gauges()
	var mine: Array = v.complaints()

	match stars:
		5:
			if fav != "" and randf() < 0.6:
				parts.append(_fav_line(v.profile, fav))
			if _level(best[0]) == "good":
				parts.append(_cap(_talk(best[0], "good")) + " !")
			else:
				parts.append(_t(["Super journée !", "Très bon moment.", "On a passé une excellente journée."].pick_random()))
			if randf() < 0.5 and _level(best[1]) == "good":
				parts.append(_cap(_talk(best[1], "good")) + ".")
		4:
			if fav != "" and (randf() < 0.5 or _level(best[0]) != "good"):
				parts.append(_fav_line(v.profile, fav))
			elif _level(best[0]) == "good":
				parts.append(_cap(_talk(best[0], "good")) + ".")
			else:
				parts.append(_t(["Bonne journée dans l'ensemble.", "Bon moment.", "Sympa !"].pick_random()))
			# Un petit défaut, tiré du parc ou de sa journée
			var flaw := _flaw(worst, mine, "meh")
			if flaw != "" and randf() < 0.7:
				parts.append("%s %s." % [_t(SOFT_BUT.pick_random()), flaw])
		3:
			if randf() < 0.5 and _level(best[0]) == "good":
				parts.append(_cap(_talk(best[0], "good")) + _t(", mais ") + _or(_flaw(worst, mine, "meh"), "on s'attendait à mieux") + ".")
			else:
				parts.append(_cap(_or(_flaw(worst, mine, "meh"), "on s'ennuie un peu")) + ".")
				if fav != "" and randf() < 0.4:
					parts.append(_t("Heureusement qu'il y a %s.") % fav)
		2:
			parts.append(_cap(_or(_flaw(worst, mine, "bad"), "on s'attendait à beaucoup mieux")) + ".")
			for k in worst:
				if k != _used and _level(k) != "good" and randf() < 0.6:
					parts.append(_t("Et ") + _talk(k, _level(k)) + ".")
					break
		_:
			parts.append(_cap(_or(_flaw(worst, mine, "bad"), "une catastrophe")) + " !")
			for k in worst:
				if k != _used and randf() < 0.6 and _level(k) != "good":
					parts.append(_cap(_talk(k, _level(k))) + ".")
	var closer: String = CLOSERS[stars].pick_random()
	if closer != "":
		parts.append(_t(closer))
	var txt := " ".join(parts)
	if not TranslationServer.get_locale().begins_with("fr"):
		txt = txt.replace(" !", "!").replace(" :", ":")
	return txt


## Les avis sont écrits dans la langue du joueur au moment de la visite
static func _t(s: String) -> String:
	return TranslationServer.translate(s) if s != "" else s


## Un défaut à citer : en priorité le pire problème du parc, parfois une plainte perso.
static func _flaw(worst: Array, mine: Array, tone: String) -> String:
	if not mine.is_empty() and randf() < 0.3:
		var k: String = mine.pick_random()
		if COMPLAINT_TEXT.has(k):
			return _t(COMPLAINT_TEXT[k].pick_random())
	for i in worst.size():
		var k: String = worst[i]
		var lvl := _level(k)
		if lvl == "good":
			continue
		# 70 % de chances de parler du problème le plus grave, sinon du suivant
		if i == worst.size() - 1 or randf() < 0.7:
			_used = k
			return _talk(k, tone if lvl == "bad" else "meh")
	for k in mine:
		if COMPLAINT_TEXT.has(k):
			return _t(COMPLAINT_TEXT[k].pick_random())
	return ""


static func _talk(gauge: String, tone: String) -> String:
	var g: Dictionary = GAUGE_TALK.get(gauge, GAUGE_TALK.fun)
	return _t(g[tone].pick_random())


static func _level(gauge: String) -> String:
	var v := GameState.rating(gauge)
	if v >= 70.0:
		return "good"
	if v >= 40.0:
		return "meh"
	return "bad"


## Points forts : tirés au hasard parmi les bonnes jauges (pondéré par l'importance),
## pour que les avis positifs ne parlent pas toujours de la même chose.
static func _best_gauges() -> Array:
	var pool := []
	for k in GAUGE_TALK:
		if _level(k) == "good":
			pool.append([k, WEIGHT[k] * randf_range(0.3, 1.0) * GameState.rating(k)])
	if pool.size() < 2:
		for k in GAUGE_TALK:
			pool.append([k, WEIGHT[k] * GameState.rating(k) * 0.01 * randf()])
	pool.sort_custom(func(a, b): return a[1] > b[1])
	return pool.map(func(e): return e[0]).slice(0, 3)


## Points faibles : du plus grave au moins grave (manque × importance), avec un peu de hasard.
static func _worst_gauges() -> Array:
	var pool := []
	for k in GAUGE_TALK:
		pool.append([k, (100.0 - GameState.rating(k)) * WEIGHT[k] * randf_range(0.85, 1.15)])
	pool.sort_custom(func(a, b): return a[1] > b[1])
	return pool.map(func(e): return e[0]).slice(0, 3)


static func _worst_value() -> float:
	var m := 100.0
	for k in GAUGE_TALK:
		m = minf(m, GameState.rating(k))
	return m


static func _fav_line(profile: String, fav: String) -> String:
	var pool: Array = FAMILY_FAV if profile == "famille" and randf() < 0.5 else FAV_LINES
	return _t(pool.pick_random()) % fav


static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s


static func _or(s: String, fallback: String) -> String:
	return s if s != "" else _t(fallback)
