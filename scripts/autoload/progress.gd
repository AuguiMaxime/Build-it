extends Node
## Progression du joueur, conservée entre les parties (user://profile.json) :
## - les tickets d'or gagnés en jouant, dépensés dans la boutique ;
## - les bâtiments débloqués ;
## - les étoiles obtenues dans chaque mission de campagne.
## Retient aussi le mode de la partie en cours (jeu libre ou mission).
## Autoload accessible via `Progress`.

signal tokens_changed(value: int)
signal unlocks_changed

static var PATH := "user://profile.json"

## Cadeau de bienvenue pour un nouveau profil
const WELCOME_TOKENS := 10

## Bâtiments disponibles dès le départ
const STARTER := [
	&"carousel", &"teacups", &"hotdog", &"drinks", &"balloons", &"toilets", &"bench", &"bin",
	&"tree", &"hedge", &"flowers", &"lamp", &"zoo_pen_2", &"zoo_pen_3",
]

## Réglages du joueur (son, vibration)
const DEFAULT_SETTINGS := {"music": 0.6, "sfx": 0.8, "vibration": true, "tutorial_done": false, "day_night": true, "lang": "auto"}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()

var tokens: int = 0
var achievements: Dictionary = {} ## id -> jour obtenu
var unlocked: Dictionary = {} ## id -> true (achetés ou gagnés)
var mission_stars: Dictionary = {} ## id de mission -> 0..3
var tokens_earned_total: int = 0

## Partie en cours : "sandbox" (jeu libre) ou "mission"
var mode := "sandbox"
var mission_id := ""
## true : la prochaine partie repart de zéro (ignore la sauvegarde)
var fresh_start := false


func _ready() -> void:
	load_profile()


# --- Déblocages ------------------------------------------------------------------

func is_unlocked(d: BuildingData) -> bool:
	if is_creative():
		return true
	return STARTER.has(d.id) or unlocked.has(d.id)


## Prix en tickets d'or : grandit avec le coût du bâtiment.
static func price_of(d: BuildingData) -> int:
	return maxi(2, int(round(sqrt(float(d.cost)) / 4.0)))


func is_animal_unlocked(id: StringName) -> bool:
	if is_creative():
		return true
	return Animals.STARTER.has(id) or unlocked.has(Animals.unlock_key(id))


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_profile()


func buy_animal(id: StringName) -> bool:
	var price := Animals.token_price(id)
	if is_animal_unlocked(id) or tokens < price:
		return false
	Sfx.play("unlock")
	tokens -= price
	unlocked[Animals.unlock_key(id)] = true
	save_profile()
	tokens_changed.emit(tokens)
	unlocks_changed.emit()
	return true


func can_buy(d: BuildingData) -> bool:
	return not is_unlocked(d) and tokens >= price_of(d)


func buy(d: BuildingData) -> bool:
	if not can_buy(d):
		return false
	tokens -= price_of(d)
	unlocked[d.id] = true
	Sfx.play("unlock")
	save_profile()
	tokens_changed.emit(tokens)
	unlocks_changed.emit()
	return true


func unlock(id: StringName) -> void:
	if not unlocked.has(id):
		unlocked[id] = true
		save_profile()
		unlocks_changed.emit()


func unlocked_count() -> int:
	var n := 0
	for d in Catalog.all():
		if is_unlocked(d):
			n += 1
	for a in Animals.ORDER:
		if is_animal_unlocked(a):
			n += 1
	return n


func add_tokens(n: int) -> void:
	if n <= 0 or is_creative():
		return
	tokens += n
	tokens_earned_total += n
	save_profile()
	tokens_changed.emit(tokens)


# --- Campagne --------------------------------------------------------------------

func stars_of(id: String) -> int:
	return int(mission_stars.get(id, 0))


## Une mission est jouable si la précédente de la campagne est réussie.
func mission_open(campaign: Dictionary, index: int) -> bool:
	if not campaign_open(campaign):
		return false
	if index == 0:
		return true
	return stars_of(campaign.missions[index - 1].id) > 0


func campaign_open(campaign: Dictionary) -> bool:
	var need: int = campaign.get("stars_needed", 0)
	return total_stars() >= need


func total_stars() -> int:
	var s := 0
	for k in mission_stars:
		s += int(mission_stars[k])
	return s


## Enregistre un résultat. Renvoie les tickets gagnés (seulement pour les étoiles nouvelles).
func record_mission(m: Dictionary, stars: int) -> int:
	var before := stars_of(m.id)
	if stars <= before:
		return 0
	mission_stars[m.id] = stars
	var per_star: int = m.get("tokens", 5)
	var gained := (stars - before) * per_star
	for id in m.get("unlocks", []):
		unlocked[StringName(id)] = true
	add_tokens(gained)
	save_profile()
	unlocks_changed.emit()
	return gained


func current_mission() -> Dictionary:
	return Campaigns.mission(mission_id) if mode == "mission" else {}


## Fichier de sauvegarde de la partie en cours
func save_path() -> String:
	if mode == "creative":
		return SaveGame.CREATIVE_PATH
	return SaveGame.MISSION_PATH if mode == "mission" else SaveGame.PATH


func start_sandbox(fresh: bool) -> void:
	mode = "sandbox"
	mission_id = ""
	fresh_start = fresh


## Bac à sable : argent illimité, tout débloqué, pas de tickets ni de succès
func start_creative(fresh: bool) -> void:
	mode = "creative"
	mission_id = ""
	fresh_start = fresh


func is_creative() -> bool:
	return mode == "creative"


func start_mission(id: String, fresh: bool) -> void:
	mode = "mission"
	mission_id = id
	fresh_start = fresh


# --- Fichier -----------------------------------------------------------------------

func save_profile() -> void:
	var data := {
		"tokens": tokens,
		"tokens_total": tokens_earned_total,
		"unlocked": unlocked.keys().map(func(k): return String(k)),
		"stars": mission_stars,
		"settings": settings,
		"achievements": achievements,
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_profile() -> void:
	tokens = 0
	tokens_earned_total = 0
	unlocked = {}
	mission_stars = {}
	settings = DEFAULT_SETTINGS.duplicate()
	achievements = {}
	if not FileAccess.file_exists(PATH):
		tokens = WELCOME_TOKENS
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	tokens = int(data.get("tokens", 0))
	tokens_earned_total = int(data.get("tokens_total", tokens))
	for id in data.get("unlocked", []):
		unlocked[StringName(id)] = true
	var ac = data.get("achievements", {})
	if typeof(ac) == TYPE_DICTIONARY:
		achievements = ac
	var se = data.get("settings", {})
	if typeof(se) == TYPE_DICTIONARY:
		for k in se:
			settings[k] = se[k]
	var st = data.get("stars", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			mission_stars[String(k)] = int(st[k])


func reset_profile() -> void:
	achievements = {}
	tokens = 0
	tokens_earned_total = 0
	unlocked = {}
	mission_stars = {}
	save_profile()
	tokens_changed.emit(tokens)
	unlocks_changed.emit()
