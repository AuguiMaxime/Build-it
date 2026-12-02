extends Node
## Équilibrage de l'économie : un « joueur automatique » raisonnable construit son parc
## en jeu libre (avec la boutique des plans), et un joueur imprudent fait n'importe quoi.
## On mesure l'argent jour après jour pour vérifier qu'on ne gagne ni trop vite ni trop
## lentement, et que le joueur imprudent fait bien faillite.
##   godot --headless --path . res://tests/balance_test.tscn [-- --days=30 --reckless]

const GAUGE_TO_CAT := {
	"fun": [BuildingData.Category.FAMILY, BuildingData.Category.THRILL],
	"variety": [BuildingData.Category.THRILL, BuildingData.Category.SHOP, BuildingData.Category.ZOO],
	"food": [BuildingData.Category.FOOD], "drink": [BuildingData.Category.DRINK],
	"comfort": [BuildingData.Category.SERVICE], "shops": [BuildingData.Category.SHOP],
	"beauty": [BuildingData.Category.DECOR],
}

var world: IsoWorld
var main: Node
var days := 30
var reckless := false
var _e: Vector2i
var log_rows: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--days="):
			days = int(a.get_slice("=", 1))
		if a == "--reckless":
			reckless = true
	SaveGame.PATH = "user://bal_save.json"
	SaveGame.MISSION_PATH = "user://bal_mission.json"
	Progress.PATH = "user://bal_profile.json"
	Progress.reset_profile()
	Progress.tokens = Progress.WELCOME_TOKENS
	Progress.start_sandbox(true)
	seed(12345)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.get_node("HUD").close_panels()
	world = main.get_node("World")
	_e = world.entrance_cell
	GameState.auto_hire = not reckless
	GameState.auto_repair = true
	GameState.set_speed(8.0)
	if reckless:
		await _play_reckless()
	else:
		await _play_smart()
	get_tree().quit()


## Bénéfice d'exploitation d'hier : recettes - (entretien + salaires + animaux), hors investissements
func _operating() -> Array:
	var inc := 0
	for k in GameState.income_yesterday:
		inc += int(GameState.income_yesterday[k])
	var run := 0
	for k in ["entretien", "salaires", "animaux"]:
		run += int(GameState.expense_yesterday.get(k, 0))
	return [inc, run]


func _value() -> int:
	var v := 0
	for b in world.buildings:
		v += b.total_invested()
	return v


func _report() -> void:
	var op := _operating()
	print("J%2d  caisse %8s  recettes %6d  coûts %6d  exploit. %+6d  parc %8s  visiteurs %3d  pop %2d  bât. %3d" % [GameState.day,
		UiTheme.money(GameState.money), op[0], op[1], op[0] - op[1], UiTheme.money(_value()), GameState.visitors_in_park,
		int(GameState.popularity), world.buildings.size()])
	return
	print("J%2d  caisse %8s  bilan %+6d  visiteurs %3d/%3d  pop %2d  bât. %3d  tickets %3d  rouge %d" % [GameState.day,
		UiTheme.money(GameState.money), GameState.net_yesterday(), GameState.visitors_in_park, world.max_visitors(),
		int(GameState.popularity), world.buildings.size(), Progress.tokens, GameState.days_in_red])


func _play_smart() -> void:
	var last_day := GameState.day
	var think := 0.0
	while GameState.day <= days:
		await get_tree().process_frame
		think += get_process_delta_time() * GameState.speed
		if think >= 6.0:
			think = 0.0
			_think()
		if GameState.day != last_day:
			last_day = GameState.day
			# Prix d'entrée au juste prix
			GameState.entry_fee = GameState.fair_entry_fee()
			_report()


## Un tour de décision : acheter un plan utile, puis construire ce qui manque le plus.
func _think() -> void:
	_ensure_paths()
	var reserve := 400 + world.buildings.size() * 25
	if GameState.money < reserve:
		return
	var budget := GameState.money - reserve
	# Jauge la plus basse -> catégorie à construire
	var worst := ""
	var worst_v := 999.0
	for k in GAUGE_TO_CAT:
		var v := GameState.rating(k)
		if k == "fun":
			v -= 10.0 # le divertissement fait venir le monde : prioritaire
		if v < worst_v:
			worst_v = v
			worst = k
	var cats: Array = GAUGE_TO_CAT[worst]
	var cat: int = cats[randi() % cats.size()]
	# Plans : on débloque le meilleur abordable de la catégorie
	var locked: Array = []
	for d in Catalog.of_category(cat):
		if not Progress.is_unlocked(d) and Progress.can_buy(d) and d.cost <= budget * 1.5:
			locked.append(d)
	if not locked.is_empty():
		locked.sort_custom(func(a, b): return a.cost > b.cost)
		Progress.buy(locked[0])
	var choices: Array = []
	for d in Catalog.of_category(cat):
		if Progress.is_unlocked(d) and d.cost <= budget * 0.7:
			choices.append(d)
	if choices.is_empty():
		_maybe_buy_land()
		return
	choices.sort_custom(func(a, b): return a.cost > b.cost)
	var d: BuildingData = choices[0] if randf() < 0.7 else choices[randi() % choices.size()]
	if not _place(d):
		_maybe_buy_land()


func _maybe_buy_land() -> void:
	if GameState.money < world.land_price() * 2:
		return
	for ch in world.owned_chunks.keys():
		for n in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if world.can_buy_chunk(ch + n) and world.buy_chunk(ch + n):
				return


## Réseau de chemins : allée centrale + rues tous les 5 rangs, sur le terrain possédé
func _ensure_paths() -> void:
	for ch in world.owned_chunks.keys():
		for x in range(ch.x * IsoWorld.CHUNK, (ch.x + 1) * IsoWorld.CHUNK):
			for y in range(ch.y * IsoWorld.CHUNK, (ch.y + 1) * IsoWorld.CHUNK):
				var c := Vector2i(x, y)
				if y > _e.y - 7 and x != _e.x:
					continue
				var on := x == _e.x or ((_e.y - 8 - y) % 5 == 0 and y <= _e.y - 8)
				if on and not world.is_walkable(c) and world.is_free(c):
					if GameState.money < 300:
						return
					world.place_path(c)


func _place(d: BuildingData) -> bool:
	var cells: Array = []
	for c in world.path_cells():
		cells.append(c)
	cells.shuffle()
	for c in cells:
		for n in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var start: Vector2i = c + n
			for off in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-2, 0), Vector2i(0, -2)]:
				var o: Vector2i = start + off * (d.size.x - 1 if d.size.x > 1 else 0)
				var r := world.best_rotation(o + (d.footprint(0) - Vector2i.ONE) / 2, d)
				if r < 0 or not world.can_place(d, o, null, r):
					continue
				var b := world.place_building(d, o, false, r)
				if b == null:
					return false
				if world.access_cells(b).is_empty():
					world.demolish(b, 1.0)
					continue
				return true
	return false


## Joueur imprudent : grosses attractions à crédit, beaucoup de personnel, entrée gratuite.
func _play_reckless() -> void:
	for d in Catalog.all():
		Progress.unlocked[d.id] = true
	GameState.money = 6000
	_ensure_paths()
	_place(Catalog.get_by_id(&"teacups"))
	_place(Catalog.get_by_id(&"carousel"))
	GameState.entry_fee = 0
	for i in 6:
		world.hire(Staff.Role.MECHANIC)
	for i in 4:
		world.hire(Staff.Role.CLEANER)
	var last_day := GameState.day
	var lost := [false]
	GameState.bankrupt.connect(func() -> void: lost[0] = true)
	while GameState.day <= days and not lost[0]:
		await get_tree().process_frame
		if GameState.day != last_day:
			last_day = GameState.day
			_report()
	print("FAILLITE au jour %d" % GameState.day if lost[0] else "Pas de faillite")
