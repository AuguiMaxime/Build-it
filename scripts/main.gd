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

	var loaded := SaveGame.load_into(world)

	controller.setup(world, camera)
	hud.setup(world, controller)
	camera.ui_blocker = hud.is_over_ui
	hud.save_requested.connect(_save.bind(true))
	hud.new_game_requested.connect(_new_game)
	GameState.day_passed.connect(_on_day_passed)

	# Bornes de la caméra = étendue de la carte iso
	var poly := world.footprint_polygon(Vector2i.ZERO, IsoWorld.MAP_SIZE)
	camera.set_bounds(Rect2(Vector2(poly[3].x, poly[0].y), Vector2(poly[1].x - poly[3].x, poly[2].y - poly[0].y)))
	# On démarre sur l'entrée du parc
	camera.position = world.cell_center(world.entrance_cell + Vector2i(0, -5))
	camera.zoom = Vector2(1.5, 1.5)

	if loaded:
		GameState.notify.emit("Partie chargée — jour %d" % GameState.day)
	else:
		GameState.notify.emit("Bienvenue ! Tracez des chemins et construisez une première attraction.")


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


func _new_game() -> void:
	SaveGame.delete()
	GameState.reset()
	get_tree().reload_current_scene()
