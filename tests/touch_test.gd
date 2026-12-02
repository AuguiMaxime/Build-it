extends Node
## Gestes mobiles : glisser la rangée de cartes la fait défiler (avec inertie) sans
## déclencher la carte ; un simple appui sélectionne bien le bâtiment.
##   godot --headless --path . --resolution 1280x720 res://tests/touch_test.tscn


func _ready() -> void:
	SaveGame.PATH = "user://touch_save.json"
	SaveGame.MISSION_PATH = "user://touch_mission.json"
	Progress.PATH = "user://touch_profile.json"
	Progress.reset_profile()
	Progress.start_sandbox(true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in 5:
		await get_tree().process_frame
	var hud: Hud = main.get_node("HUD")
	var ctrl: BuildController = main.get_node("BuildController")
	hud.close_panels()
	hud._select_category(BuildingData.Category.FAMILY)
	for i in 5:
		await get_tree().process_frame
	var sc: ScrollContainer = hud._cards_scroll
	for c in sc.get_child(0).get_children():
		(c as Button).pressed.connect(func() -> void: print("    carte cliquée ", c.get_index()))
		(c as Button).button_down.connect(func() -> void: print("    carte enfoncée ", c.get_index()))
	var r := sc.get_global_rect()
	var p := r.position + Vector2(r.size.x * 0.7, r.size.y * 0.5)
	print("rect ", r, " meta ", sc.has_meta("drag_scroll"), " hov ", get_viewport().gui_get_hovered_control())
	var ds: DragScroll = null
	for n in UiJuice.get_children():
		if n is DragScroll and n.sc == sc:
			ds = n
	print("drag ", ds)
	# Appui simple AVANT tout glissé
	var f0: Control = null
	for c in sc.get_child(0).get_children():
		if c.visible:
			f0 = c
			break
	var p0 := f0.get_global_rect().get_center()
	await _move(p0)
	print("hover initial : ", get_viewport().gui_get_hovered_control())
	await _press(p0, true)
	await _press(p0, false)
	print("Appui initial : mode %d" % ctrl.mode)
	ctrl.cancel()
	# Glissé vers la gauche
	await _move(p)
	await _press(p, true)
	print("pressing ", ds._pressing if ds else null)
	for k in 12:
		await _move(p + Vector2(-k * 25, 0))
	var during := sc.scroll_horizontal
	await _press(p + Vector2(-300, 0), false)
	for i in 20:
		await get_tree().process_frame
	print("après glissé hover=", get_viewport().gui_get_hovered_control(), " drag=", get_viewport().gui_is_dragging())
	print("Glissé : défilement %d px pendant, %d px après inertie, mode %d" % [during, sc.scroll_horizontal, ctrl.mode])
	if during <= 150:
		print("ECHEC"); get_tree().quit(); return
	assert(sc.scroll_horizontal >= during)
	assert(ctrl.mode == BuildController.Mode.NONE) # la carte n'a pas été déclenchée
	# Simple appui sur une carte débloquée (la 1re) -> mode construction
	for i in 60:
		await get_tree().process_frame
	sc.scroll_horizontal = 0
	await get_tree().process_frame
	var first: Control = null
	for c in sc.get_child(0).get_children():
		if c.visible:
			first = c
			break
	print("scroll ", sc.scroll_horizontal, " carte ", first.get_global_rect())
	p = first.get_global_rect().get_center()
	await _move(p)
	print("hover avant appui : ", get_viewport().gui_get_hovered_control(), " ", get_viewport().gui_get_hovered_control().get_parent() if get_viewport().gui_get_hovered_control() else null)
	await _press(p, true)
	await _press(p, false)
	for i in 3:
		await get_tree().process_frame
	print("Appui : mode %d, boutique %s, scroll %d, hover %s" % [ctrl.mode, hud._shop.visible, sc.scroll_horizontal, get_viewport().gui_get_hovered_control()])
	assert(ctrl.mode == BuildController.Mode.PLACE)
	print("TOUCH OK")
	get_tree().quit()


func _press(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	var w := get_viewport().get_final_transform() * at
	e.position = w
	e.global_position = w
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	var w := get_viewport().get_final_transform() * at
	e.position = w
	e.global_position = w
	Input.parse_input_event(e)
	await get_tree().process_frame

