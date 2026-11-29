extends Node2D
## Point d'entrée : relie le monde, la caméra, le contrôleur de construction et l'interface.
## Gère aussi le chargement et la sauvegarde automatique.

@onready var world: IsoWorld = $World
@onready var camera: TouchCamera = $Camera
@onready var controller: BuildController = $BuildController
@onready var hud: Hud = $HUD


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2d3436"))
	# Sur mobile, on veut pouvoir sauvegarder avant que l'OS ferme l'appli.
	get_tree().auto_accept_quit = false

	Objectives.world = world
	var loaded := SaveGame.load_into(world)

	controller.setup(world, camera)
	hud.setup(world, controller)
	camera.ui_blocker = hud.is_over_ui
	hud.save_requested.connect(_save.bind(true))
	hud.new_game_requested.connect(_new_game)
	GameState.day_passed.connect(_on_day_passed)
	Objectives.objective_completed.connect(_on_objective_completed)
	Objectives.campaign_won.connect(_on_campaign_won)

	# Bornes de la caméra = étendue de la carte iso
	var poly := world.footprint_polygon(Vector2i.ZERO, IsoWorld.MAP_SIZE)
	camera.set_bounds(Rect2(Vector2(poly[3].x, poly[0].y), Vector2(poly[1].x - poly[3].x, poly[2].y - poly[0].y)))
	# On démarre sur l'entrée du parc
	camera.position = world.cell_center(world.entrance_cell + Vector2i(0, -5))
	camera.zoom = Vector2(1.5, 1.5)

	if loaded:
		GameState.notify.emit("Partie chargée — jour %d" % GameState.day)
		if SaveGame.last_offline_gain > 0:
			hud.show_dialog("Bon retour !",
				"Pendant vos %d minutes d'absence, le parc a rapporté %d $." % [SaveGame.last_offline_minutes, SaveGame.last_offline_gain])
	else:
		hud.show_dialog("Bienvenue dans Build-it !",
			"Vous héritez d'un terrain et de %d $.\n\n" % GameState.money
			+ "Tracez des chemins depuis l'entrée rouge et construisez des attractions : "
			+ "elles attirent le public et le rendent heureux. Les boutiques et stands rapportent l'argent.\n\n"
			+ "Ouvrez « Stats » pour voir ce qui manque à votre parc, achetez des terrains pour l'agrandir, "
			+ "et suivez les objectifs pour devenir un parc légendaire !")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Bouton retour Android : ferme d'abord un panneau ouvert.
			if hud.close_panels():
				return
			_save(false)
			get_tree().quit()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_save(false)
			get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save(false)


func _on_day_passed(_day: int) -> void:
	_save(false)


func _save(manual: bool) -> void:
	if not is_instance_valid(world) or not world.is_node_ready():
		return
	var ok := SaveGame.save(world)
	if manual:
		GameState.notify.emit("Partie sauvegardée" if ok else "Échec de la sauvegarde")


func _on_objective_completed(_index: int, reward: int) -> void:
	GameState.notify.emit("Objectif atteint ! +%d $" % reward)


func _on_campaign_won() -> void:
	hud.show_dialog("Parc légendaire !",
		"Bravo, votre parc est devenu une référence. Vous pouvez continuer à l'agrandir en jeu libre.")
	_save(false)


func _new_game() -> void:
	SaveGame.delete()
	GameState.reset()
	Objectives.reset()
	get_tree().reload_current_scene()
