class_name Campaigns
extends RefCounted
## Les campagnes et leurs missions. Chaque mission repart de zéro avec :
## - une carte (relief, eau, forêt) qui change la place disponible ;
## - des bonus et malus (affluence, météo, coûts...) ;
## - des objectifs à atteindre avant une date limite.
## Les étoiles : 1 = objectifs atteints à temps, 2 = avant 75 % du délai, 3 = avant 50 %.

## Types d'objectifs (clé -> libellé avec %s pour la cible)
const GOAL_TEXT := {
	"visitors": "Avoir %s visiteurs en même temps",
	"visitors_total": "Accueillir %s visiteurs au total",
	"stars": "Atteindre %s étoiles",
	"money": "Avoir %s $ en caisse",
	"profit": "Gagner %s $ en une journée (hors constructions)",
	"rides": "Construire %s attractions",
	"distinct_rides": "Proposer %s attractions différentes",
	"animals": "Avoir %s animaux dans le zoo",
	"welfare": "Bien-être des animaux à %s",
	"reviews": "Note des avis à %s (20 avis minimum)",
	"land": "Posséder %s parcelles de terrain",
	"gauge": "Jauge %s à %s",
}

## Climats : probabilités de météo (soleil, nuages, pluie, canicule, neige)
const CLIMATES := {
	"tempere": {"soleil": 45, "nuages": 30, "pluie": 20, "canicule": 5},
	"chaud": {"soleil": 50, "nuages": 10, "pluie": 5, "canicule": 35},
	"froid": {"soleil": 35, "nuages": 35, "pluie": 10, "neige": 20},
	"pluvieux": {"soleil": 20, "nuages": 40, "pluie": 40},
	"ete": {"soleil": 70, "nuages": 15, "canicule": 15},
}

const TERRAIN_LABELS := {
	"plaine": "Plaine", "foret": "Forêt", "lac": "Lacs", "montagne": "Montagne",
	"riviere": "Rivière", "cote": "Bord de mer", "ile": "Île", "savane": "Savane",
}

static var _data: Array = []


static func all() -> Array:
	if _data.is_empty():
		_data = _build()
	return _data


static func mission(id: String) -> Dictionary:
	for c in all():
		for m in c.missions:
			if m.id == id:
				return m
	return {}


## [campagne, index] de la mission
static func locate(id: String) -> Array:
	for c in all():
		for i in c.missions.size():
			if c.missions[i].id == id:
				return [c, i]
	return [{}, -1]


static func next_mission(id: String) -> Dictionary:
	var loc := locate(id)
	if loc[1] < 0:
		return {}
	var c: Dictionary = loc[0]
	if loc[1] + 1 < c.missions.size():
		return c.missions[loc[1] + 1]
	var all_c := all()
	var ci := all_c.find(c)
	if ci + 1 < all_c.size():
		return all_c[ci + 1].missions[0]
	return {}


static func mod(m: Dictionary, key: String, default: Variant) -> Variant:
	return m.get("mods", {}).get(key, default)


## Texte d'un objectif
static func goal_text(g: Dictionary) -> String:
	var t: String = g.type
	var target = g.target
	var shown := str(target)
	if t == "money" or t == "profit":
		shown = UiTheme.money(int(target)).trim_suffix(" $")
	elif typeof(target) == TYPE_FLOAT:
		shown = ("%.1f" % target).replace(".", ",").trim_suffix(",0")
	if t == "gauge":
		return GOAL_TEXT.gauge % [ParkRatings.GAUGES[g.key].label, shown]
	return GOAL_TEXT[t] % shown


## Bonus et malus lisibles : [[texte, bonus?], ...]
static func modifier_lines(m: Dictionary) -> Array:
	var out := []
	var mods: Dictionary = m.get("mods", {})
	var pct := func(v: float) -> String: return "%+d %%" % int(round((v - 1.0) * 100.0))
	if mods.has("visitors"):
		out.append(["Affluence %s" % pct.call(mods.visitors), mods.visitors >= 1.0])
	if mods.has("weekend"):
		out.append(["Week-ends très fréquentés (×%s)" % str(mods.weekend).replace(".", ","), true])
	if mods.has("shop_income"):
		out.append(["Ventes des commerces %s" % pct.call(mods.shop_income), mods.shop_income >= 1.0])
	if mods.has("upkeep"):
		out.append(["Entretien %s" % pct.call(mods.upkeep), mods.upkeep <= 1.0])
	if mods.has("land_price"):
		out.append(["Prix du terrain %s" % pct.call(mods.land_price), mods.land_price <= 1.0])
	if mods.has("thirst"):
		out.append(["Soif des visiteurs %s" % pct.call(mods.thirst), mods.thirst <= 1.0])
	if mods.has("appeal_zoo"):
		out.append(["Le public adore les animaux (%s)" % pct.call(mods.appeal_zoo), true])
	if mods.has("start_pop"):
		var low: bool = mods.start_pop < 25
		out.append(["Réputation de départ %s" % ("mauvaise" if low else "excellente"), not low])
	match String(mods.get("climate", "tempere")):
		"chaud": out.append(["Climat chaud : canicules fréquentes", false])
		"froid": out.append(["Climat froid : neige possible", false])
		"pluvieux": out.append(["Climat pluvieux", false])
		"ete": out.append(["Plein été : beaucoup de soleil", true])
	return out


static func _m(id: String, name: String, place: String, terrain: String, desc: String, days: int,
		money: int, goals: Array, mods := {}, unlocks := [], tokens := 4) -> Dictionary:
	return {"id": id, "name": name, "place": place, "terrain": terrain, "desc": desc, "days": days,
		"money": money, "goals": goals, "mods": mods, "unlocks": unlocks, "tokens": tokens,
		"seed": absi(hash(id)) % 100000}


static func _g(type: String, target: Variant, key := "") -> Dictionary:
	return {"type": type, "target": target, "key": key}


static func _build() -> Array:
	return [
		{"id": "debuts", "name": "Premiers pas", "icon": "", "color": Color("2ecc71"), "stars_needed": 0,
		"desc": "Apprenez le métier de directeur de parc.",
		"missions": [
			_m("c1_pre", "Le pré de Grand-Père", "Campagne normande", "plaine",
				"Grand-Père vous lègue un pré et un peu d'argent. Montrez-lui qu'on peut en faire un vrai parc !",
				20, 6000, [_g("rides", 4), _g("visitors", 40)], {}, ["pizza", "souvenirs"], 3),
			_m("c1_fete", "La fête au village", "Village de Saint-Clair", "plaine",
				"Le village vient s'amuser chaque week-end. Profitez-en pour faire tourner la caisse.",
				25, 5000, [_g("profit", 800), _g("stars", 2.5), _g("visitors", 60)],
				{"weekend": 2.2, "start_weekday": 4}, ["bumper_cars", "coffee", "candy"], 3),
			_m("c1_lac", "Au bord du lac", "Lac d'Annecy", "lac",
				"Un terrain magnifique, mais l'eau prend de la place. Misez sur la beauté du site.",
				30, 7000, [_g("visitors", 130), _g("gauge", 70, "beauty"), _g("rides", 8)],
				{"climate": "ete"}, ["bumper_boats", "animal_flamingo", "fountain"], 4),
			_m("c1_foret", "La forêt enchantée", "Forêt de Brocéliande", "foret",
				"Des arbres partout ! Défrichez juste ce qu'il faut pour un parc féerique.",
				35, 8000, [_g("stars", 3.0), _g("distinct_rides", 5), _g("visitors", 60)],
				{"climate": "pluvieux", "visitors": 1.1}, ["haunted_house", "animal_goat", "zoo_pen_4", "gazebo"], 4),
		]},
		{"id": "nature", "name": "Nature sauvage", "icon": "", "color": Color("c8a165"), "stars_needed": 6,
		"desc": "Des terrains difficiles et des animaux à chouchouter.",
		"missions": [
			_m("c2_zoo", "Le petit zoo", "Campagne bretonne", "plaine",
				"Le maire veut un zoo pour les familles. Les animaux doivent être bien traités !",
				35, 9000, [_g("animals", 8), _g("welfare", 75), _g("visitors", 60)],
				{"appeal_zoo": 1.3}, ["animal_zebra", "animal_penguin", "rocks"], 5),
			_m("c2_alpes", "Vallée alpine", "Chamonix", "montagne",
				"Coincé entre les sommets : peu de place et de la neige. Mais les touristes adorent la vue.",
				40, 10000, [_g("visitors", 120), _g("stars", 4.0)],
				{"climate": "froid", "thirst": 0.7, "land_price": 1.3}, ["animal_polar", "observation_tower", "lounge"], 5),
			_m("c2_savane", "Safari de la savane", "Réserve du Kenya", "savane",
				"Chaleur écrasante : les visiteurs ont très soif. Un zoo spectaculaire fera la différence.",
				40, 12000, [_g("animals", 10), _g("gauge", 70, "drink"), _g("profit", 1000)],
				{"climate": "chaud", "thirst": 1.6, "appeal_zoo": 1.2}, ["animal_giraffe", "animal_lion", "smoothie"], 5),
			_m("c2_delta", "Le delta sauvage", "Camargue", "riviere",
				"Une rivière serpente sur le terrain. Les animaux aquatiques y seront comme chez eux.",
				45, 12000, [_g("animals", 12), _g("welfare", 80), _g("stars", 3.5)],
				{"climate": "tempere"}, ["animal_elephant", "animal_hippo", "zoo_pen_6", "log_flume"], 6),
		]},
		{"id": "defis", "name": "Grands défis", "icon": "", "color": Color("ee5253"), "stars_needed": 15,
		"desc": "Pour les directeurs confirmés : gros objectifs, conditions rudes.",
		"missions": [
			_m("c3_plage", "Station balnéaire", "Côte d'Azur", "cote",
				"Les vacanciers affluent, mais le terrain en bord de mer coûte une fortune.",
				45, 15000, [_g("visitors", 120), _g("money", 40000)],
				{"climate": "ete", "visitors": 1.25, "land_price": 1.6}, ["water_slides", "toy_store", "pond"], 6),
			_m("c3_ile", "L'île au trésor", "Île de Porquerolles", "ile",
				"Une petite île : chaque case compte. Construisez dense et beau.",
				50, 15000, [_g("stars", 4.5), _g("visitors", 220), _g("reviews", 4.3)],
				{"land_price": 2.0, "shop_income": 1.2}, ["looping", "official_store", "statue"], 7),
			_m("c3_crise", "Le parc en crise", "Banlieue de Lyon", "plaine",
				"Vous reprenez un parc à la réputation désastreuse et aux coûts énormes. Redressez la barre !",
				45, 10000, [_g("reviews", 4.2), _g("profit", 2000), _g("visitors", 90)],
				{"upkeep": 1.5, "start_pop": 5.0, "shop_income": 0.85}, ["catapult", "gastro", "bandstand"], 7),
			_m("c3_ultime", "Le parc ultime", "Vallée de la Loire", "montagne",
				"Montagnes, lacs et grands espaces : construisez le parc le plus célèbre d'Europe.",
				70, 20000, [_g("visitors", 200), _g("stars", 4.5), _g("animals", 16)],
				{"climate": "tempere"}, ["hyper_coaster", "giant_wheel", "mall"], 10),
		]},
	]
