class_name BuildingData
extends Resource
## Définition d'un type de bâtiment (attraction, boutique, service, décor).
## Pour ajouter un bâtiment : une entrée dans Catalog, ou plus tard un fichier .tres.

enum Kind { RIDE, SHOP, SERVICE, DECOR }

const KIND_LABELS := {
	Kind.RIDE: "Attractions",
	Kind.SHOP: "Boutiques",
	Kind.SERVICE: "Services",
	Kind.DECOR: "Décor",
}

@export var id: StringName
@export var display_name: String = ""
@export var kind: Kind = Kind.RIDE
@export var size: Vector2i = Vector2i.ONE ## emprise en cases
@export var height: float = 40.0 ## hauteur du bloc placeholder (px)
@export var color: Color = Color.WHITE
## Sprite final optionnel : s'il est défini, il remplace le bloc placeholder.
## Le bas-centre de l'image doit correspondre à la pointe basse de l'emprise.
@export var texture: Texture2D

@export_group("Économie")
@export var cost: int = 500
@export var upkeep: int = 20 ## par jour
@export var ticket_price: int = 5 ## prix conseillé
@export var unlock_popularity: float = 0.0

@export_group("Gameplay")
@export var appeal: float = 10.0 ## bonheur apporté / attrait
@export var capacity: int = 4 ## visiteurs par cycle (0 = non utilisable)
@export var duration: float = 4.0 ## durée d'un cycle (s)
@export var max_queue: int = 8
@export var wear: float = 0.0 ## usure par cycle (en % d'état), 0 = jamais en panne
@export var bin_radius: int = 0 ## > 0 : poubelle, en cases
@export var leaves_trash := false ## les clients repartent avec un déchet

@export_group("Besoins soulagés")
@export var hunger_relief: float = 0.0
@export var thirst_relief: float = 0.0
@export var bladder_relief: float = 0.0
@export var fatigue_relief: float = 0.0


func is_usable() -> bool:
	return kind != Kind.DECOR and capacity > 0
