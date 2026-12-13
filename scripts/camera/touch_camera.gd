class_name TouchCamera
extends Camera2D
## Caméra libre :
## - Mobile : 1 doigt glisse (sauf en mode chemin/bulldozer), 2 doigts déplacent + zooment,
##   avec inertie au relâchement.
## - PC : clic gauche-glisser, clic droit / molette-clic glisser (dans TOUS les modes),
##   ZQSD / WASD / flèches, molette pour zoomer.

signal tapped(world_pos: Vector2)
signal painted(world_pos: Vector2)
## Début d'un geste de peinture (doigt posé)
signal paint_started
signal hovered(world_pos: Vector2)
## Glisser qui a commencé sur un objet "attrapable" (le fantôme de construction)
signal grabbed_drag(world_pos: Vector2)
signal grab_released

const MIN_ZOOM := 0.35
const MAX_ZOOM := 3.0
const TAP_THRESHOLD := 12.0 ## px de déplacement max pour compter comme un tap
const KEY_SPEED := 900.0 ## px/s à zoom 1
const FRICTION := 6.0

var paint_mode := false
## Callable(screen_pos) -> bool : vrai si la position est sur l'interface.
var ui_blocker: Callable
## Callable(world_pos) -> bool : vrai si on attrape quelque chose (au lieu de déplacer)
var grab_test: Callable

var _touches: Dictionary = {} ## index -> position écran
var _drag_dist := 0.0
var _was_multi := false
var _grabbing := false
var _pinch_dist := 0.0
var _pinch_mid := Vector2.ZERO
var _bounds := Rect2()
var _velocity := Vector2.ZERO
var _last_drag_time := 0
## Double tap : zoom avant animé vers le point touché (ou retour si déjà très zoomé)
const DOUBLE_TAP_MS := 300
var _last_tap_time := -1000
var _last_tap_pos := Vector2.ZERO
var _zoom_tween: Tween


## Cible suivie par la caméra (visiteur inspecté) ; un glisser l'arrête
var follow: Node2D = null


func set_bounds(r: Rect2) -> void:
	# Marge pour pouvoir voir les bords de la carte confortablement
	_bounds = r.grow(200)


func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.001) if Engine.time_scale > 0 else 1.0 / 60.0
	# Clavier
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if dir != Vector2.ZERO:
		position += dir.normalized() * KEY_SPEED * real_delta / zoom.x
		_velocity = Vector2.ZERO
		_clamp()
	if is_instance_valid(follow) and follow.is_inside_tree():
		position = position.lerp(follow.global_position, minf(1.0, real_delta * 5.0))
		_clamp()
	elif follow != null:
		follow = null
	# Inertie après un glisser
	if _touches.is_empty() and _velocity.length() > 5.0:
		position += _velocity * real_delta
		_velocity = _velocity.lerp(Vector2.ZERO, clampf(FRICTION * real_delta, 0.0, 1.0))
		_clamp()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(1.12, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / 1.12, event.position)
	elif event is InputEventMouseMotion:
		# Clic droit ou molette enfoncée : déplacement, quel que soit le mode
		if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			position -= event.relative / zoom
			_clamp()
		elif event.button_mask == 0:
			hovered.emit(screen_to_world(event.position))
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.factor, event.position)
	elif event is InputEventPanGesture:
		position += event.delta * 8.0 / zoom
		_clamp()


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if _touches.is_empty() and ui_blocker.is_valid() and ui_blocker.call(e.position):
			return
		_touches[e.index] = e.position
		_velocity = Vector2.ZERO
		if _touches.size() == 1:
			_drag_dist = 0.0
			_was_multi = false
			_grabbing = grab_test.is_valid() and grab_test.call(screen_to_world(e.position))
			if paint_mode and not _grabbing:
				paint_started.emit()
				painted.emit(screen_to_world(e.position))
		elif _touches.size() == 2:
			_was_multi = true
			if _grabbing:
				_grabbing = false
				grab_released.emit()
			_start_pinch()
	else:
		if not _touches.has(e.index):
			return
		_touches.erase(e.index)
		if _touches.is_empty():
			if _grabbing:
				_grabbing = false
				grab_released.emit()
			elif not _was_multi and _drag_dist < TAP_THRESHOLD:
				tapped.emit(screen_to_world(e.position))
				var now := Time.get_ticks_msec()
				if not paint_mode and now - _last_tap_time < DOUBLE_TAP_MS and e.position.distance_to(_last_tap_pos) < 40.0:
					_double_tap_zoom(e.position)
					_last_tap_time = -1000
				else:
					_last_tap_time = now
					_last_tap_pos = e.position
			# Pas d'inertie si le doigt s'est arrêté avant de se lever
			if Time.get_ticks_msec() - _last_drag_time > 80:
				_velocity = Vector2.ZERO
		elif _touches.size() == 1:
			_drag_dist = TAP_THRESHOLD # pas de tap après un pincement
			_velocity = Vector2.ZERO


func _on_drag(e: InputEventScreenDrag) -> void:
	if not _touches.has(e.index):
		return
	_touches[e.index] = e.position
	if _touches.size() == 1:
		_drag_dist += e.relative.length()
		if _grabbing:
			grabbed_drag.emit(screen_to_world(e.position))
		elif paint_mode and not _was_multi:
			painted.emit(screen_to_world(e.position))
		elif _drag_dist >= TAP_THRESHOLD and not _was_multi:
			follow = null
			var move := e.relative / zoom
			position -= move
			_clamp()
			# Vitesse pour l'inertie (lissée)
			var dt := maxf(0.001, (Time.get_ticks_msec() - _last_drag_time) / 1000.0)
			_velocity = _velocity.lerp(-move / dt, 0.4) if dt < 0.1 else Vector2.ZERO
			_last_drag_time = Time.get_ticks_msec()
	elif _touches.size() >= 2:
		var pts := _touches.values()
		var d: float = pts[0].distance_to(pts[1])
		var mid: Vector2 = (pts[0] + pts[1]) * 0.5
		if _pinch_dist > 0.0:
			_zoom_at(d / _pinch_dist, mid)
		position -= (mid - _pinch_mid) / zoom
		_clamp()
		_pinch_dist = d
		_pinch_mid = mid


func _start_pinch() -> void:
	var pts := _touches.values()
	_pinch_dist = pts[0].distance_to(pts[1])
	_pinch_mid = (pts[0] + pts[1]) * 0.5


func _double_tap_zoom(screen_pos: Vector2) -> void:
	var target := 1.2 if zoom.x >= 2.0 else minf(zoom.x * 1.8, MAX_ZOOM)
	if _zoom_tween:
		_zoom_tween.kill()
	_zoom_tween = create_tween()
	_zoom_tween.tween_method(func(z: float) -> void: _zoom_at(z / zoom.x, screen_pos), zoom.x, target, 0.28) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _zoom_at(factor: float, screen_pos: Vector2) -> void:
	var before := screen_to_world(screen_pos)
	var z := clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(z, z)
	# Garde le point sous le doigt immobile
	var offset_px := screen_pos - get_viewport_rect().size * 0.5
	position = before - offset_px / zoom
	_clamp()


## Calcul direct (la transformation du canvas n'est mise à jour qu'à l'image suivante)
func screen_to_world(screen_pos: Vector2) -> Vector2:
	return position + (screen_pos - get_viewport_rect().size * 0.5) / zoom


func _clamp() -> void:
	if _bounds.size != Vector2.ZERO:
		position = position.clamp(_bounds.position, _bounds.end)
