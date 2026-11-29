class_name Catalog
extends RefCounted
## Catalogue des bâtiments constructibles + personnel.
## Équilibrage à ajuster ici tant qu'on prototype.

const PATH_COST := 10

## Personnel : salaire journalier
const STAFF := {
	"cleaner": {"name": "Agent d'entretien", "salary": 40},
	"mechanic": {"name": "Mécanicien", "salary": 70},
}

static var _items: Array[BuildingData] = []


static func all() -> Array[BuildingData]:
	if _items.is_empty():
		_build()
	return _items


static func of_kind(kind: BuildingData.Kind) -> Array[BuildingData]:
	var out: Array[BuildingData] = []
	for d in all():
		if d.kind == kind:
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
	return d


static func _build() -> void:
	const RIDE := BuildingData.Kind.RIDE
	const SHOP := BuildingData.Kind.SHOP
	const SERVICE := BuildingData.Kind.SERVICE
	const DECOR := BuildingData.Kind.DECOR
	_items = [
		# --- Attractions -------------------------------------------------------
		_make({
			"id": &"carousel", "display_name": "Manège", "kind": RIDE,
			"size": Vector2i(2, 2), "height": 34.0, "color": Color("e67e22"),
			"cost": 800, "upkeep": 25, "ticket_price": 4,
			"appeal": 14.0, "capacity": 6, "duration": 5.0, "wear": 1.5,
		}),
		_make({
			"id": &"teacups", "display_name": "Tasses", "kind": RIDE,
			"size": Vector2i(2, 2), "height": 26.0, "color": Color("fd79a8"),
			"cost": 1100, "upkeep": 30, "ticket_price": 5,
			"appeal": 16.0, "capacity": 8, "duration": 5.0, "wear": 1.8,
			"unlock_popularity": 10.0, "fatigue_relief": -5.0,
		}),
		_make({
			"id": &"bumper_cars", "display_name": "Autos-tamponneuses", "kind": RIDE,
			"size": Vector2i(3, 2), "height": 22.0, "color": Color("3498db"),
			"cost": 1500, "upkeep": 40, "ticket_price": 6,
			"appeal": 20.0, "capacity": 8, "duration": 6.0, "wear": 2.5,
			"unlock_popularity": 20.0,
		}),
		_make({
			"id": &"ferris_wheel", "display_name": "Grande roue", "kind": RIDE,
			"size": Vector2i(3, 3), "height": 90.0, "color": Color("9b59b6"),
			"cost": 3000, "upkeep": 70, "ticket_price": 8,
			"appeal": 28.0, "capacity": 12, "duration": 9.0, "wear": 1.5,
			"unlock_popularity": 35.0, "fatigue_relief": 15.0,
		}),
		_make({
			"id": &"haunted_house", "display_name": "Maison hantée", "kind": RIDE,
			"size": Vector2i(3, 3), "height": 60.0, "color": Color("636e72"),
			"cost": 4500, "upkeep": 90, "ticket_price": 10,
			"appeal": 34.0, "capacity": 10, "duration": 8.0, "wear": 1.2,
			"unlock_popularity": 45.0,
		}),
		_make({
			"id": &"coaster", "display_name": "Montagnes russes", "kind": RIDE,
			"size": Vector2i(4, 3), "height": 70.0, "color": Color("c0392b"),
			"cost": 7000, "upkeep": 150, "ticket_price": 14,
			"appeal": 45.0, "capacity": 16, "duration": 10.0, "wear": 3.0,
			"unlock_popularity": 55.0, "fatigue_relief": -10.0,
		}),
		_make({
			"id": &"drop_tower", "display_name": "Chute libre", "kind": RIDE,
			"size": Vector2i(2, 2), "height": 130.0, "color": Color("00b894"),
			"cost": 9000, "upkeep": 160, "ticket_price": 15,
			"appeal": 50.0, "capacity": 10, "duration": 7.0, "wear": 3.5,
			"unlock_popularity": 68.0, "fatigue_relief": -8.0,
		}),
		# --- Boutiques -----------------------------------------------------------
		_make({
			"id": &"hotdog", "display_name": "Stand hot-dog", "kind": SHOP,
			"size": Vector2i(1, 1), "height": 30.0, "color": Color("f1c40f"),
			"cost": 300, "upkeep": 10, "ticket_price": 5,
			"appeal": 4.0, "capacity": 1, "duration": 1.5, "max_queue": 5,
			"hunger_relief": 60.0, "thirst_relief": -15.0, "leaves_trash": true,
		}),
		_make({
			"id": &"drinks", "display_name": "Boissons", "kind": SHOP,
			"size": Vector2i(1, 1), "height": 26.0, "color": Color("1abc9c"),
			"cost": 250, "upkeep": 8, "ticket_price": 3,
			"appeal": 3.0, "capacity": 1, "duration": 1.0, "max_queue": 5,
			"thirst_relief": 70.0, "bladder_relief": -20.0, "leaves_trash": true,
		}),
		_make({
			"id": &"icecream", "display_name": "Glacier", "kind": SHOP,
			"size": Vector2i(1, 1), "height": 28.0, "color": Color("ffeaa7"),
			"cost": 450, "upkeep": 12, "ticket_price": 4,
			"appeal": 8.0, "capacity": 1, "duration": 1.2, "max_queue": 5,
			"hunger_relief": 25.0, "thirst_relief": 25.0, "leaves_trash": true,
			"unlock_popularity": 25.0,
		}),
		_make({
			"id": &"restaurant", "display_name": "Restaurant", "kind": SHOP,
			"size": Vector2i(2, 2), "height": 36.0, "color": Color("e17055"),
			"cost": 2200, "upkeep": 45, "ticket_price": 12,
			"appeal": 10.0, "capacity": 6, "duration": 6.0, "max_queue": 8,
			"hunger_relief": 90.0, "thirst_relief": 50.0, "fatigue_relief": 40.0,
			"unlock_popularity": 40.0,
		}),
		# --- Services ------------------------------------------------------------
		_make({
			"id": &"toilets", "display_name": "Toilettes", "kind": SERVICE,
			"size": Vector2i(1, 1), "height": 30.0, "color": Color("dfe6e9"),
			"cost": 350, "upkeep": 12, "ticket_price": 0,
			"appeal": 0.0, "capacity": 2, "duration": 2.0, "max_queue": 6,
			"bladder_relief": 100.0,
		}),
		_make({
			"id": &"bench", "display_name": "Banc", "kind": SERVICE,
			"size": Vector2i(1, 1), "height": 8.0, "color": Color("a0522d"),
			"cost": 60, "upkeep": 0, "ticket_price": 0,
			"appeal": 1.0, "capacity": 2, "duration": 5.0, "max_queue": 1,
			"fatigue_relief": 50.0,
		}),
		_make({
			"id": &"bin", "display_name": "Poubelle", "kind": SERVICE,
			"size": Vector2i(1, 1), "height": 14.0, "color": Color("2d3436"),
			"cost": 40, "upkeep": 0, "ticket_price": 0,
			"appeal": 0.0, "capacity": 0, "bin_radius": 3,
		}),
		# --- Décor ----------------------------------------------------------------
		_make({
			"id": &"tree", "display_name": "Arbre", "kind": DECOR,
			"size": Vector2i(1, 1), "height": 44.0, "color": Color("27ae60"),
			"cost": 40, "upkeep": 0, "ticket_price": 0, "appeal": 5.0,
		}),
		_make({
			"id": &"flowers", "display_name": "Massif de fleurs", "kind": DECOR,
			"size": Vector2i(1, 1), "height": 6.0, "color": Color("e84393"),
			"cost": 60, "upkeep": 2, "ticket_price": 0, "appeal": 6.0,
		}),
		_make({
			"id": &"fountain", "display_name": "Fontaine", "kind": DECOR,
			"size": Vector2i(2, 2), "height": 14.0, "color": Color("74b9ff"),
			"cost": 400, "upkeep": 5, "ticket_price": 0, "appeal": 25.0,
			"unlock_popularity": 15.0,
		}),
		_make({
			"id": &"statue", "display_name": "Statue géante", "kind": DECOR,
			"size": Vector2i(2, 2), "height": 80.0, "color": Color("b2bec3"),
			"cost": 2500, "upkeep": 10, "ticket_price": 0, "appeal": 60.0,
			"unlock_popularity": 50.0,
		}),
	]
