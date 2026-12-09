class_name BuildingData
extends Resource
## Définition d'un type de bâtiment.
## - Les attractions (familiales / sensations) sont gratuites : elles attirent du
##   public et rendent les visiteurs heureux (jauges Divertissement, Variété).
## - Les commerces (restauration, boissons, boutiques) vendent : c'est l'argent du parc.
## - Les services et le décor remplissent les jauges Confort, Propreté, Beauté.

## Comportement en jeu
enum Kind { RIDE, SHOP, SERVICE, DECOR }
## Catégorie affichée (onglets, couleurs, jauges)
enum Category { FAMILY, THRILL, FOOD, DRINK, SHOP, SERVICE, DECOR, ZOO }

const CATEGORY_INFO := {
	Category.FAMILY: {"label": "Familial", "icon": "", "color": Color("ff9f43")},
	Category.THRILL: {"label": "Sensations", "icon": "", "color": Color("ee5253")},
	Category.FOOD: {"label": "Restauration", "icon": "", "color": Color("feca57")},
	Category.DRINK: {"label": "Boissons", "icon": "", "color": Color("48dbfb")},
	Category.SHOP: {"label": "Boutiques", "icon": "", "color": Color("ff6b9d")},
	Category.SERVICE: {"label": "Services", "icon": "", "color": Color("c8d6e5")},
	Category.DECOR: {"label": "Décor", "icon": "", "color": Color("1dd1a1")},
	Category.ZOO: {"label": "Zoo", "icon": "\ue91d", "color": Color("c8a165")},
}

## Besoins possibles des animaux (clé -> libellé, icône)
const NEEDS := {
	"plantes": {"label": "Végétation autour de l'enclos", "short": "arbres", "icon": "\uea35"},
	"eau": {"label": "Bassin, fontaine ou lac à côté", "short": "eau", "icon": "\ue798"},
	"rochers": {"label": "Rochers à proximité", "short": "rochers", "icon": "\ue564"},
	"calme": {"label": "Calme : pas de sensations fortes à côté", "short": "calme", "icon": "\ue04f"},
	"nourriture": {"label": "Nourri par un soigneur", "short": "soigneur", "icon": "\ue56c"},
}

@export var id: StringName
@export var display_name: String = ""
@export var category: Category = Category.FAMILY
@export var kind: Kind = Kind.RIDE ## déduit de la catégorie par Catalog
@export var icon: String = "" ## caractère de la police d'icônes
@export var description: String = ""
@export var size: Vector2i = Vector2i.ONE ## emprise en cases
@export var height: float = 40.0 ## hauteur du bloc placeholder (px)
@export var color: Color = Color.WHITE
## Sprite final optionnel : s'il est défini, il remplace le bloc placeholder.
## Le bas-centre de l'image doit correspondre à la pointe basse de l'emprise.
@export var texture: Texture2D
## Style de dessin procédural (voir BuildingArt) et couleur secondaire
@export var art: StringName = &"block"
## Thème de zone (pirate, western, espace, conte) : un décor à thème près d'une attraction la rend plus attirante
@export var theme: StringName = &""
@export var accent: Color = Color.WHITE

@export_group("Économie")
@export var cost: int = 500
@export var upkeep: int = 20 ## par jour
@export var ticket_price: int = 0 ## prix de vente conseillé (0 = gratuit)
@export var unlock_popularity: float = 0.0

@export_group("Gameplay")
@export var appeal: float = 10.0 ## bonheur apporté / attrait / beauté
@export var capacity: int = 4 ## visiteurs par cycle (0 = non utilisable)
@export var duration: float = 4.0 ## durée d'un cycle (s)
@export var max_queue: int = 8
@export var wear: float = 0.0 ## usure par cycle (en % d'état), 0 = jamais en panne
@export var bin_radius: int = 0 ## > 0 : poubelle, en cases
@export var leaves_trash := false ## les clients repartent avec un déchet

@export_group("Sensations (attractions)")
## Sur 10 : plaisir procuré, violence ressentie, risque de nausée
@export var excitement: float = 0.0
@export var intensity: float = 0.0
@export var nausea: float = 0.0

@export_group("Zoo")
@export var species: StringName = &"" ## espèce (enclos)
## Besoins : clé de NEEDS -> quantité (plantes : nombre de végétaux, autres : 1)
@export var needs: Dictionary = {}
@export var habitat: Color = Color("8bc34a") ## sol de l'enclos

@export_group("Besoins soulagés")
@export var hunger_relief: float = 0.0
@export var thirst_relief: float = 0.0
@export var bladder_relief: float = 0.0
@export var fatigue_relief: float = 0.0


## Emprise selon l'orientation (0..3) : les quarts de tour impairs échangent largeur et profondeur.
func footprint(rot: int) -> Vector2i:
	return size if rot % 2 == 0 else Vector2i(size.y, size.x)


func is_usable() -> bool:
	return kind != Kind.DECOR and capacity > 0


func is_ride() -> bool:
	return kind == Kind.RIDE


func is_enclosure() -> bool:
	return art == &"enclosure"


func sells() -> bool:
	return kind == Kind.SHOP


## Clients servis par seconde (débit théorique)
func throughput() -> float:
	if capacity <= 0:
		return 0.0
	return capacity / (duration + 2.0)


func category_label() -> String:
	return CATEGORY_INFO[category].label


func category_color() -> Color:
	return CATEGORY_INFO[category].color


## Résumé court de l'effet, pour les cartes de construction.
func effect_text() -> String:
	match category:
		Category.FAMILY, Category.THRILL:
			return "Fun +%d · %d places" % [int(appeal), capacity]
		Category.ZOO:
			return "%d cases · dès %d $/jour" % [size.x * size.y, size.x * size.y * 2]
		Category.FOOD, Category.DRINK, Category.SHOP:
			return "Vend %d $" % ticket_price
		Category.DECOR:
			return "Beauté +%d" % int(appeal)
	if bin_radius > 0:
		return "Propreté"
	if bladder_relief > 0:
		return "Confort"
	if fatigue_relief > 0:
		return "Repos"
	return ""
