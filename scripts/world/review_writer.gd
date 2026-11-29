class_name ReviewWriter
extends RefCounted
## Écrit l'avis "Google" d'un visiteur qui repart, à partir de ce qu'il a vécu :
## son bonheur, son profil, son attraction préférée, ses plaintes.

const FIRST_NAMES := [
	"Julie", "Thomas", "Camille", "Lucas", "Emma", "Hugo", "Léa", "Nathan", "Chloé", "Louis",
	"Manon", "Gabriel", "Sarah", "Jules", "Inès", "Arthur", "Lina", "Raphaël", "Zoé", "Adam",
	"Nadia", "Karim", "Sophie", "Pierre", "Yasmine", "Marc", "Élodie", "Kevin", "Anaïs", "Mehdi",
	"Patrick", "Nathalie", "Sylvie", "Bernard", "Océane", "Dylan", "Clara", "Théo", "Amandine", "Bruno",
]

## Ce qui ne va pas, dit par un visiteur
const COMPLAINT_TEXT := {
	"faim": ["impossible de trouver à manger", "on a eu faim toute la journée", "pas assez de stands de nourriture"],
	"soif": ["pas assez de points boissons", "on mourait de soif"],
	"toilettes": ["pas assez de toilettes", "les toilettes sont introuvables"],
	"fatigue": ["aucun banc pour se poser", "nulle part où se reposer"],
	"sale": ["des déchets partout", "le parc est sale", "les allées sont dégoûtantes"],
	"cher": ["tout est hors de prix", "les prix sont abusés"],
	"file": ["des files d'attente interminables", "on a passé la journée à attendre"],
	"ennui": ["on fait vite le tour", "pas assez d'attractions"],
	"panne": ["mon attraction préférée était en panne", "des manèges en panne"],
	"entree": ["l'entrée est beaucoup trop chère", "l'entrée coûte une fortune"],
}

const GREAT := [
	"Journée parfaite, on reviendra c'est sûr !",
	"Un des meilleurs parcs de la région !",
	"Rien à redire, tout était top.",
	"Génial du début à la fin.",
]
const GOOD_FAV := [
	"%s c'est une tuerie !",
	"Mention spéciale pour %s.",
	"On a fait %s plusieurs fois, trop bien.",
	"Gros coup de cœur pour %s.",
]
const FAMILY_FAV := ["Les enfants ont adoré %s.", "Les petits ne voulaient plus quitter %s."]
const BEAUTY := ["Le parc est magnifique, très bien décoré.", "Super cadre, plein de verdure."]
const CLEAN := ["Parc propre et bien entretenu.", "Allées impeccables."]
const OK := ["Sympa, sans plus.", "Bonne journée dans l'ensemble.", "Pas mal pour le prix."]
const BAD := ["Déçu.", "Je ne recommande pas.", "On ne reviendra pas.", "Quelle déception."]

const PROFILE_OPENERS := {
	"famille": ["Venus en famille. ", "Sortie avec les enfants. ", ""],
	"ado": ["Venu avec les potes. ", "", "Franchement "],
	"gourmand": ["", "Côté bouffe : "],
	"senior": ["Avec mon épouse. ", "Visite tranquille. ", ""],
	"touriste": ["De passage dans la région. ", "En vacances. ", ""],
}


static func stars_for(happiness: float, complaints: int) -> int:
	var h := happiness - complaints * 4.0
	if h >= 80.0: return 5
	if h >= 62.0: return 4
	if h >= 45.0: return 3
	if h >= 28.0: return 2
	return 1


static func write(v: Visitor) -> Dictionary:
	var complaints: Array = v.complaints()
	var stars := stars_for(v.happiness, complaints.size())
	var fav: String = v.favorite_name()
	var text := ""
	var opener: String = PROFILE_OPENERS.get(v.profile, [""]).pick_random()
	match stars:
		5:
			if fav != "" and randf() < 0.7:
				text = _fav_line(v.profile, fav) + " " + GREAT.pick_random()
			else:
				text = GREAT.pick_random()
			if GameState.rating("beauty") > 70 and randf() < 0.4:
				text += " " + BEAUTY.pick_random()
		4:
			text = _fav_line(v.profile, fav) if fav != "" else OK.pick_random()
			if complaints.is_empty():
				if GameState.rating("clean") > 75 and randf() < 0.5:
					text += " " + CLEAN.pick_random()
			else:
				text += " Seul bémol : %s." % _complaint(complaints)
		3:
			text = OK.pick_random()
			if not complaints.is_empty():
				text = "Sympa mais %s." % _complaint(complaints)
		_:
			if complaints.is_empty():
				text = "On s'est ennuyés. " + BAD.pick_random()
			else:
				var c := _complaint(complaints)
				text = c.substr(0, 1).to_upper() + c.substr(1) + ". "
				if complaints.size() > 1:
					text += "Et " + _complaint(complaints.slice(1)) + ". "
				text += BAD.pick_random()
	return {
		"name": "%s %s." % [FIRST_NAMES.pick_random(), char(65 + randi() % 26)],
		"stars": stars,
		"text": opener + text,
		"profile": v.profile,
		"day": GameState.day,
	}


static func _fav_line(profile: String, fav: String) -> String:
	var pool: Array = FAMILY_FAV if profile == "famille" and randf() < 0.6 else GOOD_FAV
	return pool.pick_random() % fav


static func _complaint(keys: Array) -> String:
	var k: String = keys.pick_random() if keys.size() > 0 else "ennui"
	var opts: Array = COMPLAINT_TEXT.get(k, ["bof"])
	return opts.pick_random()
