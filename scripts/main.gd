extends Node2D
## Partie en cours : relie le monde, la caméra, le contrôleur de construction et l'interface.
## Deux modes (voir Progress) : jeu libre, ou mission de campagne (carte, bonus/malus,
## objectifs et date limite). Gère la sauvegarde automatique et le retour au menu.

const MENU_SCENE := "res://scenes/menu.tscn"
const TOKENS_PER_DAY := 1

@onready var world: IsoWorld = $World
@onready var camera: TouchCamera = $Camera
@onready var controller: BuildController = $BuildController
@onready var hud: Hud = $HUD

var _mission: Dictionary = {}


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2d3436"))
	# Sur mobile, on veut pouvoir sauvegarder avant que l'OS ferme l'appli.
	get_tree().auto_accept_quit = false

	_mission = Progress.current_mission()
	GameState.reset()
	GameState.active = true
	Objectives.reset()
	Objectives.world = world
	if Progress.is_creative():
		GameState.unlimited = true
		GameState.money = GameState.UNLIMITED_MONEY
		GameState.popularity = 60.0
	if not _mission.is_empty():
		GameState.apply_mission(_mission)
		Objectives.start_mission(_mission)
		TerrainGen.apply_theme(world, _mission.terrain)

	var loaded := false
	if Progress.fresh_start:
		SaveGame.delete()
		Progress.fresh_start = false
	else:
		loaded = SaveGame.load_into(world)
	if not loaded and not _mission.is_empty():
		TerrainGen.generate(world, _mission)
		GameState.apply_mission(_mission)

	if Progress.is_creative():
		GameState.unlimited = true
		GameState.money = maxi(GameState.money, GameState.UNLIMITED_MONEY)
	controller.setup(world, camera)
	hud.setup(world, controller)
	var ach_timer := Timer.new()
	ach_timer.wait_time = 2.0
	ach_timer.autostart = true
	ach_timer.timeout.connect(_check_achievements)
	add_child(ach_timer)
	hud.layer = 10
	var day_night := DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup(world)
	var events := ParkEvents.new()
	add_child(events)
	events.setup(world, hud)
	camera.ui_blocker = hud.is_over_ui
	hud.save_requested.connect(_save.bind(true))
	hud.new_game_requested.connect(_new_game)
	hud.menu_requested.connect(_to_menu)
	hud.next_mission_requested.connect(_next_mission)
	GameState.day_passed.connect(_on_day_passed)
	Objectives.objective_completed.connect(_on_objective_completed)
	Objectives.campaign_won.connect(_on_campaign_won)
	Objectives.mission_won.connect(_on_mission_won)
	Objectives.mission_lost.connect(_on_mission_lost)
	GameState.bankrupt.connect(_on_bankrupt)
	Objectives.mission_goal_done.connect(func(t: String) -> void:
		Sfx.play("unlock")
		GameState.notify.emit("Objectif rempli : %s" % t))

	# Bornes de la caméra = étendue de la carte iso
	var poly := world.footprint_polygon(Vector2i.ZERO, IsoWorld.MAP_SIZE)
	camera.set_bounds(Rect2(Vector2(poly[3].x, poly[0].y), Vector2(poly[1].x - poly[3].x, poly[2].y - poly[0].y)))
	# On démarre sur l'entrée du parc
	camera.position = world.cell_center(world.entrance_cell + Vector2i(0, -5))
	camera.zoom = Vector2(1.5, 1.5)

	if loaded:
		GameState.notify.emit("Partie chargée — jour %d" % GameState.day)
		if SaveGame.last_offline_gain > 0 and _mission.is_empty():
			hud.show_dialog("Bon retour !",
				"Pendant vos %d minutes d'absence, le parc a rapporté %d $." % [SaveGame.last_offline_minutes, SaveGame.last_offline_gain])
		if GameState.days_in_red >= GameState.BANKRUPT_DAYS:
			GameState.set_speed(0.0)
			hud.show_mission_end(_mission, 0, 0, "faillite")
		elif Objectives.mission_over:
			hud.show_mission_end(_mission, Objectives.mission_result, 0)
	elif not _mission.is_empty():
		hud.show_briefing(_mission)
		if _mission.id == "c1_pre" and not bool(Progress.settings.get("tutorial_done", false)):
			hud._root.add_child(Tutorial.new(hud, world))
	elif not bool(Progress.settings.get("tutorial_done", false)):
		hud._root.add_child(Tutorial.new(hud, world))
	else:
		hud.show_dialog("Jeu libre",
			tr("Vous héritez d'un terrain et de %d $.") % GameState.money + "\n\n"
			+ tr("Tracez des chemins depuis l'entrée rouge et construisez des attractions : elles attirent le public et le rendent heureux. Les boutiques et stands rapportent l'argent.") + "\n\n"
			+ tr("Chaque jour joué rapporte un ticket d'or : dépensez-les dans la Boutique pour débloquer de nouveaux bâtiments."))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Bouton retour Android : ferme d'abord un panneau ouvert.
			if hud.close_panels():
				return
			_to_menu()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_save(false)
			get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save(false)


func _on_day_passed(_day: int) -> void:
	if not Objectives.mission_over:
		Progress.add_tokens(TOKENS_PER_DAY)
	Objectives.on_day_passed()
	_save(false)


func _check_achievements() -> void:
	if Progress.is_creative():
		return
	for a in Achievements.all():
		if Progress.achievements.has(a.id):
			continue
		if a.check.call(world):
			Progress.achievements[a.id] = GameState.day
			Progress.add_tokens(int(a.tokens))
			Sfx.play("unlock")
			hud.show_achievement(a)


func _save(manual: bool) -> void:
	if not is_instance_valid(world) or not world.is_node_ready():
		return
	var ok := SaveGame.save(world)
	if manual:
		GameState.notify.emit("Partie sauvegardée" if ok else "Échec de la sauvegarde")


func _on_objective_completed(_index: int, reward: int) -> void:
	Sfx.play("unlock")
	Progress.add_tokens(2)
	GameState.notify.emit("Objectif atteint ! +%d $ et 2 tickets d'or" % reward)


func _on_campaign_won() -> void:
	hud.show_dialog("Parc légendaire !",
		"Bravo, votre parc est devenu une référence. Vous pouvez continuer à l'agrandir en jeu libre.")
	_save(false)


func _on_mission_won(stars: int) -> void:
	Sfx.play("victory")
	var gained := Progress.record_mission(_mission, stars)
	GameState.set_speed(1.0)
	hud.show_mission_end(_mission, stars, gained)
	_save(false)


func _on_mission_lost() -> void:
	Sfx.play("defeat")
	GameState.set_speed(0.0)
	hud.show_mission_end(_mission, 0, 0)
	_save(false)


func _on_bankrupt() -> void:
	Sfx.play("defeat")
	if not _mission.is_empty():
		Objectives.mission_over = true
		Objectives.mission_result = 0
	GameState.set_speed(0.0)
	hud.show_mission_end(_mission, 0, 0, "faillite")
	_save(false)


func _new_game() -> void:
	if _mission.is_empty():
		Progress.start_sandbox(true)
	else:
		Progress.start_mission(_mission.id, true)
	_reload()


func _next_mission() -> void:
	var nxt := Campaigns.next_mission(_mission.get("id", ""))
	if nxt.is_empty():
		_to_menu()
		return
	Progress.start_mission(nxt.id, true)
	_reload()


func _reload() -> void:
	GameState.set_speed(1.0)
	get_tree().reload_current_scene()


func _to_menu() -> void:
	_save(false)
	GameState.set_speed(1.0)
	GameState.active = false
	get_tree().change_scene_to_file(MENU_SCENE)
