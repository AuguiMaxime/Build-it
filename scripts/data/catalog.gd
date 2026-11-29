class_name Catalog
extends RefCounted
## Catalogue des bâtiments constructibles.
## Équilibrage à ajuster ici tant qu'on prototype.

const PATH_COST := 10

static var _items: Array[BuildingData] = []


static func all() -> Array[BuildingData]:
	if _items.is_empty():
		_build()
	return _items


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
	_items = [
		_make({
			"id": &"carousel", "display_name": "Manège", "kind": BuildingData.Kind.RIDE,
			"size": Vector2i(2, 2), "height": 34.0, "color": Color("e67e22"),
			"cost": 800, "upkeep": 25, "ticket_price": 4,
			"appeal": 14.0, "capacity": 6, "duration": 5.0,
		}),
		_make({
			"id": &"bumper_cars", "display_name": "Autos-tamponneuses", "kind": BuildingData.Kind.RIDE,
			"size": Vector2i(3, 2), "height": 22.0, "color": Color("3498db"),
			"cost": 1500, "upkeep": 40, "ticket_price": 6,
			"appeal": 20.0, "capacity": 8, "duration": 6.0, "unlock_popularity": 20.0,
		}),
		_make({
			"id": &"ferris_wheel", "display_name": "Grande roue", "kind": BuildingData.Kind.RIDE,
			"size": Vector2i(3, 3), "height": 90.0, "color": Color("9b59b6"),
			"cost": 3000, "upkeep": 70, "ticket_price": 8,
			"appeal": 28.0, "capacity": 12, "duration": 9.0, "unlock_popularity": 35.0,
		}),
		_make({
			"id": &"coaster", "display_name": "Montagnes russes", "kind": BuildingData.Kind.RIDE,
			"size": Vector2i(4, 3), "height": 70.0, "color": Color("c0392b"),
			"cost": 7000, "upkeep": 150, "ticket_price": 14,
			"appeal": 45.0, "capacity": 16, "duration": 10.0, "unlock_popularity": 55.0,
		}),
		_make({
			"id": &"hotdog", "display_name": "Stand hot-dog", "kind": BuildingData.Kind.SHOP,
			"size": Vector2i(1, 1), "height": 30.0, "color": Color("f1c40f"),
			"cost": 300, "upkeep": 10, "ticket_price": 5,
			"appeal": 4.0, "capacity": 1, "duration": 1.5, "max_queue": 5,
			"hunger_relief": 60.0,
		}),
		_make({
			"id": &"drinks", "display_name": "Boissons", "kind": BuildingData.Kind.SHOP,
			"size": Vector2i(1, 1), "height": 26.0, "color": Color("1abc9c"),
			"cost": 250, "upkeep": 8, "ticket_price": 3,
			"appeal": 3.0, "capacity": 1, "duration": 1.0, "max_queue": 5,
			"hunger_relief": 25.0,
		}),
		_make({
			"id": &"tree", "display_name": "Arbre", "kind": BuildingData.Kind.DECOR,
			"size": Vector2i(1, 1), "height": 44.0, "color": Color("27ae60"),
			"cost": 40, "upkeep": 0, "ticket_price": 0, "appeal": 5.0,
		}),
		_make({
			"id": &"fountain", "display_name": "Fontaine", "kind": BuildingData.Kind.DECOR,
			"size": Vector2i(2, 2), "height": 14.0, "color": Color("74b9ff"),
			"cost": 400, "upkeep": 5, "ticket_price": 0, "appeal": 25.0,
			"unlock_popularity": 15.0,
		}),
	]
