class_name Animals
extends RefCounted
## Les espèces du zoo. On construit d'abord un enclos vide (taille au choix), on choisit
## son sol (habitat), puis on y achète des animaux. Chaque animal coûte un prix d'achat
## et de la nourriture chaque jour. Son bien-être dépend de :
## - la place : chaque animal demande un nombre de cases ;
## - le bon habitat ;
## - ses besoins autour de l'enclos (végétation, eau, rochers, calme) ;
## - la nourriture apportée par un soigneur ;
## - la compagnie : certaines espèces vivent en groupe ;
## - la peur : un prédateur dans le même enclos terrorise ses proies.

## Sols d'enclos : un sol peut remplir lui-même certains besoins
const HABITATS := {
	"prairie": {"label": "Prairie", "color": Color("8bc34a"), "gives": {"plantes": 1}, "cell_cost": 2},
	"savane": {"label": "Savane", "color": Color("d4c07a"), "gives": {"plantes": 1}, "cell_cost": 3},
	"rocheux": {"label": "Rocailles", "color": Color("b0a690"), "gives": {"rochers": 1}, "cell_cost": 3},
	"banquise": {"label": "Banquise", "color": Color("e3f2fd"), "gives": {"eau": 1}, "cell_cost": 8},
	"marais": {"label": "Marais", "color": Color("8d9e5a"), "gives": {"eau": 1}, "cell_cost": 5},
}
const HABITAT_ORDER := ["prairie", "savane", "rocheux", "banquise", "marais"]
## Entretien quotidien d'un enclos = nombre de cases × "cell_cost" du sol
## (la banquise réfrigérée coûte bien plus cher que la prairie).
## Changer le sol : prix fixe + par case
const HABITAT_BASE_COST := 150
const HABITAT_CELL_COST := 15

## Unlock : nom de l'animal dans le profil (Progress) = "animal_<id>"
const SPECIES := {
	&"rabbit": {"name": "Lapin", "color": Color("f5f0e6"), "accent": Color("a1887f"), "price": 150, "food": 3,
		"appeal": 4.0, "space": 1, "habitat": "prairie", "needs": {"plantes": 2}, "group": 3, "role": "proie",
		"desc": "Adorés des enfants. Vivent en groupe."},
	&"goat": {"name": "Chèvre naine", "color": Color("ecf0f1"), "accent": Color("6d4c41"), "price": 250, "food": 5,
		"appeal": 5.0, "space": 1, "habitat": "rocheux", "needs": {"rochers": 1}, "group": 2, "role": "proie",
		"desc": "Grimpeuses : il leur faut des rochers."},
	&"flamingo": {"name": "Flamant rose", "color": Color("ff8fab"), "accent": Color("2d3436"), "price": 600, "food": 8,
		"appeal": 7.0, "space": 1, "habitat": "marais", "needs": {"eau": 1, "calme": 1}, "group": 3, "role": "proie",
		"desc": "Élégants et craintifs. Toujours en colonie."},
	&"penguin": {"name": "Manchot", "color": Color("2d3436"), "accent": Color("ffffff"), "price": 900, "food": 12,
		"appeal": 9.0, "space": 1, "habitat": "banquise", "needs": {"eau": 1, "calme": 1}, "group": 3, "role": "proie",
		"desc": "Banquise et eau glacée. Un succès garanti."},
	&"zebra": {"name": "Zèbre", "color": Color("ffffff"), "accent": Color("2d3436"), "price": 1200, "food": 15,
		"appeal": 10.0, "space": 3, "habitat": "savane", "needs": {"plantes": 2}, "group": 2, "role": "proie",
		"desc": "Animaux de troupeau de la savane."},
	&"giraffe": {"name": "Girafe", "color": Color("f4b942"), "accent": Color("8d5524"), "price": 2500, "food": 25,
		"appeal": 16.0, "space": 4, "habitat": "savane", "needs": {"plantes": 3, "calme": 1}, "group": 2, "role": "proie",
		"desc": "Visibles de loin. Beaucoup d'arbres et du calme."},
	&"lion": {"name": "Lion", "color": Color("e1a95f"), "accent": Color("8d5524"), "price": 4000, "food": 40,
		"appeal": 22.0, "space": 4, "habitat": "savane", "needs": {"rochers": 1, "calme": 1}, "group": 2, "role": "predateur",
		"desc": "Le roi du zoo. Ne jamais le mettre avec ses proies !"},
	&"polar": {"name": "Ours polaire", "color": Color("f8f9fa"), "accent": Color("2d3436"), "price": 5000, "food": 45,
		"appeal": 24.0, "space": 5, "habitat": "banquise", "needs": {"rochers": 1, "calme": 1}, "group": 1, "role": "predateur",
		"desc": "Solitaire et exigeant : glace, rochers et tranquillité."},
	&"elephant": {"name": "Éléphant", "color": Color("95a5a6"), "accent": Color("ecf0f1"), "price": 7000, "food": 60,
		"appeal": 28.0, "space": 6, "habitat": "savane", "needs": {"eau": 1, "plantes": 2}, "group": 2, "role": "",
		"desc": "Le clou du zoo. Beaucoup de place, d'eau et de verdure."},
	&"hippo": {"name": "Hippopotame", "color": Color("9b8aa6"), "accent": Color("f8a5c2"), "price": 6000, "food": 50,
		"appeal": 26.0, "space": 5, "habitat": "marais", "needs": {"calme": 1}, "group": 1, "role": "",
		"desc": "Il passe sa vie dans l'eau boueuse."},
}
const ORDER := [&"rabbit", &"goat", &"flamingo", &"penguin", &"zebra", &"giraffe", &"lion", &"polar", &"hippo", &"elephant"]
const STARTER := [&"rabbit", &"goat"]


static func info(id: StringName) -> Dictionary:
	return SPECIES.get(id, {})


static func unlock_key(id: StringName) -> StringName:
	return StringName("animal_" + String(id))


## Prix en tickets d'or pour débloquer l'espèce dans la boutique
static func token_price(id: StringName) -> int:
	return maxi(2, int(round(sqrt(float(SPECIES[id].price) * 3.0) / 4.0)))


static func needs_text(id: StringName) -> String:
	var s: Dictionary = SPECIES[id]
	var parts: PackedStringArray = []
	parts.append("Sol : %s" % HABITATS[s.habitat].label)
	parts.append("%d case%s chacun" % [s.space, "s" if s.space > 1 else ""])
	if s.group > 1:
		parts.append("groupe de %d" % s.group)
	for k in s.needs:
		var lbl: String = BuildingData.NEEDS[k].short
		parts.append(lbl + (" ×%d" % s.needs[k] if k == "plantes" else ""))
	if s.role == "predateur":
		parts.append("prédateur")
	return " · ".join(parts)
