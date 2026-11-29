class_name Building
extends Node2D
## Un bâtiment posé sur la grille. Gère sa file d'attente et ses cycles.
## Dessine un bloc iso placeholder tant que BuildingData.texture est vide.

var data: BuildingData
var origin: Vector2i
var world: IsoWorld
var is_ghost := false
var ghost_valid := true

## Prix du ticket réglable par le joueur (par défaut celui du catalogue)
var ticket_price: int = 0
var total_riders: int = 0
var total_revenue: int = 0
var selected := false:
	set(v):
		selected = v
		queue_redraw()

var queue: Array[Visitor] = []
var riders: Array[Visitor] = []
var running := false
var _cycle_left := 0.0
var _spin := 0.0
var _poly: PackedVector2Array ## losange de l'emprise, relatif à position


func setup(d: BuildingData, o: Vector2i, w: IsoWorld, ghost := false) -> void:
	data = d
	world = w
	is_ghost = ghost
	ticket_price = d.ticket_price
	move_to(o)


func move_to(o: Vector2i) -> void:
	origin = o
	var poly := world.footprint_polygon(origin, data.size)
	# L'origine du nœud = pointe basse, pour un tri en Y correct.
	position = poly[2]
	_poly = PackedVector2Array()
	for p in poly:
		_poly.append(p - position)
	queue_redraw()


func cells() -> Array[Vector2i]:
	return world.footprint_cells(origin, data.size)


## Prix "juste" pour le joueur : au-delà, les visiteurs boudent.
func fair_price() -> int:
	return data.ticket_price


## Rapport qualité/prix perçu (1 = prix normal, <1 = trop cher, >1 = bonne affaire)
func value_factor() -> float:
	if ticket_price <= 0:
		return 1.5
	return clampf(float(fair_price()) / ticket_price, 0.15, 1.5)


func change_price(delta_price: int) -> void:
	ticket_price = clampi(ticket_price + delta_price, 0, maxi(30, data.ticket_price * 4))


func is_queue_full() -> bool:
	return queue.size() >= data.max_queue


func try_enqueue(v: Visitor) -> bool:
	if is_queue_full():
		return false
	queue.append(v)
	_try_start()
	queue_redraw()
	return true


func leave_queue(v: Visitor) -> void:
	queue.erase(v)
	queue_redraw()


func _process(delta: float) -> void:
	if is_ghost:
		return
	if running:
		_cycle_left -= delta
		_spin += delta * 3.0
		queue_redraw()
		if _cycle_left <= 0.0:
			_finish_cycle()


func _try_start() -> void:
	if running or queue.is_empty():
		return
	var n := mini(data.capacity, queue.size())
	for i in n:
		var v: Visitor = queue.pop_front()
		if not is_instance_valid(v):
			continue
		if v.pay(ticket_price):
			GameState.earn(ticket_price)
			total_riders += 1
			total_revenue += ticket_price
			# Payer trop cher rend grincheux
			v.happiness -= maxf(0.0, ticket_price - fair_price() * 1.5) * 1.5
			riders.append(v)
			v.on_boarded(self)
		else:
			v.on_rejected()
	if riders.is_empty():
		return
	running = true
	_cycle_left = data.duration


func _finish_cycle() -> void:
	running = false
	var done := riders.duplicate()
	riders.clear()
	for v in done:
		if is_instance_valid(v):
			v.on_ride_finished(self)
	queue_redraw()
	_try_start()


## Appelé par le monde au bulldozer : on relâche tout le monde.
func demolish() -> void:
	for v in queue + riders:
		if is_instance_valid(v):
			v.on_building_removed(self)
	queue.clear()
	riders.clear()
	queue_free()


# --- Rendu placeholder ------------------------------------------------------------

func _draw() -> void:
	var tint := Color.WHITE
	if is_ghost:
		tint = Color(0.6, 1.0, 0.6, 0.6) if ghost_valid else Color(1.0, 0.4, 0.4, 0.6)

	if data.texture and not is_ghost:
		var tex_size := data.texture.get_size()
		draw_texture(data.texture, Vector2(-tex_size.x * 0.5, -tex_size.y))
		return

	var top := _poly[0]
	var right := _poly[1]
	var bottom := _poly[2]
	var left := _poly[3]
	var up := Vector2(0, -data.height)
	var c := data.color

	# Socle (emprise au sol)
	draw_colored_polygon(_poly, Color(0, 0, 0, 0.25) * tint)
	# Face gauche, face droite, dessus
	draw_colored_polygon(PackedVector2Array([left, bottom, bottom + up, left + up]), c.darkened(0.25) * tint)
	draw_colored_polygon(PackedVector2Array([bottom, right, right + up, bottom + up]), c.darkened(0.45) * tint)
	var top_face := PackedVector2Array([top + up, right + up, bottom + up, left + up])
	draw_colored_polygon(top_face, c.lightened(0.1) * tint)
	draw_polyline(PackedVector2Array([top + up, right + up, bottom + up, left + up, top + up]), c.darkened(0.6) * tint, 1.0)
	if selected:
		var sel := Color("ffeaa7")
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), sel, 2.0)
		draw_polyline(PackedVector2Array([top + up, right + up, bottom + up, left + up, top + up]), sel, 2.0)
		draw_line(left, left + up, sel, 2.0)
		draw_line(bottom, bottom + up, sel, 2.0)
		draw_line(right, right + up, sel, 2.0)

	# Indicateur d'activité : une barre qui tourne quand l'attraction fonctionne
	var center := (top + bottom) * 0.5 + up
	if running:
		var r := minf(20.0, (right.x - left.x) * 0.2)
		var dir := Vector2(cos(_spin), sin(_spin) * 0.5) * r
		draw_line(center - dir, center + dir, Color.WHITE, 3.0)

	# Nom (lisible tant qu'on n'a pas de vrais sprites)
	var font := ThemeDB.fallback_font
	var fs := 12
	var label := data.display_name
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, center + Vector2(-w * 0.5, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, tint.a))
	if not is_ghost and data.kind != BuildingData.Kind.DECOR and not queue.is_empty():
		var q := "file : %d" % queue.size()
		var qw := font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, center + Vector2(-qw * 0.5, 8), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 0.7))
