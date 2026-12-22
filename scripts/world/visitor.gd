class_name Visitor
extends Node2D
## Un visiteur : il a un profil (famille, ado, gourmand, senior, touriste) qui change
## ses besoins et ses goûts. Il choisit où aller, fait la queue, achète, salit (ou pas),
## se plaint, puis repart en laissant parfois un avis.

enum State { IDLE, WALKING, QUEUED, RIDING, LEAVING }

const SPEED := 42.0 ## px/s
const MAX_STAY := 320.0 ## durée de visite max (s de jeu)
const NEED_DISCOMFORT := 70.0 ## au-dessus, le besoin fait baisser le bonheur
const NEED_COMPLAIN := 90.0 ## au-dessus, le visiteur se plaint
const REVIEW_CHANCE := 0.2 ## un visiteur sur 5 laisse un avis

## Vitesse de base des besoins (par seconde de jeu)
const BASE_RATES := {"hunger": 0.65, "thirst": 0.5, "bladder": 0.5, "fatigue": 0.45}
const NEED_COMPLAINT := {"hunger": "faim", "thirst": "soif", "bladder": "toilettes", "fatigue": "fatigue"}

## Profils : multiplicateurs de besoins, goûts, budget, fréquence d'apparition
const PROFILES := {
	"famille": {"label": "Famille", "weight": 3.0, "color": Color("74b9ff"),
		"rates": {"hunger": 1.0, "thirst": 0.9, "bladder": 1.3, "fatigue": 1.3},
		"family": 1.6, "thrill": 0.4, "shop": 1.3, "cash": 1.2},
	"ado": {"label": "Ado", "weight": 2.0, "color": Color("ff7675"),
		"rates": {"hunger": 1.2, "thirst": 1.1, "bladder": 0.7, "fatigue": 0.5},
		"family": 0.6, "thrill": 2.0, "shop": 0.7, "cash": 0.7},
	"gourmand": {"label": "Gourmand", "weight": 1.5, "color": Color("fdcb6e"),
		"rates": {"hunger": 1.9, "thirst": 1.0, "bladder": 1.0, "fatigue": 0.9},
		"family": 1.0, "thrill": 0.9, "shop": 0.8, "cash": 1.1},
	"senior": {"label": "Senior", "weight": 1.2, "color": Color("dfe6e9"),
		"rates": {"hunger": 0.8, "thirst": 0.8, "bladder": 1.6, "fatigue": 1.7},
		"family": 1.3, "thrill": 0.15, "shop": 1.1, "cash": 1.4, "beauty": true},
	"touriste": {"label": "Touriste", "weight": 1.2, "color": Color("a29bfe"),
		"rates": {"hunger": 1.0, "thirst": 1.0, "bladder": 1.0, "fatigue": 1.1},
		"family": 1.1, "thrill": 1.0, "shop": 2.2, "cash": 1.7, "beauty": true},
}

## Prénoms tirés au hasard (affichés quand on inspecte un visiteur)
const FIRST_NAMES := ["Léa", "Hugo", "Chloé", "Lucas", "Emma", "Nathan", "Jade", "Louis", "Inès", "Gabriel",
	"Manon", "Arthur", "Camille", "Jules", "Sarah", "Raphaël", "Zoé", "Adam", "Lina", "Tom", "Alice", "Noah",
	"Rose", "Ethan", "Anna", "Paul", "Mila", "Sacha", "Eva", "Léo", "Yanis", "Nina", "Marius", "Lou", "Théo"]
const LAST_NAMES := ["Martin", "Bernard", "Dubois", "Thomas", "Robert", "Richard", "Petit", "Durand", "Leroy",
	"Moreau", "Simon", "Laurent", "Lefebvre", "Michel", "Garcia", "Roux", "Fournier", "Girard", "Bonnet", "Mercier"]
## Intensité supportée (sur 10) : [minimum souhaité, maximum toléré] selon le profil
const INTENSITY_RANGE := {
	"famille": [0.0, 5.0], "ado": [4.0, 10.0], "gourmand": [1.0, 7.0], "senior": [0.0, 3.5], "touriste": [1.0, 7.0],
}
const NAUSEA_SICK := 65.0 ## au-dessus, le visiteur est malade
const MAX_THOUGHTS := 6

## Hauteur du relief sous le personnage (lissée)
var _lift := 0.0
var world: IsoWorld
var state: State = State.IDLE
var cell: Vector2i
var profile: String = "famille"
var cash: int
var happiness: float = 60.0 ## 0..100
var visitor_name := ""
var nausea := 0.0 ## 0..100
var min_intensity := 0.0
var max_intensity := 5.0
## Dernières pensées : [{text, good}]
var thoughts: Array = []
var selected := false
var _thought_once: Dictionary = {}
var needs := {"hunger": 0.0, "thirst": 0.0, "bladder": 0.0, "fatigue": 0.0} ## 0..100
var target: Building
var has_trash := false

var _rates := {}
var _path: PackedVector2Array
var _path_idx := 0
var _target_cell: Vector2i
var _patience := 0.0
var _entertained := 0.0
var _ent_check := 0.0
var _stay := 0.0
var _max_stay := MAX_STAY
var _think := 0.0
var _trash_timer := 0.0
var _visited: Dictionary = {} ## id -> nb de fois
var _complained: Dictionary = {}
var _offset: Vector2
var _shirt: Color
## Apparence (purement visuelle)
var _look: Dictionary
var _kid_look: Dictionary
var _dir := Vector2(1, 1)
var _phase := 0.0
var _moving := false
var _last_pos := Vector2.ZERO


func setup(w: IsoWorld, start: Vector2i) -> void:
	world = w
	cell = start
	profile = _pick_profile()
	var p: Dictionary = PROFILES[profile]
	var first: String = FIRST_NAMES[randi() % FIRST_NAMES.size()]
	var last: String = LAST_NAMES[randi() % LAST_NAMES.size()]
	visitor_name = ("Famille %s" % last) if profile == "famille" else "%s %s." % [first, last.substr(0, 1)]
	var ir: Array = INTENSITY_RANGE[profile]
	min_intensity = maxf(0.0, ir[0] + randf_range(-1.0, 1.0))
	max_intensity = clampf(ir[1] + randf_range(-1.5, 1.0), min_intensity + 2.0, 10.0)
	cash = int(randi_range(40, 150) * p.cash)
	for k in needs:
		needs[k] = randf_range(0.0, 30.0)
		# Chacun est différent : ±35 % autour de son profil
		_rates[k] = BASE_RATES[k] * p.rates[k] * randf_range(0.65, 1.35)
	_rates.thirst *= GameState.thirst_factor()
	_max_stay = randf_range(0.45, 1.0) * MAX_STAY
	_offset = Vector2(randf_range(-8, 8), randf_range(-3, 3))
	_shirt = Color(p.color).lerp(Color.from_hsv(randf(), 0.6, 0.9), 0.4)
	_make_look()
	position = world.cell_center(cell) + _offset
	var over := GameState.effective_entry_fee() - GameState.fair_entry_fee()
	if GameState.campaign_active("gratuit") > 0:
		think("Entrée gratuite aujourd'hui, génial !", true)
	elif over > 0:
		happiness -= over * 1.5
		complain_once("entree")
	elif GameState.effective_entry_fee() <= GameState.fair_entry_fee() * 0.6:
		think("Quelle entrée bon marché !", true)
	else:
		think("Vivement les attractions !", true)


static func _pick_profile() -> String:
	var total := 0.0
	for k in PROFILES:
		total += PROFILES[k].weight
	var r := randf() * total
	for k in PROFILES:
		r -= PROFILES[k].weight
		if r <= 0.0:
			return k
	return "famille"


func _process(delta: float) -> void:
	_lift = move_toward(_lift, world.lift_at(position), delta * 90.0)
	_stay += delta
	if state != State.RIDING:
		var walking := state == State.WALKING or state == State.LEAVING
		for k in needs:
			var rate: float = _rates[k] * (1.5 if k == "fatigue" and walking else 1.0)
			needs[k] = minf(100.0, needs[k] + delta * rate)
			if needs[k] > NEED_DISCOMFORT:
				happiness -= delta * 0.5
			if needs[k] > NEED_COMPLAIN:
				complain_once(NEED_COMPLAINT[k])
		happiness -= delta * 0.18 # l'ennui guette
		# Les amateurs de beaux parcs apprécient le décor en se promenant
		if PROFILES[profile].get("beauty", false) and walking:
			happiness += delta * GameState.rating("beauty") / 100.0 * 0.4
	happiness = clampf(happiness, 0.0, 100.0)
	nausea = maxf(0.0, nausea - delta * 1.5)
	if happiness > 88.0:
		think_once("great", "Ce parc est génial !", true)

	if has_trash and state != State.RIDING and state != State.QUEUED:
		_trash_timer -= delta
		if _trash_timer <= 0.0:
			has_trash = false
			world.add_litter(cell)

	match state:
		State.IDLE:
			_think -= delta
			if _think <= 0.0:
				_choose_next()
		State.WALKING, State.LEAVING:
			_walk(delta)
		State.QUEUED:
			if _entertained > 0.0:
				# Une mascotte fait patienter la file
				_entertained -= delta
				_patience -= delta * 0.4
				happiness += delta * 0.3
			else:
				_patience -= delta
				happiness -= delta * 0.5
			_ent_check -= delta
			if _ent_check <= 0.0:
				_ent_check = 1.0
				if world.entertainer_near(cell, 4):
					if _entertained <= 0.0:
						think_once("mascotte", "La mascotte est trop drôle !", true)
					_entertained = 1.2
			if _patience <= 0.0 or not is_instance_valid(target):
				if is_instance_valid(target):
					target.leave_queue(self)
				happiness -= 5.0
				complain_once("file")
				_go_idle()

	if state == State.IDLE or state == State.WALKING:
		if happiness < 12.0 or _stay > _max_stay or cash <= 1:
			_leave()
	_update_anim(delta)
	queue_redraw()


func complain_once(key: String) -> void:
	if not _complained.has(key):
		_complained[key] = true
		GameState.complain(key)
		think(GameState.COMPLAINT_LABELS.get(key, key), false)


## Ajoute une pensée (visible quand on inspecte le visiteur)
func think(text: String, good: bool) -> void:
	thoughts.push_front({"text": text, "good": good})
	if thoughts.size() > MAX_THOUGHTS:
		thoughts.pop_back()


func think_once(key: String, text: String, good: bool) -> void:
	if not _thought_once.has(key):
		_thought_once[key] = true
		think(text, good)


func profile_label() -> String:
	return PROFILES[profile].label


## Phrase d'humeur générale
func mood_text() -> String:
	if happiness >= 80: return "Ravi"
	if happiness >= 60: return "Content"
	if happiness >= 40: return "Mitigé"
	if happiness >= 20: return "Mécontent"
	return "Furieux"


func state_text() -> String:
	match state:
		State.WALKING:
			return "Se dirige vers %s" % target.data.display_name if is_instance_valid(target) else "Se promène"
		State.QUEUED:
			return "Fait la queue pour %s" % target.data.display_name if is_instance_valid(target) else "Fait la queue"
		State.RIDING:
			return "Profite de %s" % target.data.display_name if is_instance_valid(target) else "Occupé"
		State.LEAVING:
			return "Rentre chez lui"
	return "Réfléchit à la suite"


func complaints() -> Array:
	return _complained.keys()


## Nom de l'attraction ou boutique la plus fréquentée (pour son avis)
func favorite_name() -> String:
	var best := ""
	var best_n := 0
	for id in _visited:
		var d := Catalog.get_by_id(id)
		if d and (d.is_ride() or d.category == BuildingData.Category.SHOP) and _visited[id] > best_n:
			best_n = _visited[id]
			best = d.display_name
	return best


func _walk(delta: float) -> void:
	if _path_idx >= _path.size():
		_arrived()
		return
	var goal := _path[_path_idx] + _offset
	var step := SPEED * delta
	if position.distance_to(goal) <= step:
		position = goal
		cell = world.world_to_cell(_path[_path_idx])
		_path_idx += 1
		# Le chemin a pu être détruit sous nos pieds.
		if not world.is_walkable(cell):
			_despawn()
			return
		_on_step()
	else:
		position = position.move_toward(goal, step)


## À chaque case : saleté, poubelles.
func _on_step() -> void:
	var litter := world.litter_at(cell)
	if litter > 0:
		happiness -= 0.6 * litter
		if litter >= 2:
			complain_once("sale")
	if has_trash and world.bin_near(cell):
		has_trash = false
	# Un visiteur furieux peut casser un banc, une poubelle, une lampe...
	if happiness < 30.0 and randf() < 0.05 and not world.security_near(cell):
		var b := world.vandal_target(cell)
		if b != null:
			b.vandalize()
			happiness += 5.0
			think("J'ai cassé un truc, ce parc est nul !", false)
			GameState.notify.emit("Vandalisme : %s cassé" % b.data.display_name)


func _arrived() -> void:
	if state == State.LEAVING:
		_despawn()
		return
	if not is_instance_valid(target):
		_go_idle()
		return
	if target.try_enqueue(self):
		state = State.QUEUED
		_patience = 20.0 + randf() * 15.0
	else:
		happiness -= 4.0
		if target.broken:
			complain_once("panne")
		_go_idle()


## Intérêt pour un bâtiment (0 = aucun).
func _score(b: Building) -> float:
	if not b.is_open() or b.is_queue_full():
		return 0.0
	var d := b.data
	if b.ticket_price > cash:
		if d.is_ride() or d.category == BuildingData.Category.SHOP:
			think_once("poor", "Je n'ai plus assez d'argent", false)
		return 0.0
	# Attractions : chacun a ses limites d'intensité
	if d.intensity > 0.0:
		if d.intensity > max_intensity + 0.5:
			think_once("int_" + String(d.id), "« %s » est bien trop intense pour moi" % d.display_name, false)
			return 0.0
		if d.intensity < min_intensity - 1.0:
			think_once("gentle_" + String(d.id), "« %s », c'est pour les bébés" % d.display_name, false)
	var p: Dictionary = PROFILES[profile]
	var need_score: float = (needs.hunger * maxf(0.0, d.hunger_relief)
		+ needs.thirst * maxf(0.0, d.thirst_relief)
		+ needs.bladder * maxf(0.0, d.bladder_relief)
		+ needs.fatigue * maxf(0.0, d.fatigue_relief)) / 80.0
	var fun := 0.0
	var urgent: float = needs.values().max()
	if d.is_ride():
		var taste: float = p.thrill if d.category == BuildingData.Category.THRILL else p.family
		fun = b.appeal() * taste / (1.0 + _visited.get(d.id, 0) * 1.5) * (1.0 - urgent / 200.0)
		if d.intensity > 0.0:
			fun *= 0.7 + d.excitement * 0.06
			if d.intensity < min_intensity - 1.0:
				fun *= 0.3
			# Après une nausée, on évite les manèges qui secouent
			fun *= 1.0 - clampf(nausea / 100.0 * d.nausea / 10.0 * 1.5, 0.0, 0.9)
	elif d.category == BuildingData.Category.SHOP:
		# Envie d'achat : selon le profil et l'argent qu'il reste
		fun = b.appeal() * 0.7 * p.shop * clampf(cash / 60.0, 0.2, 1.5) / (1.0 + _visited.get(d.id, 0) * 3.0)
		fun *= (1.0 - urgent / 150.0)
		if d.id == &"photo":
			fun *= 0.5 + GameState.rating("beauty") / 100.0
	var s: float = fun + need_score
	if s <= 0.0:
		return 0.0
	return s * b.value_factor() * randf_range(0.6, 1.4)


func _choose_next() -> void:
	var best: Building = null
	var best_score := 0.0
	var best_path := PackedVector2Array()
	var best_cell := cell
	for b in world.buildings:
		var score := _score(b)
		if score <= best_score:
			continue
		# Accès accessible le plus proche
		for ac in world.access_cells(b):
			var p := world.find_path(cell, ac)
			if not p.is_empty():
				best = b
				best_score = score
				best_path = p
				best_cell = ac
				break
	if best == null:
		# Rien à faire : on flâne un peu, puis on s'ennuie.
		happiness -= 3.0
		complain_once("ennui")
		_think = 3.0
		return
	target = best
	_target_cell = best_cell
	_follow(best_path)
	state = State.WALKING


func _follow(p: PackedVector2Array) -> void:
	_path = p
	_path_idx = 0


func _go_idle() -> void:
	target = null
	state = State.IDLE
	_think = randf_range(0.5, 2.0)


func _leave() -> void:
	think("Il est temps de rentrer", happiness >= 50.0)
	if is_instance_valid(target) and state == State.QUEUED:
		target.leave_queue(self)
	target = null
	var p := world.find_path(cell, world.entrance_cell)
	if p.is_empty():
		_despawn()
		return
	_follow(p)
	state = State.LEAVING


func _despawn() -> void:
	GameState.visitor_left(happiness)
	if randf() < REVIEW_CHANCE:
		GameState.add_review(ReviewWriter.write(self))
	queue_free()


# --- Appelés par Building ---------------------------------------------------------

func pay(amount: int) -> bool:
	if amount > cash:
		return false
	cash -= amount
	return true


func on_boarded(_b: Building) -> void:
	state = State.RIDING
	visible = false


func on_rejected() -> void:
	happiness -= 3.0
	_go_idle()


func on_ride_finished(b: Building) -> void:
	visible = true
	var d := b.data
	happiness += b.appeal()
	_after_ride_feelings(b)
	if d.is_enclosure() and b.welfare < 45.0:
		happiness -= 6.0
		complain_once("animaux")
	needs.hunger = clampf(needs.hunger - d.hunger_relief, 0.0, 100.0)
	needs.thirst = clampf(needs.thirst - d.thirst_relief, 0.0, 100.0)
	needs.bladder = clampf(needs.bladder - d.bladder_relief, 0.0, 100.0)
	needs.fatigue = clampf(needs.fatigue - d.fatigue_relief, 0.0, 100.0)
	# Soulager un besoin pressant fait vraiment plaisir
	happiness += (maxf(0.0, d.hunger_relief) + maxf(0.0, d.thirst_relief) + maxf(0.0, d.bladder_relief) + maxf(0.0, d.fatigue_relief)) * 0.08
	if d.leaves_trash:
		has_trash = true
		_trash_timer = randf_range(4.0, 12.0)
	_visited[d.id] = _visited.get(d.id, 0) + 1
	cell = _target_cell
	position = world.cell_center(cell) + _offset
	_go_idle()


## Pensées et nausée après une attraction ou un achat
func _after_ride_feelings(b: Building) -> void:
	var d := b.data
	if d.intensity > 0.0:
		var thrill := d.intensity / maxf(1.0, max_intensity)
		if thrill > 0.8:
			think("« %s » : j'ai eu peur, mais quel frisson !" % d.display_name, true)
		elif b.appeal() > 20.0:
			think("« %s » était génial !" % d.display_name, true)
		else:
			think("« %s » était sympa" % d.display_name, true)
		# Nausée : plus forte si on vient de manger
		var gain := d.nausea * randf_range(3.0, 8.0) * (1.4 if needs.hunger < 20.0 else 1.0)
		nausea += gain
		if nausea >= NAUSEA_SICK:
			_be_sick()
		elif nausea > 35.0:
			think("Je me sens un peu barbouillé…", false)
	elif d.is_enclosure():
		think("Les animaux de « %s » sont adorables !" % d.display_name if b.welfare >= 60.0 else "Les animaux ont l'air tristes…", b.welfare >= 60.0)
	elif d.hunger_relief > 20.0:
		think("Ce repas était délicieux", true)
	elif d.thirst_relief > 20.0:
		think("Ça désaltère !", true)
	elif d.bladder_relief > 20.0:
		think("Ouf, ça va mieux", true)
	elif d.category == BuildingData.Category.SHOP:
		think("J'ai trouvé un joli souvenir", true)
	# S'asseoir calme l'estomac
	nausea = maxf(0.0, nausea - d.fatigue_relief * 0.8)


func _be_sick() -> void:
	nausea = 15.0
	happiness -= 15.0
	complain_once("malade")
	think("Beurk… j'ai été malade", false)
	world.add_litter(cell)
	world.add_litter(cell)


func on_building_broken(_b: Building) -> void:
	happiness -= 6.0
	complain_once("panne")
	_go_idle()


## Bâtiment détruit ou déplacé pendant qu'on l'attendait
func on_building_removed(_b: Building, penalty := 8.0) -> void:
	visible = true
	happiness -= penalty
	if state == State.RIDING:
		cell = _target_cell
		position = world.cell_center(cell) + _offset
	_go_idle()


# --- Rendu ---------------------------------------------------------------------

func _make_look() -> void:
	# Générateur à part : l'apparence ne change pas le hasard du jeu
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(get_instance_id())
	_look = PersonArt.random_look(rng, profile, _shirt)
	if _look.child:
		_kid_look = PersonArt.child_look(rng, _look)
	_phase = rng.randf() * TAU
	_last_pos = position


func _update_anim(delta: float) -> void:
	var d := position - _last_pos
	_last_pos = position
	_moving = d.length_squared() > 0.0001 and delta > 0.0
	if _moving:
		_dir = d.normalized()
		_phase += delta * 11.0


func _draw() -> void:
	draw_set_transform(Vector2(0, -_lift))
	if selected:
		var r := 7.0 + sin(Time.get_ticks_msec() / 150.0) * 1.5
		draw_arc(Vector2(0, -2), r, 0, TAU, 24, UiTheme.ACCENT, 2.0)
		draw_arc(Vector2(0, -2), r + 3, 0, TAU, 24, Color(UiTheme.ACCENT, 0.4), 1.5)
	if _look.is_empty():
		_make_look()
	var sick := Color.WHITE.lerp(Color("9be15d"), clampf((nausea - 30.0) / 40.0, 0.0, 0.8))
	# L'enfant marche à côté de l'adulte, du côté de la caméra
	var kid_at := Vector2(-_dir.y, _dir.x) * 5.0
	if kid_at.y < 0:
		kid_at = -kid_at
	if not _kid_look.is_empty():
		PersonArt.shadow(self, kid_at, 2.4)
	PersonArt.shadow(self, Vector2.ZERO, 3.4)
	if not _kid_look.is_empty() and kid_at.y < 1.0:
		PersonArt.draw(self, _kid_look, kid_at, _dir, _phase + 1.3, _moving)
	PersonArt.draw(self, _look, Vector2.ZERO, _dir, _phase, _moving, sick, has_trash)
	if not _kid_look.is_empty() and kid_at.y >= 1.0:
		PersonArt.draw(self, _kid_look, kid_at, _dir, _phase + 1.3, _moving)
	# Petite bulle d'humeur
	var mood := Color.RED.lerp(Color.GREEN, happiness / 100.0)
	# Discrète quand tout va bien, bien visible quand ça ne va pas
	var a := lerpf(1.0, 0.4, clampf((happiness - 45.0) / 40.0, 0.0, 1.0))
	var top := -24.0 * float(_look.height)
	draw_circle(Vector2(0, top), 2.2, Color(0.1, 0.1, 0.12, 0.6 * a))
	draw_circle(Vector2(0, top), 1.6, Color(mood, a))
