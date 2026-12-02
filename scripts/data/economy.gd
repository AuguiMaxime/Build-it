class_name Economy
extends RefCounted
## Règles économiques du jeu, regroupées ici pour l'équilibrage.
##
## Le principe : un bâtiment doit se rembourser en 12 à 15 jours de jeu dans un parc
## correctement géré. Pour ça :
## - les recettes d'un parc équilibré valent environ 8 à 9 % de sa valeur par jour
##   (entrées + commerces) ;
## - ses coûts fixes (entretien, salaires, nourriture) valent environ 2 % de sa valeur
##   par jour ;
## - il reste donc 6 à 7 % par jour à réinvestir : le parc grandit vite au début, puis
##   ralentit quand les visiteurs plafonnent. Il faut alors acheter du terrain et des
##   attractions plus chères pour continuer.
## Un parc mal géré (entrée gratuite, trop de personnel, aucun commerce, animaux
## affamés...) perd de l'argent chaque jour et finit en faillite (voir GameState).
## tests/balance_test.gd vérifie ces courbes avec un joueur automatique.

## Entretien quotidien, en part du prix de construction
const UPKEEP_RIDE := 0.02
const UPKEEP_SHOP := 0.018
const UPKEEP_DECOR := 0.008

## Prix d'entrée « juste » : socle + qualité du parc + taille de l'offre d'attractions
const FEE_BASE := 4.0
const FEE_PER_FUN := 0.1 ## par point de jauge Divertissement
const FEE_PER_VARIETY := 0.04
const FEE_PER_BEAUTY := 0.03
const FEE_PER_SQRT_APPEAL := 0.9 ## × racine de l'attrait total des attractions
const MAX_FEE := 90


static func ride_upkeep(cost: int) -> int:
	return int(cost * UPKEEP_RIDE)


static func shop_upkeep(cost: int) -> int:
	return maxi(0, int(cost * UPKEEP_SHOP))


static func decor_upkeep(cost: int) -> int:
	return int(cost * UPKEEP_DECOR)


static func fair_entry_fee(values: Dictionary, ride_appeal: float) -> int:
	return int(round(FEE_BASE + values.get("fun", 0.0) * FEE_PER_FUN + values.get("variety", 0.0) * FEE_PER_VARIETY
		+ values.get("beauty", 0.0) * FEE_PER_BEAUTY + sqrt(maxf(0.0, ride_appeal)) * FEE_PER_SQRT_APPEAL))
