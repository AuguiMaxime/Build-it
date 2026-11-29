class_name Building
extends Node2D
## Un bâtiment posé sur la grille : file d'attente, cycles, usure et pannes.
## Dessine un bloc iso placeholder tant que BuildingData.texture est vide.

signal broke_down(b: Building)

const BREAKDOWN_THRESHOLD := 60.0 ## sous cet état (%), risque de panne
const MAX_LEVEL := 3

var data: BuildingData
var origin: Vector2i
var world: IsoWorld
var is_ghost := false
var ghost_valid := true

## Prix du ticket réglable par le joueur (par défaut celui du catalogue)
var ticket_price: int = 0
var total_riders: int = 0
var total_revenue: int = 0
var condition: float = 100.0 ## état 0..100
var level: int = 1 ## améliorations : +35 % capacité, +30 % attrait par niveau
var broken := false
## Mécanicien déjà en route (évite d'en envoyer deux)
var mechanic_assigned := false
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


## Prix "juste" : au-delà, les visiteurs boudent.
func fair_price() -> int:
	return data.ticket_price


## Rapport qualité/prix perçu (1 = prix normal, <1 = trop cher, >1 = bonne affaire)
func value_factor() -> float:
	if not data.sells():
		return 1.0
	if ticket_price <= 0:
		return 1.5
	if fair_price() <= 0:
		return 0.3
	return clampf(float(fair_price()) / ticket_price, 0.15, 1.5)


func change_price(delta_price: int) -> void:
	ticket_price = clampi(ticket_price + delta_price, 0, maxi(30, data.ticket_price * 4))


# --- Valeurs effectives (selon le niveau) ---------------------------------------

func appeal() -> float:
	return data.appeal * (1.0 + 0.3 * (level - 1))


func capacity() -> int:
	if data.capacity <= 0:
		return 0
	return int(round(data.capacity * (1.0 + 0.35 * (level - 1))))


func throughput() -> float:
	var c := capacity()
	return 0.0 if c <= 0 else c / (data.duration + 2.0)


func upkeep() -> int:
	return int(data.upkeep * (1.0 + 0.4 * (level - 1)))


func can_upgrade() -> bool:
	return level < MAX_LEVEL and data.bin_radius == 0


func upgrade_cost() -> int:
	return int(round(data.cost * (0.6 + 0.3 * (level - 1)) / 10.0)) * 10


func upgrade() -> void:
	level = mini(MAX_LEVEL, level + 1)
	condition = 100.0
	broken = false
	queue_redraw()


func total_invested() -> int:
	var t := data.cost
	for l in range(1, level):
		t += int(round(data.cost * (0.6 + 0.3 * (l - 1)) / 10.0)) * 10
	return t


func can_break() -> bool:
	return data.wear > 0.0


func repair_cost() -> int:
	return maxi(20, int(data.cost * 0.12))


## Remise à neuf (mécanicien ou réparation payée)
func repair() -> void:
	condition = 100.0
	broken = false
	mechanic_assigned = false
	queue_redraw()
	_try_start()


func is_open() -> bool:
	return not broken and data.is_usable()


func is_queue_full() -> bool:
	return queue.size() >= data.max_queue


func try_enqueue(v: Visitor) -> bool:
	if broken:
		return false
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
	if broken:
		queue_redraw() # fumée animée
	if running:
		_cycle_left -= delta
		_spin += delta * 3.0
		queue_redraw()
		if _cycle_left <= 0.0:
			_finish_cycle()


func _try_start() -> void:
	if running or broken or queue.is_empty():
		return
	var n := mini(capacity(), queue.size())
	for i in n:
		var v: Visitor = queue.pop_front()
		if not is_instance_valid(v):
			continue
		if v.pay(ticket_price):
			if ticket_price > 0:
				GameState.earn(ticket_price, "attractions" if data.is_ride() else "boutiques")
				world.float_text(global_position + Vector2(randf_range(-10, 10), -data.height - 8), "+%d $" % ticket_price, UiTheme.MONEY)
			total_riders += 1
			total_revenue += ticket_price
			# Payer trop cher rend grincheux
			var excess := ticket_price - fair_price() * 1.5
			if excess > 0:
				v.happiness -= excess * 1.5
				v.complain_once("cher")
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
	_wear_out()
	queue_redraw()
	_try_start()


func _wear_out() -> void:
	if not can_break():
		return
	condition = maxf(0.0, condition - data.wear * randf_range(0.6, 1.4))
	if condition < BREAKDOWN_THRESHOLD:
		var p := (BREAKDOWN_THRESHOLD - condition) / 100.0
		if randf() < p:
			_break_down()


func _break_down() -> void:
	broken = true
	# Ceux qui attendaient repartent déçus
	for v in queue:
		if is_instance_valid(v):
			v.on_building_broken(self)
	queue.clear()
	GameState.notify.emit("%s est en panne !" % data.display_name)
	broke_down.emit(self)
	queue_redraw()


## Relâche tous les visiteurs (bâtiment détruit ou déplacé).
func release_all(penalty := 8.0) -> void:
	for v in queue + riders:
		if is_instance_valid(v):
			v.on_building_removed(self, penalty)
	queue.clear()
	riders.clear()
	running = false


## Appelé par le monde au bulldozer.
func demolish() -> void:
	release_all()
	queue_free()


# --- Rendu placeholder ------------------------------------------------------------

func _draw() -> void:
	var tint := Color.WHITE
	if is_ghost:
		tint = Color(0.6, 1.0, 0.6, 0.6) if ghost_valid else Color(1.0, 0.4, 0.4, 0.6)
	elif broken:
		tint = Color(0.6, 0.55, 0.55)

	var top := _poly[0]
	var right := _poly[1]
	var bottom := _poly[2]
	var left := _poly[3]
	var up := Vector2(0, -data.height)
	var center := (top + bottom) * 0.5 + up

	if data.texture and not is_ghost:
		var tex_size := data.texture.get_size()
		draw_texture(data.texture, Vector2(-tex_size.x * 0.5, -tex_size.y), tint)
	else:
		var c := data.color
		# Socle (emprise au sol)
		draw_colored_polygon(_poly, Color(0, 0, 0, 0.25) * tint)
		# Face gauche, face droite, dessus
		draw_colored_polygon(PackedVector2Array([left, bottom, bottom + up, left + up]), c.darkened(0.25) * tint)
		draw_colored_polygon(PackedVector2Array([bottom, right, right + up, bottom + up]), c.darkened(0.45) * tint)
		draw_colored_polygon(PackedVector2Array([top + up, right + up, bottom + up, left + up]), c.lightened(0.1) * tint)
		draw_polyline(PackedVector2Array([top + up, right + up, bottom + up, left + up, top + up]), c.darkened(0.6) * tint, 1.0)

	if selected:
		var sel := Color("ffeaa7")
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), sel, 2.0)
		draw_polyline(PackedVector2Array([top + up, right + up, bottom + up, left + up, top + up]), sel, 2.0)
		draw_line(left, left + up, sel, 2.0)
		draw_line(bottom, bottom + up, sel, 2.0)
		draw_line(right, right + up, sel, 2.0)
		if data.bin_radius > 0:
			# Zone couverte par la poubelle
			var r := data.bin_radius
			var zone := world.footprint_polygon(origin - Vector2i(r, r), Vector2i(2 * r + 1, 2 * r + 1))
			var pts := PackedVector2Array()
			for p in zone:
				pts.append(p - position)
			pts.append(pts[0])
			draw_polyline(pts, Color(1, 1, 1, 0.5), 1.5)

	# Icône du bâtiment sur le toit
	if data.icon != "" and data.texture == null:
		var isz := int(clampf(10.0 + data.size.x * data.size.y * 2.0, 14.0, 30.0))
		var ic := UiTheme.icon_font()
		var icw := ic.get_string_size(data.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x
		var at := center + Vector2(-icw * 0.5, isz * 0.4)
		draw_string_outline(ic, at, data.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, isz, 4, Color(0, 0, 0, 0.35 * tint.a))
		draw_string(ic, at, data.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, isz, Color(1, 1, 1, 0.95 * tint.a))

	if is_ghost:
		return

	# Niveau d'amélioration : petites étoiles au-dessus
	if level > 1:
		var stars := ""
		for i in level - 1:
			stars += UiTheme.I_STAR
		_draw_centered(UiTheme.icon_font(), stars, center + Vector2(0, -18), 13, UiTheme.ACCENT)

	# Indicateur d'activité : une barre qui tourne quand l'attraction fonctionne
	if running:
		var r := minf(20.0, (right.x - left.x) * 0.2)
		var dir := Vector2(cos(_spin), sin(_spin) * 0.5) * r
		draw_line(center - dir, center + dir, Color.WHITE, 3.0)

	var font := UiTheme.font_bold()
	if broken:
		_draw_centered(font, "EN PANNE", center + Vector2(0, -10), 13, Color("ff7675"))
		var t := Time.get_ticks_msec() / 400.0
		for i in 3:
			var p := center + Vector2(sin(t + i) * 6.0 + (i - 1) * 6.0, -22.0 - fmod(t * 6.0 + i * 5.0, 15.0))
			draw_circle(p, 3.0, Color(0.3, 0.3, 0.3, 0.6))
		return

	if selected:
		_draw_centered(UiTheme.font_bold(), data.display_name, center + Vector2(0, -26), 14, Color.WHITE)
	if data.is_usable() and not queue.is_empty():
		_draw_centered(UiTheme.font_bold(), "%d" % queue.size(), center + Vector2(14, 14), 11, Color(1, 1, 0.7))
	if can_break() and condition < BREAKDOWN_THRESHOLD:
		_draw_centered(UiTheme.icon_font(), UiTheme.I_WARNING, center + Vector2(-16, 14), 13, Color("fab1a0"))


func _draw_centered(font: Font, text: String, at: Vector2, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
