class_name Catalog
extends RefCounted
## Catalogue des bâtiments constructibles + personnel.
## Équilibrage à ajuster ici. Les icônes sont des caractères de MaterialIcons.

const PATH_COST := 10

## Personnel : salaire journalier
const STAFF := {
	"cleaner": {"name": "Agent d'entretien", "salary": 40, "icon": ""},
	"mechanic": {"name": "Mécanicien", "salary": 70, "icon": ""},
}

static var _items: Array[BuildingData] = []


static func all() -> Array[BuildingData]:
	if _items.is_empty():
		_build()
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


static func _build() -> void:
	const FAMILY := BuildingData.Category.FAMILY
	const THRILL := BuildingData.Category.THRILL
	const FOOD := BuildingData.Category.FOOD
	const DRINK := BuildingData.Category.DRINK
	const SHOP := BuildingData.Category.SHOP
	const SERVICE := BuildingData.Category.SERVICE
	const DECOR := BuildingData.Category.DECOR
	_items = [
		# --- Attractions familiales : public + bonheur ----------------------------
		_make({"id": &"carousel", "display_name": "Manège", "category": FAMILY, "icon": "",
			"size": Vector2i(2, 2), "height": 34.0, "color": Color("e67e22"),
			"cost": 800, "upkeep": 25, "appeal": 14.0, "capacity": 6, "duration": 5.0, "wear": 1.5,
			"description": "Le classique. Pas cher, fiable, idéal pour démarrer."}),
		_make({"id": &"teacups", "display_name": "Tasses", "category": FAMILY, "icon": "",
			"size": Vector2i(2, 2), "height": 26.0, "color": Color("fd79a8"),
			"cost": 1100, "upkeep": 30, "appeal": 16.0, "capacity": 8, "duration": 5.0, "wear": 1.8,
			"unlock_popularity": 10.0, "description": "Ça tourne, ça rigole."}),
		_make({"id": &"mini_train", "display_name": "Petit train", "category": FAMILY, "icon": "",
			"size": Vector2i(4, 2), "height": 24.0, "color": Color("6c5ce7"),
			"cost": 1600, "upkeep": 35, "appeal": 18.0, "capacity": 12, "duration": 8.0, "wear": 1.0,
			"fatigue_relief": 25.0, "unlock_popularity": 15.0,
			"description": "Grande capacité et repose les jambes."}),
		_make({"id": &"bumper_cars", "display_name": "Autos-tamponneuses", "category": FAMILY, "icon": "",
			"size": Vector2i(3, 2), "height": 22.0, "color": Color("3498db"),
			"cost": 1500, "upkeep": 40, "appeal": 20.0, "capacity": 8, "duration": 6.0, "wear": 2.5,
			"unlock_popularity": 20.0, "description": "Très populaire, mais s'use vite."}),
		_make({"id": &"ferris_wheel", "display_name": "Grande roue", "category": FAMILY, "icon": "",
			"size": Vector2i(3, 3), "height": 90.0, "color": Color("9b59b6"),
			"cost": 3000, "upkeep": 70, "appeal": 28.0, "capacity": 12, "duration": 9.0, "wear": 1.5,
			"fatigue_relief": 15.0, "unlock_popularity": 35.0,
			"description": "Visible de loin, très attractive."}),
		_make({"id": &"haunted_house", "display_name": "Maison hantée", "category": FAMILY, "icon": "",
			"size": Vector2i(3, 3), "height": 60.0, "color": Color("636e72"),
			"cost": 4500, "upkeep": 90, "appeal": 34.0, "capacity": 10, "duration": 8.0, "wear": 1.2,
			"unlock_popularity": 45.0, "description": "Frissons pour toute la famille."}),
		# --- Sensations fortes : beaucoup d'attrait, s'usent vite ---------------------
		_make({"id": &"pirate_ship", "display_name": "Bateau pirate", "category": THRILL, "icon": "",
			"size": Vector2i(3, 2), "height": 50.0, "color": Color("a0522d"),
			"cost": 2600, "upkeep": 60, "appeal": 26.0, "capacity": 14, "duration": 7.0, "wear": 2.0,
			"fatigue_relief": -5.0, "unlock_popularity": 25.0,
			"description": "Première attraction à sensations."}),
		_make({"id": &"coaster", "display_name": "Montagnes russes", "category": THRILL, "icon": "",
			"size": Vector2i(4, 3), "height": 70.0, "color": Color("c0392b"),
			"cost": 7000, "upkeep": 150, "appeal": 45.0, "capacity": 16, "duration": 10.0, "wear": 3.0,
			"fatigue_relief": -10.0, "unlock_popularity": 50.0,
			"description": "La star du parc. Gourmande en entretien."}),
		_make({"id": &"drop_tower", "display_name": "Chute libre", "category": THRILL, "icon": "",
			"size": Vector2i(2, 2), "height": 130.0, "color": Color("00b894"),
			"cost": 9000, "upkeep": 160, "appeal": 50.0, "capacity": 10, "duration": 7.0, "wear": 3.5,
			"fatigue_relief": -8.0, "unlock_popularity": 62.0,
			"description": "Énorme attrait sur une petite surface."}),
		_make({"id": &"looping", "display_name": "Grand huit looping", "category": THRILL, "icon": "",
			"size": Vector2i(5, 3), "height": 95.0, "color": Color("e84118"),
			"cost": 15000, "upkeep": 260, "appeal": 75.0, "capacity": 20, "duration": 11.0, "wear": 3.0,
			"fatigue_relief": -12.0, "unlock_popularity": 75.0,
			"description": "L'attraction ultime."}),
		# --- Restauration : vend, nourrit ----------------------------------------------
		_make({"id": &"hotdog", "display_name": "Stand hot-dog", "category": FOOD, "icon": "",
			"size": Vector2i(1, 1), "height": 30.0, "color": Color("f1c40f"),
			"cost": 300, "upkeep": 10, "ticket_price": 5, "appeal": 4.0,
			"capacity": 1, "duration": 1.5, "max_queue": 5,
			"hunger_relief": 60.0, "thirst_relief": -8.0, "leaves_trash": true,
			"description": "Pas cher, donne soif."}),
		_make({"id": &"pizza", "display_name": "Pizzeria", "category": FOOD, "icon": "",
			"size": Vector2i(1, 1), "height": 32.0, "color": Color("e15f41"),
			"cost": 600, "upkeep": 16, "ticket_price": 7, "appeal": 6.0,
			"capacity": 2, "duration": 2.0, "max_queue": 6,
			"hunger_relief": 70.0, "leaves_trash": true, "unlock_popularity": 12.0,
			"description": "Sert deux clients à la fois."}),
		_make({"id": &"icecream", "display_name": "Glacier", "category": FOOD, "icon": "",
			"size": Vector2i(1, 1), "height": 28.0, "color": Color("ffeaa7"),
			"cost": 450, "upkeep": 12, "ticket_price": 4, "appeal": 8.0,
			"capacity": 1, "duration": 1.2, "max_queue": 5,
			"hunger_relief": 25.0, "thirst_relief": 25.0, "leaves_trash": true,
			"unlock_popularity": 20.0, "description": "Un peu de faim, un peu de soif."}),
		_make({"id": &"restaurant", "display_name": "Restaurant", "category": FOOD, "icon": "",
			"size": Vector2i(2, 2), "height": 36.0, "color": Color("e17055"),
			"cost": 2200, "upkeep": 45, "ticket_price": 14, "appeal": 10.0,
			"capacity": 6, "duration": 6.0, "max_queue": 8,
			"hunger_relief": 90.0, "thirst_relief": 50.0, "fatigue_relief": 40.0,
			"unlock_popularity": 40.0, "description": "Gros chiffre d'affaires, pas de déchets."}),
		# --- Boissons --------------------------------------------------------------------
		_make({"id": &"drinks", "display_name": "Boissons", "category": DRINK, "icon": "",
			"size": Vector2i(1, 1), "height": 26.0, "color": Color("1abc9c"),
			"cost": 250, "upkeep": 8, "ticket_price": 3, "appeal": 3.0,
			"capacity": 1, "duration": 1.0, "max_queue": 5,
			"thirst_relief": 70.0, "bladder_relief": -12.0, "leaves_trash": true,
			"description": "Indispensable. Donne envie d'aller aux toilettes."}),
		_make({"id": &"coffee", "display_name": "Café", "category": DRINK, "icon": "",
			"size": Vector2i(1, 1), "height": 28.0, "color": Color("8d6e63"),
			"cost": 400, "upkeep": 10, "ticket_price": 4, "appeal": 4.0,
			"capacity": 1, "duration": 1.2, "max_queue": 5,
			"thirst_relief": 45.0, "fatigue_relief": 35.0, "leaves_trash": true,
			"unlock_popularity": 10.0, "description": "Désaltère et redonne de l'énergie."}),
		_make({"id": &"smoothie", "display_name": "Bar à smoothies", "category": DRINK, "icon": "",
			"size": Vector2i(2, 1), "height": 30.0, "color": Color("55efc4"),
			"cost": 1200, "upkeep": 25, "ticket_price": 6, "appeal": 8.0,
			"capacity": 3, "duration": 2.0, "max_queue": 6,
			"thirst_relief": 80.0, "hunger_relief": 15.0, "leaves_trash": true,
			"unlock_popularity": 30.0, "description": "Grand débit, prix élevé."}),
		# --- Boutiques : argent + un peu de bonheur ----------------------------------------
		_make({"id": &"balloons", "display_name": "Ballons", "category": SHOP, "icon": "",
			"size": Vector2i(1, 1), "height": 24.0, "color": Color("ff7675"),
			"cost": 350, "upkeep": 8, "ticket_price": 4, "appeal": 6.0,
			"capacity": 1, "duration": 1.0, "max_queue": 4,
			"description": "Petit plaisir, petit prix."}),
		_make({"id": &"souvenirs", "display_name": "Souvenirs", "category": SHOP, "icon": "",
			"size": Vector2i(1, 1), "height": 30.0, "color": Color("fd79a8"),
			"cost": 700, "upkeep": 15, "ticket_price": 10, "appeal": 8.0,
			"capacity": 2, "duration": 2.0, "max_queue": 5, "unlock_popularity": 10.0,
			"description": "Les visiteurs repartent avec un souvenir."}),
		_make({"id": &"photo", "display_name": "Stand photo", "category": SHOP, "icon": "",
			"size": Vector2i(1, 1), "height": 26.0, "color": Color("a29bfe"),
			"cost": 900, "upkeep": 15, "ticket_price": 8, "appeal": 7.0,
			"capacity": 2, "duration": 2.0, "max_queue": 5, "unlock_popularity": 25.0,
			"description": "Plus le parc est beau, plus ça vend."}),
		_make({"id": &"toy_store", "display_name": "Magasin de jouets", "category": SHOP, "icon": "",
			"size": Vector2i(2, 2), "height": 40.0, "color": Color("fdcb6e"),
			"cost": 3500, "upkeep": 50, "ticket_price": 18, "appeal": 12.0,
			"capacity": 5, "duration": 4.0, "max_queue": 8, "unlock_popularity": 45.0,
			"description": "La caverne d'Ali Baba des enfants."}),
		# --- Services : confort, propreté ----------------------------------------------------
		_make({"id": &"toilets", "display_name": "Toilettes", "category": SERVICE, "icon": "",
			"size": Vector2i(1, 1), "height": 30.0, "color": Color("dfe6e9"),
			"cost": 350, "upkeep": 12, "appeal": 0.0, "capacity": 2, "duration": 2.0, "max_queue": 6,
			"bladder_relief": 100.0, "description": "Indispensable au Confort."}),
		_make({"id": &"bench", "display_name": "Banc", "category": SERVICE, "icon": "",
			"size": Vector2i(1, 1), "height": 8.0, "color": Color("a0522d"),
			"cost": 60, "upkeep": 0, "appeal": 1.0, "capacity": 2, "duration": 5.0, "max_queue": 1,
			"fatigue_relief": 50.0, "description": "Les visiteurs fatigués s'y reposent."}),
		_make({"id": &"bin", "display_name": "Poubelle", "category": SERVICE, "icon": "",
			"size": Vector2i(1, 1), "height": 14.0, "color": Color("2d3436"),
			"cost": 40, "upkeep": 0, "appeal": 0.0, "capacity": 0, "bin_radius": 3,
			"description": "Évite les déchets par terre (rayon 3 cases)."}),
		_make({"id": &"first_aid", "display_name": "Infirmerie", "category": SERVICE, "icon": "",
			"size": Vector2i(2, 1), "height": 30.0, "color": Color("ff7979"),
			"cost": 1200, "upkeep": 30, "appeal": 4.0, "capacity": 3, "duration": 4.0, "max_queue": 4,
			"fatigue_relief": 80.0, "unlock_popularity": 30.0,
			"description": "Remet sur pied les visiteurs épuisés."}),
		# --- Décor : beauté ----------------------------------------------------------------
		_make({"id": &"tree", "display_name": "Arbre", "category": DECOR, "icon": "",
			"size": Vector2i(1, 1), "height": 44.0, "color": Color("27ae60"),
			"cost": 40, "upkeep": 0, "appeal": 5.0}),
		_make({"id": &"flowers", "display_name": "Massif de fleurs", "category": DECOR, "icon": "",
			"size": Vector2i(1, 1), "height": 6.0, "color": Color("e84393"),
			"cost": 60, "upkeep": 2, "appeal": 6.0}),
		_make({"id": &"hedge", "display_name": "Haie", "category": DECOR, "icon": "",
			"size": Vector2i(1, 1), "height": 16.0, "color": Color("218c5c"),
			"cost": 30, "upkeep": 0, "appeal": 3.0}),
		_make({"id": &"lamp", "display_name": "Lampadaire", "category": DECOR, "icon": "",
			"size": Vector2i(1, 1), "height": 40.0, "color": Color("576574"),
			"cost": 80, "upkeep": 2, "appeal": 5.0, "unlock_popularity": 10.0}),
		_make({"id": &"fountain", "display_name": "Fontaine", "category": DECOR, "icon": "",
			"size": Vector2i(2, 2), "height": 14.0, "color": Color("74b9ff"),
			"cost": 400, "upkeep": 5, "appeal": 25.0, "unlock_popularity": 15.0}),
		_make({"id": &"pond", "display_name": "Bassin", "category": DECOR, "icon": "",
			"size": Vector2i(3, 3), "height": 4.0, "color": Color("0abde3"),
			"cost": 900, "upkeep": 8, "appeal": 45.0, "unlock_popularity": 30.0}),
		_make({"id": &"statue", "display_name": "Statue géante", "category": DECOR, "icon": "",
			"size": Vector2i(2, 2), "height": 80.0, "color": Color("b2bec3"),
			"cost": 2500, "upkeep": 10, "appeal": 60.0, "unlock_popularity": 50.0}),
	]
