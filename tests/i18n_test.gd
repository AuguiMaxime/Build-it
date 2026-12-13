extends Node
## Vérifie la traduction anglaise des textes formatés.
## godot --headless --path . res://tests/i18n_test.tscn

func _ready() -> void:
	var t := PatternTranslation.new(preload("res://scripts/i18n/en_data.gd").DATA, "en")
	var cases := {
		"Bonheur": "Happiness",
		"Montagnes russes déplacé": "Roller coaster moved",
		"Entretien de l'enclos : 48 $/jour (16 cases × 3 $, sol savane)": "Enclosure upkeep: 48 $/day (16 tiles × 3 $, savanna ground)",
		"4 cases · dès 8 $/jour · 300 $": "4 tiles · from 8 $/day · 300 $",
		"Fun +18 · 12 places · 1 600 $": "Fun +18 · 12 seats · 1 600 $",
		"Sol : Savane · 1 case chacun · groupe de 3 · arbres ×2": "Ground: Savanna · 1 tile each · group of 3 · trees ×2",
		"+ Lapin 150 $": "+ Rabbit 150 $",
		"Avoir 8 animaux dans le zoo (15 / 8)": "Have 8 animals in the zoo (15 / 8)",
		"Premiers pas  9/12": "First steps  9/12",
		"Les animaux sont si bien traités qu'un bébé zèbre est né ! Le public accourt : popularité +3.": "The animals are so well cared for that a baby zebra was born! Crowds rush in: popularity +3.",
		"Famille Girard": "The Girard family",
		"Jour 12": "Day 12",
		"150 $ · 3 $/jour · Sol : Prairie · 1 case chacun · groupe de 3 · arbres ×2": "150 $ · 3 $/day · Ground: Meadow · 1 tile each · group of 3 · trees ×2",
	}
	var fails := 0
	for k in cases:
		var got := String(t._get_message(k, &""))
		if got != cases[k]:
			fails += 1
			printerr("ÉCHEC  %s\n   -> %s\n   attendu %s" % [k, got, cases[k]])
	print("I18N OK" if fails == 0 else "I18N : %d échec(s)" % fails)
	get_tree().quit(1 if fails else 0)
