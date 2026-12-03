class_name Achievements
extends RefCounted
## Succès : des défis à travers toutes les parties, qui rapportent des tickets d'or.
## Vérifiés régulièrement pendant la partie (main.gd), gardés dans le profil.

static func all() -> Array:
	return [
		{"id": "first_ride", "name": "Premier tour de manège", "desc": "Construire une attraction", "tokens": 2,
			"check": func(w: IsoWorld) -> bool: return _count(w, BuildingData.Kind.RIDE) >= 1},
		{"id": "visitors_50", "name": "Ça se remplit", "desc": "50 visiteurs en même temps", "tokens": 3,
			"check": func(_w: IsoWorld) -> bool: return GameState.visitors_in_park >= 50},
		{"id": "visitors_150", "name": "Foule des grands jours", "desc": "150 visiteurs en même temps", "tokens": 6,
			"check": func(_w: IsoWorld) -> bool: return GameState.visitors_in_park >= 150},
		{"id": "visitors_300", "name": "Complet !", "desc": "300 visiteurs en même temps", "tokens": 12,
			"check": func(_w: IsoWorld) -> bool: return GameState.visitors_in_park >= 300},
		{"id": "money_50k", "name": "Bas de laine", "desc": "Avoir 50 000 $ en caisse", "tokens": 5,
			"check": func(_w: IsoWorld) -> bool: return GameState.money >= 50000},
		{"id": "money_500k", "name": "Magnat des loisirs", "desc": "Avoir 500 000 $ en caisse", "tokens": 15,
			"check": func(_w: IsoWorld) -> bool: return GameState.money >= 500000},
		{"id": "stars_4", "name": "Parc reconnu", "desc": "Atteindre 4 étoiles", "tokens": 5,
			"check": func(_w: IsoWorld) -> bool: return GameState.stars() >= 4.0},
		{"id": "stars_5", "name": "Cinq étoiles", "desc": "Atteindre 5 étoiles", "tokens": 12,
			"check": func(_w: IsoWorld) -> bool: return GameState.stars() >= 5.0},
		{"id": "thrill", "name": "Sensations fortes", "desc": "Construire une attraction à sensations", "tokens": 3,
			"check": func(w: IsoWorld) -> bool: return _count_cat(w, BuildingData.Category.THRILL) >= 1},
		{"id": "zoo_first", "name": "Premier pensionnaire", "desc": "Mettre un animal dans un enclos", "tokens": 3,
			"check": func(w: IsoWorld) -> bool: return w.animal_count() >= 1},
		{"id": "zoo_20", "name": "Arche de Noé", "desc": "20 animaux dans le zoo", "tokens": 8,
			"check": func(w: IsoWorld) -> bool: return w.animal_count() >= 20},
		{"id": "zoo_happy", "name": "Ami des bêtes", "desc": "10 animaux avec un bien-être moyen de 90 %", "tokens": 8,
			"check": func(w: IsoWorld) -> bool: return w.animal_count() >= 10 and w.average_welfare() >= 90.0},
		{"id": "land_6", "name": "Propriétaire terrien", "desc": "Posséder 10 parcelles", "tokens": 6,
			"check": func(w: IsoWorld) -> bool: return w.owned_chunks.size() >= 10},
		{"id": "buildings_100", "name": "Bâtisseur", "desc": "100 constructions dans un parc", "tokens": 6,
			"check": func(w: IsoWorld) -> bool: return _count_built(w) >= 100},
		{"id": "reviews_100", "name": "On parle de nous", "desc": "Recevoir 100 avis", "tokens": 4,
			"check": func(_w: IsoWorld) -> bool: return GameState.review_count >= 100},
		{"id": "reviews_45", "name": "Avis dithyrambiques", "desc": "Note des avis à 4,5 (50 avis min.)", "tokens": 8,
			"check": func(_w: IsoWorld) -> bool: return GameState.review_count >= 50 and GameState.review_score() >= 4.5},
		{"id": "day_50", "name": "Fidèle au poste", "desc": "Atteindre le jour 50 d'une partie", "tokens": 6,
			"check": func(_w: IsoWorld) -> bool: return GameState.day >= 50},
		{"id": "campaign_1", "name": "Diplômé", "desc": "Terminer la campagne Premiers pas", "tokens": 6,
			"check": func(_w: IsoWorld) -> bool: return _campaign_done(0)},
		{"id": "campaign_all", "name": "Directeur légendaire", "desc": "Terminer toutes les campagnes", "tokens": 25,
			"check": func(_w: IsoWorld) -> bool: return _campaign_done(0) and _campaign_done(1) and _campaign_done(2)},
		{"id": "three_stars", "name": "Perfectionniste", "desc": "3 étoiles dans 6 missions", "tokens": 10,
			"check": func(_w: IsoWorld) -> bool: return Progress.mission_stars.values().count(3) >= 6},
	]


static func _count(w: IsoWorld, kind: BuildingData.Kind) -> int:
	var n := 0
	for b in w.buildings:
		if b.data.kind == kind and not b.data.is_enclosure() and not b.natural:
			n += 1
	return n


static func _count_cat(w: IsoWorld, cat: BuildingData.Category) -> int:
	var n := 0
	for b in w.buildings:
		if b.data.category == cat:
			n += 1
	return n


static func _count_built(w: IsoWorld) -> int:
	var n := 0
	for b in w.buildings:
		if not b.natural:
			n += 1
	return n


static func _campaign_done(i: int) -> bool:
	var c: Dictionary = Campaigns.all()[i]
	for m in c.missions:
		if Progress.stars_of(m.id) == 0:
			return false
	return true
