class_name TouchCamera
extends Camera2D
## Caméra mobile : glisser pour déplacer, pincer pour zoomer (molette sur PC).
## En mode "peinture" (chemins, bulldozer), un doigt peint et deux doigts déplacent.

signal tapped(world_pos: Vector2)
signal painted(world_pos: Vector2)

const MIN_ZOOM := 0.5
const MAX_ZOOM := 3.0
const TAP_THRESHOLD := 14.0 ## px de déplacement max pour compter comme un tap

var paint_mode := false
## Callable(screen_pos) -> bool : vrai si la position est sur l'interface.
var ui_blocker: Callable

var _touches: Dictionary = {} ## index -> position écran
var _drag_dist := 0.0
var _was_multi := false
var _pinch_dist := 0.0
var _pinch_mid := Vector2.ZERO
var _bounds := Rect2()


func set_bounds(r: Rect2) -> void:
	_bounds = r


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(1.1, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / 1.1, event.position)


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if ui_blocker.is_valid() and ui_blocker.call(e.position):
			return
		_touches[e.index] = e.position
		if _touches.size() == 1:
			_drag_dist = 0.0
			_was_multi = false
			if paint_mode:
				painted.emit(screen_to_world(e.position))
		elif _touches.size() == 2:
			_was_multi = true
			_start_pinch()
	else:
		if not _touches.has(e.index):
			return
		_touches.erase(e.index)
		if _touches.is_empty() and not _was_multi and _drag_dist < TAP_THRESHOLD:
			tapped.emit(screen_to_world(e.position))
		elif _touches.size() == 1:
			_drag_dist = TAP_THRESHOLD # pas de tap après un pincement


func _on_drag(e: InputEventScreenDrag) -> void:
	if not _touches.has(e.index):
		return
	_touches[e.index] = e.position
	if _touches.size() == 1:
		_drag_dist += e.relative.length()
		if paint_mode and not _was_multi:
			painted.emit(screen_to_world(e.position))
		elif _drag_dist >= TAP_THRESHOLD:
			position -= e.relative / zoom
			_clamp()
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


func _zoom_at(factor: float, screen_pos: Vector2) -> void:
	var before := screen_to_world(screen_pos)
	var z := clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(z, z)
	# Garde le point sous le doigt immobile
	position += before - screen_to_world(screen_pos)
	_clamp()


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


func _clamp() -> void:
	if _bounds.size != Vector2.ZERO:
		position = position.clamp(_bounds.position, _bounds.end)
