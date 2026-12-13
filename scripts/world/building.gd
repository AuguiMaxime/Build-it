class_name Building
extends Node2D
## Un bâtiment posé sur la grille : file d'attente, cycles, usure et pannes.
## Dessine un bloc iso placeholder tant que BuildingData.texture est vide.

signal broke_down(b: Building)

const BREAKDOWN_THRESHOLD := 45.0 ## sous cet état (%), risque de panne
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
## Orientation : 0 = façade vers +v (avant-gauche), 1 = +u (avant-droite), 2 = -v, 3 = -u
var rot: int = 0
var broken := false
## Cassé par un visiteur mécontent (banc, poubelle, lampadaire, décor) : à réparer par un mécanicien
var vandalized := false
## Bonus d'attrait des décors à thème proches (0..0.3) et thème dominant
var theme_bonus := 0.0
var theme_name: StringName = &""
## Zoo : animaux (ids d'espèces), sol de l'enclos, bien-être (0..100),
## nourriture (0..100), besoins remplis (clé -> 0..1) et problèmes à afficher
var animals: Array[StringName] = []
var habitat: String = "prairie"
var welfare: float = 80.0
var fed: float = 100.0
var needs_met: Dictionary = {}
var problems: PackedStringArray = []
## Bien-être par espèce (id -> 0..100)
var species_welfare: Dictionary = {}
var keeper_assigned := false
## Élément naturel de la carte (arbre de forêt...) : rien à rembourser
var natural := false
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


func setup(d: BuildingData, o: Vector2i, w: IsoWorld, ghost := false, r := 0) -> void:
	data = d
	world = w
	is_ghost = ghost
	rot = r
	ticket_price = d.ticket_price
	move_to(o)


func move_to(o: Vector2i) -> void:
	origin = o
	var poly := world.footprint_polygon(origin, fsize())
	# L'origine du nœud = pointe basse, pour un tri en Y correct.
	position = poly[2]
	# Sur une colline : on dessine plus haut, mais on trie toujours selon le pied au sol
	var lift := Vector2(0, world.height_px(o))
	_poly = PackedVector2Array()
	for p in poly:
		_poly.append(p - position - lift)
	queue_redraw()


func cells() -> Array[Vector2i]:
	return world.footprint_cells(origin, fsize())


func fsize() -> Vector2i:
	return data.footprint(rot)


func set_rot(r: int) -> void:
	rot = posmod(r, 4)
	move_to(origin)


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
	if vandalized:
		return 0.0
	var a := data.appeal * (1.0 + 0.3 * (level - 1)) * (1.0 + theme_bonus)
	if data.is_enclosure():
		a = animals_appeal() * (1.0 + 0.15 * (level - 1))
		a *= (0.3 + 0.7 * welfare / 100.0) * float(GameState.mod("appeal_zoo", 1.0))
	return a


## Attrait brut des animaux : le premier de chaque espèce compte plein, les suivants 60 %
func animals_appeal() -> float:
	var seen := {}
	var a := 0.0
	for id in animals:
		var info := Animals.info(id)
		a += info.appeal * (0.6 if seen.has(id) else 1.0)
		seen[id] = true
	return a


func animal_count(id: StringName) -> int:
	return animals.count(id)


## Cases demandées par les animaux / cases de l'enclos
func space_used() -> int:
	var n := 0
	for id in animals:
		n += int(Animals.info(id).space)
	return n


func space_total() -> int:
	return data.size.x * data.size.y


## Nourriture des animaux par jour
func food_cost() -> int:
	var n := 0
	for id in animals:
		n += int(Animals.info(id).food)
	return n


func capacity() -> int:
	if data.capacity <= 0:
		return 0
	return int(round(data.capacity * (1.0 + 0.35 * (level - 1))))


func throughput() -> float:
	var c := capacity()
	return 0.0 if c <= 0 else c / (data.duration + 2.0)


func upkeep() -> int:
	if natural:
		return 0
	if data.is_enclosure():
		return pen_upkeep()
	return int(data.upkeep * (1.0 + 0.4 * (level - 1)) * float(GameState.mod("upkeep", 1.0)))


## Entretien d'un enclos : selon sa taille et son sol
func pen_upkeep() -> int:
	var rate: int = Animals.HABITATS.get(habitat, Animals.HABITATS.prairie).cell_cost
	return int(space_total() * rate * (1.0 + 0.2 * (level - 1)) * float(GameState.mod("upkeep", 1.0)))


## Coût quotidien total (entretien + nourriture des animaux)
func daily_cost() -> int:
	return upkeep() + (food_cost() if data.is_enclosure() else 0)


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
	if natural:
		return 0
	var t := data.cost
	for id in animals:
		t += int(Animals.info(id).price)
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
	vandalized = false
	mechanic_assigned = false
	queue_redraw()
	_try_start()


func is_open() -> bool:
	if data.is_enclosure() and animals.is_empty():
		return false
	if vandalized:
		return false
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
	if broken or (data.art in BuildingArt.ALWAYS_ANIMATED):
		queue_redraw() # fumée, eau...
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
				var gain := int(round(ticket_price * float(GameState.mod("shop_income", 1.0))))
				GameState.earn(gain, "attractions" if data.is_ride() else "boutiques")
				world.float_text(global_position + Vector2(randf_range(-10, 10), -data.height - 8), "+%d $" % gain, UiTheme.MONEY)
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
		tint = Color(0.75, 1.0, 0.75, 0.7) if ghost_valid else Color(1.0, 0.45, 0.45, 0.7)
	elif broken or vandalized:
		tint = Color(0.65, 0.6, 0.6)

	var top := _poly[0]
	var right := _poly[1]
	var bottom := _poly[2]
	var left := _poly[3]

	# Emprise au sol : verte/rouge pour l'aperçu, dorée si sélectionné
	if is_ghost:
		draw_colored_polygon(_poly, Color(0.3, 1.0, 0.4, 0.25) if ghost_valid else Color(1.0, 0.2, 0.2, 0.3))
	if selected or is_ghost:
		var sel := Color("ffeaa7") if selected else (Color("55efc4") if ghost_valid else Color("ff7675"))
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), sel, 2.0, true)

	var art_top := data.height
	if data.texture and not is_ghost:
		var tex_size := data.texture.get_size()
		draw_texture(data.texture, Vector2(-tex_size.x * 0.5, -tex_size.y), tint)
	else:
		var t := Time.get_ticks_msec() / 1000.0
		art_top = BuildingArt.draw(self, data, top, tint, t, running and not broken, level if not is_ghost else 1, rot)

	if selected and data.bin_radius > 0:
		# Zone couverte par la poubelle
		var r := data.bin_radius
		var zone := world.footprint_polygon(origin - Vector2i(r, r), Vector2i(2 * r + 1, 2 * r + 1))
		var pts := PackedVector2Array()
		for q in zone:
			pts.append(q - position)
		pts.append(pts[0])
		draw_polyline(pts, Color(1, 1, 1, 0.5), 1.5)

	if is_ghost:
		return

	var center := (top + bottom) * 0.5 + Vector2(0, -art_top)
	var font := UiTheme.font_bold()
	if vandalized:
		_draw_centered(font, "VANDALISÉ", center + Vector2(0, -4), 12, Color("fdcb6e"))
		draw_line(center + Vector2(-8, 4), center + Vector2(8, 16), Color("2d3436"), 2.0)
		draw_line(center + Vector2(8, 4), center + Vector2(-8, 16), Color("2d3436"), 2.0)
		return
	if broken:
		_draw_centered(font, "EN PANNE", center + Vector2(0, -4), 13, Color("ff7675"))
		var tt := Time.get_ticks_msec() / 400.0
		for i in 3:
			var q := center + Vector2(sin(tt + i) * 6.0 + (i - 1) * 6.0, 8.0 - fmod(tt * 6.0 + i * 5.0, 15.0))
			draw_circle(q, 3.0, Color(0.3, 0.3, 0.3, 0.6))
		return

	if selected:
		_draw_centered(font, data.display_name, center + Vector2(0, -6), 14, Color.WHITE)
	var base := (top + bottom) * 0.5
	if data.is_usable() and not queue.is_empty():
		# Pastille "file d'attente" : icône + nombre
		var txt := "%d" % queue.size()
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var pill := Rect2(base + Vector2(-(tw + 20) * 0.5, 4), Vector2(tw + 20, 14))
		var full := queue.size() >= data.max_queue
		draw_rect(pill, Color(0.1, 0.12, 0.2, 0.75) if not full else Color(0.75, 0.2, 0.2, 0.85))
		draw_string(UiTheme.icon_font(), pill.position + Vector2(3, 12), UiTheme.I_PEOPLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.9))
		draw_string(font, pill.position + Vector2(16, 11.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	if data.is_enclosure() and not animals.is_empty() and welfare < 50.0:
		_draw_centered(UiTheme.icon_font(), UiTheme.I_SAD, center + Vector2(0, 6), 16, Color("fab1a0"))
	if can_break() and condition < BREAKDOWN_THRESHOLD:
		_draw_centered(UiTheme.icon_font(), UiTheme.I_WARNING, center + Vector2(0, 6), 14, Color("fab1a0"))


func _draw_centered(font: Font, text: String, at: Vector2, size: int, color: Color) -> void:
	text = tr(text)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)



## Petits objets qu'un visiteur furieux peut casser
func can_vandalize() -> bool:
	if vandalized or is_ghost:
		return false
	if data.is_enclosure() or data.is_ride() or data.cost > 800:
		return false
	return data.kind == BuildingData.Kind.DECOR or data.bin_radius > 0 or data.art == &"bench"


func vandalize() -> void:
	vandalized = true
	queue_redraw()
	if world and data.theme != &"":
		world.update_themes()
