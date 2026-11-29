extends Node2D
## Point d'entrée : relie le monde, la caméra, le contrôleur de construction et l'interface.

@onready var world: IsoWorld = $World
@onready var camera: TouchCamera = $Camera
@onready var controller: BuildController = $BuildController
@onready var hud: Hud = $HUD


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("2d3436"))

	controller.setup(world, camera)
	hud.setup(world, controller)
	camera.ui_blocker = hud.is_over_ui

	# Bornes de la caméra = étendue de la carte iso
	var poly := world.footprint_polygon(Vector2i.ZERO, IsoWorld.MAP_SIZE)
	camera.set_bounds(Rect2(Vector2(poly[3].x, poly[0].y), Vector2(poly[1].x - poly[3].x, poly[2].y - poly[0].y)))
	# On démarre sur l'entrée du parc
	camera.position = world.cell_center(world.entrance_cell + Vector2i(0, -5))
	camera.zoom = Vector2(1.5, 1.5)

	GameState.notify.emit("Bienvenue ! Tracez des chemins et construisez une première attraction.")
