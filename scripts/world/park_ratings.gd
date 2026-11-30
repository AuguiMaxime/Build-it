class_name ParkRatings
extends RefCounted
## Jauges du parc (0..100). Chaque catégorie de bâtiment en remplit une.
## Principe : offre (débit des bâtiments) comparée à la demande (nb de visiteurs).
## La popularité est la moyenne pondérée des jauges.

const GAUGES := {
	"fun": {"label": "Divertissement", "icon": "", "weight": 0.22,
		"help": "Attractions : nombre de places et attrait. Fait venir le public."},
	"variety": {"label": "Variété", "icon": "", "weight": 0.08,
		"help": "Attractions différentes, familiales ET à sensations, commerces variés."},
	"food": {"label": "Restauration", "icon": "", "weight": 0.10,
		"help": "Stands de nourriture par rapport au nombre de visiteurs."},
	"drink": {"label": "Boissons", "icon": "", "weight": 0.08,
		"help": "Stands de boissons par rapport au nombre de visiteurs."},
	"comfort": {"label": "Confort", "icon": "", "weight": 0.10,
		"help": "Toilettes, bancs et infirmerie."},
	"clean": {"label": "Propreté", "icon": "", "weight": 0.10,
		"help": "Déchets par terre, poubelles le long des chemins, agents d'entretien."},
	"beauty": {"label": "Beauté", "icon": "", "weight": 0.08,
		"help": "Décor (arbres, fleurs, fontaines...) par rapport à la taille du parc."},
	"reliability": {"label": "Fiabilité", "icon": "", "weight": 0.08,
		"help": "État moyen des attractions. Les mécaniciens l'entretiennent."},
	"shops": {"label": "Boutiques", "icon": "", "weight": 0.04,
		"help": "Boutiques de souvenirs, ballons... Source d'argent en plus."},
	"happy": {"label": "Satisfaction", "icon": "", "weight": 0.12,
		"help": "Bonheur moyen des visiteurs qui repartent."},
}

const GOOD := 70.0
const OK := 45.0


static func color_for(v: float) -> Color:
	if v >= GOOD:
		return Color("2ecc71")
	if v >= OK:
		return Color("feca57")
	return Color("ff6b6b")


## Calcule toutes les jauges + les conseils. Renvoie {"values": {}, "advice": [], "appeal": float}
static func compute(world: IsoWorld) -> Dictionary:
	var v := float(maxi(15, GameState.visitors_in_park))
	var ride_thr := 0.0
	var appeal := 0.0
	var ride_ids := {}
	var has_family := false
	var has_thrill := false
	var has_zoo := false
	var food_thr := 0.0
	var drink_thr := 0.0
	var toilet_thr := 0.0
	var rest_thr := 0.0
	var shop_thr := 0.0
	var shop_cats := {}
	var decor := 0.0
	var cond_sum := 0.0
	var cond_n := 0
	var broken := 0
	var bins: Array[Building] = []

	for b in world.buildings:
		var d := b.data
		var thr := b.throughput()
		match d.category:
			BuildingData.Category.FAMILY, BuildingData.Category.THRILL, BuildingData.Category.ZOO:
				if not b.broken:
					ride_thr += thr
				appeal += b.appeal() * (0.5 if ride_ids.has(d.id) else 1.0)
				ride_ids[d.id] = true
				has_family = has_family or d.category == BuildingData.Category.FAMILY
				has_thrill = has_thrill or d.category == BuildingData.Category.THRILL
				has_zoo = has_zoo or d.category == BuildingData.Category.ZOO
			BuildingData.Category.SHOP:
				shop_thr += thr
				shop_cats[d.category] = true
			BuildingData.Category.DECOR:
				# La nature sauvage embellit un peu, seulement sur notre terrain
				if b.natural:
					if world.is_owned(b.origin):
						decor += b.appeal() * 0.3
				else:
					decor += b.appeal()
		if d.category in [BuildingData.Category.FOOD, BuildingData.Category.DRINK]:
			shop_cats[d.category] = true
		food_thr += thr * maxf(0.0, d.hunger_relief) / 60.0
		drink_thr += thr * maxf(0.0, d.thirst_relief) / 70.0
		if d.kind == BuildingData.Kind.SERVICE:
			toilet_thr += thr * maxf(0.0, d.bladder_relief) / 100.0
			rest_thr += thr * maxf(0.0, d.fatigue_relief) / 50.0
		if d.bin_radius > 0:
			bins.append(b)
		if b.can_break():
			cond_sum += b.condition
			cond_n += 1
			if b.broken:
				broken += 1

	var paths := world.path_cells()
	var n_paths := maxi(1, paths.size())

	var values := {}
	# Divertissement : places disponibles + attrait global
	var cov := ride_thr / (v / 35.0)
	values.fun = 100.0 * (0.5 * minf(1.0, cov) + 0.5 * minf(1.0, appeal / (30.0 + v * 0.6)))
	values.variety = minf(100.0, ride_ids.size() * 10.0 + (10.0 if has_family else 0.0)
		+ (15.0 if has_thrill else 0.0) + (10.0 if has_zoo else 0.0) + shop_cats.size() * 5.0)
	values.food = 100.0 * minf(1.0, food_thr / (v / 70.0))
	values.drink = 100.0 * minf(1.0, drink_thr / (v / 60.0))
	var toilet_cov := minf(1.0, toilet_thr / (v / 90.0))
	var rest_cov := minf(1.0, rest_thr / (v / 50.0))
	values.comfort = 100.0 * (0.6 * toilet_cov + 0.4 * rest_cov)
	var covered := 0
	for c in paths:
		for b in bins:
			var r := b.data.bin_radius
			if absi(c.x - b.origin.x) <= r and absi(c.y - b.origin.y) <= r:
				covered += 1
				break
	var bin_cov := float(covered) / n_paths
	values.clean = 0.6 * GameState.cleanliness + 40.0 * bin_cov
	values.beauty = 100.0 * minf(1.0, decor / (n_paths * 2.0))
	values.reliability = 100.0 if cond_n == 0 else clampf(cond_sum / cond_n - broken * 20.0, 0.0, 100.0)
	values.shops = 100.0 * minf(1.0, shop_thr / (v / 120.0))
	values.happy = GameState.avg_happiness
	for k in values:
		values[k] = clampf(values[k], 0.0, 100.0)

	# --- Conseils : ce qui manque ---
	var advice: Array = []
	var deficit := func(supply: float, demand: float, per_unit: float) -> int:
		return maxi(1, ceili((demand - supply) / per_unit))
	if world.buildings.is_empty() or ride_ids.is_empty():
		advice.append({"gauge": "fun", "text": "Construisez une première attraction (onglet Familial)."})
	elif values.fun < OK:
		if cov < 1.0:
			advice.append({"gauge": "fun", "text": "Pas assez de places dans les attractions : ~%d manège(s) de plus." % deficit.call(ride_thr, v / 35.0, 0.86)})
		else:
			advice.append({"gauge": "fun", "text": "Attractions trop peu attirantes : visez plus gros (grande roue, sensations)."})
	if values.food < GOOD:
		advice.append({"gauge": "food", "text": "Les visiteurs ont faim : ~%d stand(s) de nourriture de plus." % deficit.call(food_thr, v / 70.0, 0.28)})
	if values.drink < GOOD:
		advice.append({"gauge": "drink", "text": "Les visiteurs ont soif : ~%d stand(s) de boissons de plus." % deficit.call(drink_thr, v / 60.0, 0.33)})
	if toilet_cov < 0.8:
		advice.append({"gauge": "comfort", "text": "Il manque ~%d toilettes." % deficit.call(toilet_thr, v / 90.0, 0.5)})
	if rest_cov < 0.8:
		advice.append({"gauge": "comfort", "text": "Ajoutez des bancs (~%d) pour que les visiteurs se reposent." % deficit.call(rest_thr, v / 50.0, 0.29)})
	if bin_cov < 0.7 and n_paths > 8:
		advice.append({"gauge": "clean", "text": "%d %% des allées n'ont pas de poubelle à proximité." % int(100 - bin_cov * 100)})
	if GameState.cleanliness < 70.0:
		advice.append({"gauge": "clean", "text": "Le parc est sale : embauchez des agents d'entretien."})
	if values.beauty < OK:
		advice.append({"gauge": "beauty", "text": "Parc trop nu : plantez ~%d arbres ou fleurs." % maxi(1, ceili((n_paths * 2.0 - decor) / 5.0))})
	if values.variety < OK and not ride_ids.is_empty():
		advice.append({"gauge": "variety", "text": "Variez les plaisirs : %s" % ("une attraction à sensations !" if not has_thrill else "un nouveau type d'attraction.")})
	if broken > 0:
		advice.append({"gauge": "reliability", "text": "%d attraction(s) en panne : mécanicien ou réparation." % broken})
	elif values.reliability < GOOD and cond_n > 0:
		advice.append({"gauge": "reliability", "text": "Attractions usées : embauchez un mécanicien."})
	if values.shops < OK and GameState.visitors_in_park > 20:
		advice.append({"gauge": "shops", "text": "Ouvrez des boutiques (ballons, souvenirs) : de l'argent en plus."})
	for b in world.buildings:
		if b.data.is_enclosure() and b.welfare < 65.0:
			var missing: PackedStringArray = []
			for k in b.data.needs:
				if b.needs_met.get(k, 1.0) < 0.99:
					missing.append(BuildingData.NEEDS[k].label.to_lower())
			if not missing.is_empty():
				advice.append({"gauge": "happy", "text": "%s : il manque %s." % [b.data.display_name, ", ".join(missing)]})
				break
	if advice.is_empty():
		advice.append({"gauge": "happy", "text": "Votre parc est stable et tourne tout seul ! Pour grandir : achetez du terrain et construisez des attractions plus grandes."})
	# Les jauges les plus basses d'abord
	advice.sort_custom(func(a, b): return values[a.gauge] < values[b.gauge])
	return {"values": values, "advice": advice, "appeal": appeal}


static func popularity_from(values: Dictionary) -> float:
	var t := 0.0
	for k in GAUGES:
		t += GAUGES[k].weight * values.get(k, 0.0)
	return t


## Prix d'entrée que les visiteurs trouvent juste, selon la qualité du parc.
static func fair_entry_fee(values: Dictionary) -> int:
	return int(round(4.0 + values.get("fun", 0.0) * 0.12 + values.get("variety", 0.0) * 0.04 + values.get("beauty", 0.0) * 0.03))
