class_name Catalog
extends RefCounted
## Catalogue des bâtiments constructibles + personnel.
## Chaque catégorie a plusieurs paliers : plus chers, plus gros, plus efficaces,
## débloqués par la popularité. Les icônes sont des caractères de MaterialIcons.
## "art" choisit le dessin procédural (voir BuildingArt), "accent" sa 2e couleur.

const PATH_COST := 10

## Personnel : salaire journalier
const STAFF := {
	"cleaner": {"name": "Agent d'entretien", "salary": 40, "icon": ""},
	"mechanic": {"name": "Mécanicien", "salary": 70, "icon": ""},
	"keeper": {"name": "Soigneur", "salary": 55, "icon": "\ue91d"},
	"security": {"name": "Agent de sécurité", "salary": 60, "icon": "\ue32a"},
	"entertainer": {"name": "Animateur (mascotte)", "salary": 50, "icon": "\uea65"},
}

static var _items: Array[BuildingData] = []


## Sensations des attractions : [plaisir, intensité, nausée] sur 10
const RIDE_STATS := {
	&"carousel": [2.5, 1.0, 1.0], &"teacups": [3.0, 2.5, 5.0], &"bumper_cars": [4.0, 3.0, 1.5],
	&"mini_train": [3.0, 1.0, 0.5], &"balloon_ride": [3.0, 1.5, 2.0], &"bumper_boats": [4.0, 2.5, 1.5],
	&"ferris_wheel": [4.5, 1.5, 1.0], &"swing_ride": [5.0, 4.0, 4.0], &"haunted_house": [5.5, 3.0, 1.0],
	&"cinema4d": [6.0, 3.5, 3.0], &"log_flume": [6.5, 4.0, 2.0], &"kids_kingdom": [5.0, 1.5, 1.0],
	&"observation_tower": [5.0, 2.0, 1.5], &"giant_wheel": [6.5, 2.0, 1.5], &"pirate_ship": [6.0, 6.0, 6.0],
	&"twister": [6.5, 7.0, 8.5], &"wild_mouse": [7.0, 6.5, 5.0], &"coaster": [7.5, 7.0, 4.5],
	&"drop_tower": [7.5, 8.5, 5.0], &"looping": [8.5, 8.5, 6.5], &"water_slides": [7.0, 5.5, 3.0],
	&"catapult": [8.5, 9.5, 7.0], &"hyper_coaster": [9.5, 9.0, 5.5],
}


static func all() -> Array[BuildingData]:
	if _items.is_empty():
		_build()
		for d in _items:
			if RIDE_STATS.has(d.id):
				d.excitement = RIDE_STATS[d.id][0]
				d.intensity = RIDE_STATS[d.id][1]
				d.nausea = RIDE_STATS[d.id][2]
	return _items


static func of_category(cat: BuildingData.Category) -> Array[BuildingData]:
	var out: Array[BuildingData] = []
	for d in all():
		if d.category == cat:
			out.append(d)
	return out


static func get_by_id(id: StringName) -> BuildingData:
	for d in all():
		if d.id == id:
			return d
	return null


static func _make(props: Dictionary) -> BuildingData:
	var d := BuildingData.new()
	for k in props:
		d.set(k, props[k])
	match d.category:
		BuildingData.Category.FAMILY, BuildingData.Category.THRILL:
			d.kind = BuildingData.Kind.RIDE
		BuildingData.Category.FOOD, BuildingData.Category.DRINK, BuildingData.Category.SHOP:
			d.kind = BuildingData.Kind.SHOP
		BuildingData.Category.SERVICE:
			d.kind = BuildingData.Kind.SERVICE
		BuildingData.Category.DECOR:
			d.kind = BuildingData.Kind.DECOR
	return d


## Attraction : id, nom, catégorie, icône, art, taille, couleurs, coût, attrait, places, durée, usure, pop, extra
static func _ride(id: StringName, name: String, cat: int, icon: String, art: StringName, size: Vector2i,
		color: Color, accent: Color, cost: int, appeal: float, capacity: int, duration: float,
		wear: float, pop: float, desc: String, extra := {}) -> BuildingData:
	var props := {"id": id, "display_name": name, "category": cat, "icon": icon, "art": art,
		"size": size, "color": color, "accent": accent, "cost": cost,
		"upkeep": Economy.ride_upkeep(cost), "appeal": appeal, "capacity": capacity, "duration": duration,
		"wear": wear, "unlock_popularity": pop, "description": desc, "height": 40.0}
	props.merge(extra, true)
	return _make(props)


## Commerce / service : prix de vente, débit, besoins soulagés
static func _shop(id: StringName, name: String, cat: int, icon: String, art: StringName, size: Vector2i,
		color: Color, accent: Color, cost: int, price: int, capacity: int, duration: float,
		pop: float, desc: String, extra := {}) -> BuildingData:
	var props := {"id": id, "display_name": name, "category": cat, "icon": icon, "art": art,
		"size": size, "color": color, "accent": accent, "cost": cost,
		"upkeep": Economy.shop_upkeep(cost), "ticket_price": price, "capacity": capacity,
		"duration": duration, "max_queue": 4 + capacity * 2, "unlock_popularity": pop,
		"description": desc, "appeal": 4.0, "height": 30.0}
	props.merge(extra, true)
	return _make(props)


static func _decor(id: StringName, name: String, icon: String, art: StringName, size: Vector2i,
		color: Color, accent: Color, cost: int, appeal: float, pop: float, desc := "") -> BuildingData:
	return _make({"id": id, "display_name": name, "category": BuildingData.Category.DECOR,
		"icon": icon, "art": art, "size": size, "color": color, "accent": accent, "cost": cost,
		"upkeep": Economy.decor_upkeep(cost), "appeal": appeal, "unlock_popularity": pop,
		"description": desc, "capacity": 0, "height": 20.0})


## Enclos du zoo, vide à la construction : on choisit ensuite son sol et on y achète
## des animaux (voir Animals). Les visiteurs le regardent gratuitement.
static func _pen(id: StringName, name: String, size: Vector2i, cost: int, capacity: int, desc: String) -> BuildingData:
	return _make({"id": id, "display_name": name, "category": BuildingData.Category.ZOO, "icon": "\ue91d",
		"art": &"enclosure", "size": size, "color": Color("c8a165"), "accent": Color("8d6e4a"),
		"cost": cost, "upkeep": int(cost * 0.01), "appeal": 0.0, "capacity": capacity,
		"duration": 8.0, "max_queue": capacity, "wear": 0.0, "description": desc,
		"fatigue_relief": 5.0, "height": 30.0})


static func _build() -> void:
	const FAMILY := BuildingData.Category.FAMILY
	const THRILL := BuildingData.Category.THRILL
	const FOOD := BuildingData.Category.FOOD
	const DRINK := BuildingData.Category.DRINK
	const SHOP := BuildingData.Category.SHOP
	const SERVICE := BuildingData.Category.SERVICE
	_items = [
		# ============ Attractions familiales : public + bonheur ===================
		_ride(&"carousel", "Manège", FAMILY, "", &"carousel", Vector2i(2, 2),
			Color("e67e22"), Color("fff3e0"), 800, 14, 6, 5.0, 1.5, 0,
			"Le classique. Pas cher, fiable, idéal pour démarrer."),
		_ride(&"teacups", "Tasses", FAMILY, "", &"cups", Vector2i(2, 2),
			Color("fd79a8"), Color("ffeaa7"), 1100, 16, 8, 5.0, 1.8, 8,
			"Ça tourne, ça rigole.", {"fatigue_relief": -5.0}),
		_ride(&"bumper_cars", "Autos-tamponneuses", FAMILY, "", &"bumper", Vector2i(3, 2),
			Color("3498db"), Color("f1c40f"), 1500, 20, 8, 6.0, 2.5, 15,
			"Très populaire, mais s'use vite."),
		_ride(&"mini_train", "Petit train", FAMILY, "", &"train", Vector2i(4, 2),
			Color("6c5ce7"), Color("d63031"), 1600, 18, 12, 8.0, 1.0, 12,
			"Grande capacité, repose les jambes.", {"fatigue_relief": 25.0}),
		_ride(&"balloon_ride", "Montgolfières", FAMILY, "\uea65", &"balloons_ride", Vector2i(2, 2),
			Color("dfe6e9"), Color("e17055"), 2200, 22, 10, 7.0, 1.4, 18,
			"Des nacelles qui tournent et montent doucement."),
		_ride(&"bumper_boats", "Bateaux tamponneurs", FAMILY, "\ue50c", &"boats", Vector2i(3, 3),
			Color("0abde3"), Color("ff7675"), 2800, 24, 10, 6.0, 1.5, 26,
			"Rafraîchissant, adoré des enfants."),
		_ride(&"ferris_wheel", "Grande roue", FAMILY, "", &"wheel", Vector2i(3, 3),
			Color("9b59b6"), Color("ffeaa7"), 3000, 28, 12, 9.0, 1.5, 30,
			"Visible de loin, très attractive.", {"fatigue_relief": 15.0}),
		_ride(&"swing_ride", "Chaises volantes", FAMILY, "", &"swings", Vector2i(3, 3),
			Color("00cec9"), Color("ffffff"), 3800, 30, 16, 7.0, 2.0, 38,
			"Grande capacité et sensations douces."),
		_ride(&"haunted_house", "Maison hantée", FAMILY, "", &"castle", Vector2i(3, 3),
			Color("636e72"), Color("6c5ce7"), 4500, 34, 10, 8.0, 1.2, 45,
			"Frissons pour toute la famille."),
		_ride(&"cinema4d", "Cinéma 4D", FAMILY, "\ue8da", &"cinema", Vector2i(3, 2),
			Color("2c3e50"), Color("e74c3c"), 5500, 36, 20, 9.0, 0.8, 48,
			"Grande salle, peu d'usure, et on s'assoit.", {"fatigue_relief": 20.0}),
		_ride(&"log_flume", "Rivière sauvage", FAMILY, "", &"flume", Vector2i(4, 3),
			Color("0984e3"), Color("8d6e63"), 6500, 42, 16, 9.0, 1.6, 55,
			"Éclaboussures garanties. Très prisée des familles."),
		_ride(&"kids_kingdom", "Royaume des petits", FAMILY, "", &"castle", Vector2i(4, 4),
			Color("ff9ff3"), Color("feca57"), 9500, 55, 24, 8.0, 1.0, 65,
			"Un mini-parc dans le parc : énorme capacité."),
		_ride(&"observation_tower", "Tour panoramique", FAMILY, "\uef75", &"observation", Vector2i(2, 2),
			Color("0984e3"), Color("ffeaa7"), 8000, 44, 18, 10.0, 1.0, 58,
			"Une cabine vitrée qui monte à 100 mètres.", {"height": 120.0, "fatigue_relief": 10.0}),
		_ride(&"giant_wheel", "Roue géante", FAMILY, "", &"wheel", Vector2i(4, 4),
			Color("e84393"), Color("dfe6e9"), 14000, 70, 32, 12.0, 1.0, 78,
			"L'emblème du parc, visible à des kilomètres.", {"fatigue_relief": 20.0, "height": 70.0}),
		# ============ Sensations fortes : attrait élevé, s'usent vite ===============
		_ride(&"pirate_ship", "Bateau pirate", THRILL, "", &"ship", Vector2i(3, 2),
			Color("a0522d"), Color("ecf0f1"), 2600, 26, 14, 7.0, 2.0, 22,
			"Première attraction à sensations.", {"fatigue_relief": -5.0}),
		_ride(&"twister", "Toupie infernale", THRILL, "", &"cups", Vector2i(2, 2),
			Color("e17055"), Color("2d3436"), 3500, 32, 12, 6.0, 2.5, 32,
			"Ça tourne beaucoup trop vite.", {"fatigue_relief": -6.0}),
		_ride(&"wild_mouse", "Souris folle", THRILL, "", &"coaster", Vector2i(3, 3),
			Color("fdcb6e"), Color("2d3436"), 5000, 38, 12, 8.0, 2.8, 42,
			"Petites montagnes russes aux virages serrés.", {"fatigue_relief": -8.0}),
		_ride(&"coaster", "Montagnes russes", THRILL, "", &"coaster", Vector2i(4, 3),
			Color("c0392b"), Color("ecf0f1"), 7000, 45, 16, 10.0, 3.0, 50,
			"La star du parc. Gourmande en entretien.", {"fatigue_relief": -10.0}),
		_ride(&"drop_tower", "Chute libre", THRILL, "", &"tower", Vector2i(2, 2),
			Color("00b894"), Color("dfe6e9"), 9000, 50, 10, 7.0, 3.5, 60,
			"Énorme attrait sur une petite surface.", {"fatigue_relief": -8.0}),
		_ride(&"looping", "Grand huit looping", THRILL, "", &"looping", Vector2i(5, 3),
			Color("e84118"), Color("dcdde1"), 15000, 75, 20, 11.0, 3.0, 72,
			"Un looping géant, les ados en raffolent.", {"fatigue_relief": -12.0}),
		_ride(&"water_slides", "Toboggans aquatiques", THRILL, "\ueb48", &"slides", Vector2i(4, 4),
			Color("48dbfb"), Color("ff9f43"), 11000, 62, 18, 8.0, 2.0, 68,
			"Trois toboggans géants et une piscine."),
		_ride(&"catapult", "Catapulte", THRILL, "", &"tower", Vector2i(3, 3),
			Color("6c5ce7"), Color("ff7675"), 20000, 90, 16, 6.0, 3.0, 80,
			"Propulsé à 120 km/h vers le ciel.", {"fatigue_relief": -10.0, "height": 90.0}),
		_ride(&"hyper_coaster", "Hyper coaster", THRILL, "", &"coaster", Vector2i(6, 4),
			Color("0652dd"), Color("ffc312"), 30000, 120, 32, 12.0, 2.5, 88,
			"Le plus grand des grands huit. Il fait la réputation du parc.", {"fatigue_relief": -14.0, "height": 80.0}),
		# ============ Restauration : vend + nourrit ===================================
		_shop(&"hotdog", "Stand hot-dog", FOOD, "", &"stall", Vector2i.ONE,
			Color("f1c40f"), Color("e74c3c"), 300, 5, 1, 1.5, 0,
			"Pas cher, donne un peu soif.", {"hunger_relief": 60.0, "thirst_relief": -8.0, "leaves_trash": true}),
		_shop(&"pizza", "Pizzeria", FOOD, "", &"stall", Vector2i.ONE,
			Color("e15f41"), Color("27ae60"), 600, 7, 2, 2.0, 10,
			"Sert deux clients à la fois.", {"hunger_relief": 70.0, "leaves_trash": true}),
		_shop(&"icecream", "Glacier", FOOD, "", &"stall", Vector2i.ONE,
			Color("ffeaa7"), Color("fd79a8"), 450, 4, 1, 1.2, 18,
			"Un peu de faim, un peu de soif.", {"hunger_relief": 25.0, "thirst_relief": 25.0, "leaves_trash": true, "appeal": 8.0}),
		_shop(&"crepes", "Crêperie", FOOD, "", &"stall", Vector2i.ONE,
			Color("f8c291"), Color("6a89cc"), 900, 7, 2, 1.8, 22,
			"Sucré ou salé, ça cale bien.", {"hunger_relief": 65.0, "leaves_trash": true, "appeal": 6.0}),
		_shop(&"burger", "Burger", FOOD, "", &"house", Vector2i(2, 1),
			Color("e55039"), Color("f6b93b"), 1500, 9, 3, 2.0, 32,
			"Grand débit, nourrit bien.", {"hunger_relief": 80.0, "leaves_trash": true}),
		_shop(&"restaurant", "Restaurant", FOOD, "", &"house", Vector2i(2, 2),
			Color("e17055"), Color("fdcb6e"), 2200, 14, 6, 6.0, 40,
			"Gros chiffre d'affaires, pas de déchets.", {"hunger_relief": 90.0, "thirst_relief": 50.0, "fatigue_relief": 40.0, "appeal": 10.0}),
		_shop(&"food_court", "Food court", FOOD, "", &"house", Vector2i(3, 3),
			Color("ff7f50"), Color("2ed573"), 6000, 12, 16, 4.0, 58,
			"Plein de comptoirs : nourrit les foules.", {"hunger_relief": 85.0, "thirst_relief": 30.0, "fatigue_relief": 30.0, "leaves_trash": true}),
		_shop(&"gastro", "Restaurant gastronomique", FOOD, "", &"house", Vector2i(3, 2),
			Color("2f3542"), Color("ffd32a"), 12000, 32, 10, 8.0, 76,
			"Très cher, très rentable, très chic.", {"hunger_relief": 100.0, "thirst_relief": 60.0, "fatigue_relief": 50.0, "appeal": 20.0}),
		# ============ Boissons ========================================================
		_shop(&"drinks", "Boissons", DRINK, "", &"stall", Vector2i.ONE,
			Color("1abc9c"), Color("ffffff"), 250, 3, 1, 1.0, 0,
			"Indispensable. Donne envie d'aller aux toilettes.", {"thirst_relief": 70.0, "bladder_relief": -12.0, "leaves_trash": true}),
		_shop(&"coffee", "Café", DRINK, "", &"stall", Vector2i.ONE,
			Color("8d6e63"), Color("ffeaa7"), 400, 4, 1, 1.2, 8,
			"Désaltère et redonne de l'énergie.", {"thirst_relief": 45.0, "fatigue_relief": 35.0, "leaves_trash": true}),
		_shop(&"smoothie", "Bar à smoothies", DRINK, "", &"stall", Vector2i(2, 1),
			Color("55efc4"), Color("e84393"), 1200, 6, 3, 2.0, 28,
			"Grand débit, prix élevé.", {"thirst_relief": 80.0, "hunger_relief": 15.0, "leaves_trash": true, "appeal": 8.0}),
		_shop(&"lounge", "Bar lounge", DRINK, "", &"house", Vector2i(2, 2),
			Color("6c5ce7"), Color("00cec9"), 3500, 10, 6, 3.0, 48,
			"On s'y désaltère confortablement.", {"thirst_relief": 85.0, "fatigue_relief": 40.0, "appeal": 10.0}),
		_shop(&"mega_drinks", "Méga-buvette", DRINK, "", &"house", Vector2i(3, 2),
			Color("00a8ff"), Color("fbc531"), 7000, 6, 16, 2.0, 66,
			"Désaltère des centaines de visiteurs par jour.", {"thirst_relief": 80.0, "leaves_trash": true}),
		# ============ Boutiques : argent + plaisir ======================================
		_shop(&"balloons", "Ballons", SHOP, "", &"stall", Vector2i.ONE,
			Color("ff7675"), Color("74b9ff"), 350, 4, 1, 1.0, 0, "Petit plaisir, petit prix.", {"appeal": 6.0}),
		_shop(&"souvenirs", "Souvenirs", SHOP, "", &"stall", Vector2i.ONE,
			Color("fd79a8"), Color("ffffff"), 700, 10, 2, 2.0, 10, "Les visiteurs repartent avec un souvenir.", {"appeal": 8.0}),
		_shop(&"candy", "Confiserie", SHOP, "", &"stall", Vector2i.ONE,
			Color("ff9ff3"), Color("ffffff"), 1300, 7, 2, 1.5, 20, "Barbe à papa et sucres d'orge.", {"appeal": 8.0, "hunger_relief": 15.0}),
		_shop(&"photo", "Stand photo", SHOP, "", &"stall", Vector2i.ONE,
			Color("a29bfe"), Color("2d3436"), 900, 8, 2, 2.0, 25, "Plus le parc est beau, plus ça vend.", {"appeal": 7.0}),
		_shop(&"toy_store", "Magasin de jouets", SHOP, "", &"house", Vector2i(2, 2),
			Color("fdcb6e"), Color("e17055"), 3500, 18, 5, 4.0, 45, "La caverne d'Ali Baba des enfants.", {"appeal": 12.0}),
		_shop(&"official_store", "Boutique officielle", SHOP, "", &"house", Vector2i(3, 2),
			Color("0abde3"), Color("ffffff"), 8000, 25, 8, 4.0, 62, "Les produits officiels du parc.", {"appeal": 18.0}),
		_shop(&"mall", "Galerie marchande", SHOP, "", &"house", Vector2i(4, 3),
			Color("f5f6fa"), Color("e84393"), 18000, 22, 20, 5.0, 80, "Des dizaines de boutiques sous un même toit.", {"appeal": 25.0, "fatigue_relief": 20.0}),
		# ============ Services : confort, propreté =======================================
		_shop(&"toilets", "Toilettes", SERVICE, "", &"house", Vector2i.ONE,
			Color("dfe6e9"), Color("0984e3"), 350, 0, 2, 2.0, 0, "Indispensable au Confort.", {"bladder_relief": 100.0, "appeal": 0.0}),
		_shop(&"restrooms", "Bloc sanitaire", SERVICE, "", &"house", Vector2i(2, 2),
			Color("ecf0f1"), Color("0984e3"), 1800, 0, 8, 2.0, 30, "Quatre fois plus de capacité que des toilettes.", {"bladder_relief": 100.0, "appeal": 0.0}),
		_shop(&"bench", "Banc", SERVICE, "", &"bench", Vector2i.ONE,
			Color("a0522d"), Color("576574"), 60, 0, 2, 5.0, 0, "Les visiteurs fatigués s'y reposent.", {"fatigue_relief": 50.0, "appeal": 1.0, "max_queue": 1}),
		_shop(&"gazebo", "Kiosque ombragé", SERVICE, "", &"gazebo", Vector2i(2, 2),
			Color("ffffff"), Color("27ae60"), 600, 0, 8, 5.0, 15, "Beaucoup de places assises à l'ombre.", {"fatigue_relief": 60.0, "appeal": 6.0}),
		_shop(&"bandstand", "Kiosque à musique", SERVICE, "\ue405", &"gazebo", Vector2i(2, 2),
			Color("ffffff"), Color("c0392b"), 2000, 0, 10, 6.0, 35, "Concerts gratuits : on se repose en musique.", {"fatigue_relief": 65.0, "appeal": 15.0}),
		_shop(&"first_aid", "Infirmerie", SERVICE, "", &"house", Vector2i(2, 1),
			Color("ffffff"), Color("e74c3c"), 1200, 0, 3, 4.0, 30, "Remet sur pied les visiteurs épuisés.", {"fatigue_relief": 80.0, "appeal": 4.0}),
		_make({"id": &"bin", "display_name": "Poubelle", "category": SERVICE, "icon": "",
			"art": &"bin", "size": Vector2i.ONE, "color": Color("27ae60"), "accent": Color("2d3436"),
			"cost": 40, "upkeep": 0, "appeal": 0.0, "capacity": 0, "bin_radius": 3,
			"description": "Évite les déchets par terre (rayon 3 cases)."}),
		_make({"id": &"big_bin", "display_name": "Point tri", "category": SERVICE, "icon": "",
			"art": &"bin", "size": Vector2i.ONE, "color": Color("0984e3"), "accent": Color("fdcb6e"),
			"cost": 180, "upkeep": 2, "appeal": 0.0, "capacity": 0, "bin_radius": 6, "unlock_popularity": 20.0,
			"description": "Grande poubelle de tri : couvre un rayon de 6 cases."}),
		# ============ Décor : beauté ========================================================
		_decor(&"tree", "Arbre", "", &"tree", Vector2i.ONE, Color("27ae60"), Color("6d4c41"), 40, 5, 0),
		_decor(&"hedge", "Haie", "", &"hedge", Vector2i.ONE, Color("218c5c"), Color("1e7048"), 30, 3, 0),
		_decor(&"flowers", "Massif de fleurs", "", &"flowers", Vector2i.ONE, Color("e84393"), Color("fdcb6e"), 60, 6, 0),
		_decor(&"lamp", "Lampadaire", "", &"lamp", Vector2i.ONE, Color("2d3436"), Color("ffeaa7"), 80, 5, 8),
		_decor(&"palm", "Palmier", "", &"palm", Vector2i.ONE, Color("2ecc71"), Color("a0522d"), 120, 8, 18),
		_decor(&"fountain", "Fontaine", "", &"fountain", Vector2i(2, 2), Color("b2bec3"), Color("74b9ff"), 400, 25, 12),
		_decor(&"flower_arch", "Arche fleurie", "", &"arch", Vector2i(2, 1), Color("ffffff"), Color("fd79a8"), 600, 18, 25),
		_decor(&"pond", "Bassin", "", &"pond", Vector2i(3, 3), Color("0abde3"), Color("95a5a6"), 900, 45, 28),
		_decor(&"statue", "Statue géante", "", &"statue", Vector2i(2, 2), Color("b2bec3"), Color("d4a017"), 2500, 60, 45),
		_decor(&"zen_garden", "Jardin japonais", "", &"garden", Vector2i(3, 3), Color("2ecc71"), Color("e84118"), 3000, 90, 52),
		_decor(&"rocks", "Rochers", "\ue564", &"rocks", Vector2i.ONE, Color("95a5a6"), Color("7f8c8d"), 150, 4, 0,
			"Des rochers naturels : les chèvres, lions et ours en raffolent."),
		_decor(&"grand_fountain", "Fontaine monumentale", "", &"fountain", Vector2i(3, 3), Color("dfe6e9"), Color("0abde3"), 8000, 160, 70,
			"Le joyau du parc : beauté énorme."),
		# ============ Décors à thème : +10 % d'attrait par décor du même thème proche d'une attraction (max +30 %)
		_themed(&"pirate", _decor(&"th_pirate_mast", "Mât pirate", "\ue153", &"th_mast", Vector2i.ONE, Color("6d4c41"), Color("2d3436"), 350, 8, 20, "Thème pirate. Placez-le près d'un bateau pirate ou des bouées tamponneuses.")),
		_themed(&"pirate", _decor(&"th_treasure", "Coffre au trésor", "\ue8f6", &"th_treasure", Vector2i.ONE, Color("8d5524"), Color("f6c90e"), 500, 10, 25, "Thème pirate : un coffre débordant d'or.")),
		_themed(&"western", _decor(&"th_cactus", "Cactus géant", "\uea63", &"th_cactus", Vector2i.ONE, Color("3c9d4e"), Color("e1b382"), 250, 6, 15, "Thème western, parfait près du petit train.")),
		_themed(&"western", _decor(&"th_wagon", "Chariot de pionnier", "\ue530", &"th_wagon", Vector2i(2, 1), Color("a0522d"), Color("f5f0e1"), 700, 14, 30, "Thème western : un chariot bâché.")),
		_themed(&"espace", _decor(&"th_rocket", "Fusée", "\ueb9b", &"th_rocket", Vector2i.ONE, Color("dfe6e9"), Color("e84118"), 900, 14, 35, "Thème espace : idéale près des montagnes russes.")),
		_themed(&"espace", _decor(&"th_planet", "Planète à anneaux", "\ue80b", &"th_planet", Vector2i.ONE, Color("6c5ce7"), Color("ffeaa7"), 650, 11, 30, "Thème espace : une planète qui tourne sur son socle.")),
		_themed(&"conte", _decor(&"th_mushroom", "Maison champignon", "\ue587", &"th_mushroom", Vector2i.ONE, Color("d63031"), Color("f5f0e1"), 400, 9, 20, "Thème conte de fées, près du château ou du carrousel.")),
		_themed(&"conte", _decor(&"th_tower", "Tour de princesse", "\ueaad", &"th_tower", Vector2i.ONE, Color("f8c8dc"), Color("6c5ce7"), 800, 13, 32, "Thème conte : une tourelle au toit pointu.")),
		# ============ Zoo : enclos vides, on y achète ensuite des animaux ============================
		_pen(&"zoo_pen_2", "Petit enclos", Vector2i(2, 2), 300, 6, "4 cases : lapins, chèvres, flamants..."),
		_pen(&"zoo_pen_3", "Enclos moyen", Vector2i(3, 3), 650, 10, "9 cases : de quoi accueillir un petit groupe."),
		_pen(&"zoo_pen_4", "Grand enclos", Vector2i(4, 4), 1200, 14, "16 cases : zèbres, girafes ou lions."),
		_pen(&"zoo_pen_wide", "Enclos panoramique", Vector2i(4, 6), 1800, 18, "24 cases tout en longueur."),
		_pen(&"zoo_pen_6", "Immense enclos", Vector2i(6, 6), 2800, 24, "36 cases : un troupeau d'éléphants !"),
	]



const THEME_NAMES := {&"pirate": "Pirate", &"western": "Western", &"espace": "Espace", &"conte": "Conte de fées"}


static func _themed(theme: StringName, d: BuildingData) -> BuildingData:
	d.theme = theme
	return d
