class_name DragScroll
extends Node
## Défilement « mobile » d'un ScrollContainer : on glisse le doigt sur le contenu
## (même sur des boutons ou des cartes), le défilement continue avec de l'inertie
## puis ralentit. Un simple appui reste un clic ; dès que le doigt glisse au-delà
## d'un petit seuil, l'appui sur le bouton sous le doigt est annulé (pas de clic).

const THRESHOLD := 12.0 ## px avant de considérer que c'est un glissé
const FRICTION := 0.025 ## part de la vitesse restante après 1 s
const MIN_SPEED := 20.0

var sc: ScrollContainer
var horizontal := true
var _pressing := false
var _dragging := false
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _last_t := 0
var _vel := 0.0
var _pos := 0.0


static func attach(target: ScrollContainer, is_horizontal: bool) -> DragScroll:
	var d := DragScroll.new()
	d.sc = target
	d.horizontal = is_horizontal
	d.name = "DragScroll"
	return d


func _scroll() -> float:
	return float(sc.scroll_horizontal if horizontal else sc.scroll_vertical)


func _set_scroll(v: float) -> void:
	var bar: ScrollBar = sc.get_h_scroll_bar() if horizontal else sc.get_v_scroll_bar()
	var max_v := maxf(0.0, bar.max_value - bar.page)
	_pos = clampf(v, 0.0, max_v)
	if horizontal:
		sc.scroll_horizontal = int(_pos)
	else:
		sc.scroll_vertical = int(_pos)
	if _pos <= 0.0 or _pos >= max_v:
		_vel = 0.0


func _input(e: InputEvent) -> void:
	if not is_instance_valid(sc):
		queue_free()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if sc.is_visible_in_tree() and sc.get_global_rect().has_point(e.position):
				_pressing = true
				_dragging = false
				_start = e.position
				_last = e.position
				_last_t = Time.get_ticks_msec()
				_vel = 0.0
				_pos = _scroll()
		else:
			_pressing = false
			_dragging = false
	elif e is InputEventMouseMotion and _pressing:
		var d: Vector2 = e.position - _start
		var along := d.x if horizontal else d.y
		var across := d.y if horizontal else d.x
		if not _dragging and absf(along) > THRESHOLD and absf(along) > absf(across):
			if not _owns_point(e.position):
				_pressing = false
				return
			_dragging = true
			_cancel_button_press()
		if _dragging:
			var step: Vector2 = e.position - _last
			var mv := step.x if horizontal else step.y
			_set_scroll(_pos - mv)
			var now := Time.get_ticks_msec()
			var dt := maxf(0.001, (now - _last_t) / 1000.0)
			_vel = lerpf(_vel, -mv / dt, 0.4)
			_last_t = now
			get_viewport().set_input_as_handled()
		_last = e.position


## Le point est-il vraiment sur ce conteneur (pas sur un panneau posé par-dessus) ?
func _owns_point(_p: Vector2) -> bool:
	var hov := get_viewport().gui_get_hovered_control()
	return hov == null or hov == sc or sc.is_ancestor_of(hov)


## Annule le clic commencé sur le bouton sous le doigt : désactiver un bouton
## remet à zéro son appui en cours, il ne sera donc pas cliqué au relâchement.
func _cancel_button_press() -> void:
	var n: Node = get_viewport().gui_get_hovered_control()
	while n != null and n != sc and not (n is BaseButton):
		n = n.get_parent()
	if n is BaseButton:
		var b := n as BaseButton
		var was := b.disabled
		b.disabled = true
		b.disabled = was
		b.scale = Vector2.ONE


func _process(delta: float) -> void:
	if not is_instance_valid(sc):
		queue_free()
		return
	if _pressing or absf(_vel) < MIN_SPEED:
		if not _pressing:
			_vel = 0.0
		return
	# Inertie : la vitesse décroît de façon exponentielle
	if absf(_scroll() - _pos) > 2.0:
		_pos = _scroll() # défilé par autre chose (flèches, molette)
	_set_scroll(_pos + _vel * delta)
	_vel *= pow(FRICTION, delta)
