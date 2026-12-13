class_name DayNight
extends Node
## Cycle jour / nuit : chaque journée de jeu se termine par un coucher de soleil et une
## courte nuit. Le monde est teinté (CanvasModulate) et les lampadaires, boutiques et
## attractions s'illuminent (halos additifs sur un calque qui suit la caméra).
## Désactivable dans les réglages (« Cycle jour/nuit »).

## Couleurs clés selon l'avancement de la journée (0..1)
const KEYS := [
	[0.00, Color(0.78, 0.80, 1.00)], # aube
	[0.08, Color(1, 1, 1)],
	[0.62, Color(1, 1, 1)],
	[0.74, Color(1.00, 0.80, 0.66)], # coucher de soleil
	[0.84, Color(0.42, 0.46, 0.72)], # nuit
	[0.94, Color(0.42, 0.46, 0.72)],
	[1.00, Color(0.78, 0.80, 1.00)],
]

var world: IsoWorld
var _modulate: CanvasModulate
var _glow_layer: CanvasLayer
var _glow: Node2D
var _night := 0.0 ## 0 = plein jour, 1 = pleine nuit


func setup(w: IsoWorld) -> void:
	world = w
	_modulate = CanvasModulate.new()
	add_child(_modulate)
	_glow_layer = CanvasLayer.new()
	_glow_layer.layer = 1
	_glow_layer.follow_viewport_enabled = true
	add_child(_glow_layer)
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glows)
	_glow_layer.add_child(_glow)


static func enabled() -> bool:
	return bool(Progress.settings.get("day_night", true))


static func tint_at(t: float) -> Color:
	for i in range(1, KEYS.size()):
		if t <= KEYS[i][0]:
			var a: Array = KEYS[i - 1]
			var b: Array = KEYS[i]
			return (a[1] as Color).lerp(b[1], (t - a[0]) / maxf(0.0001, b[0] - a[0]))
	return KEYS[0][1]


## 0..1 : à quel point il fait nuit (pour l'interface et les tests)
func night_amount() -> float:
	return _night


func _process(_delta: float) -> void:
	if world == null:
		return
	var col := tint_at(GameState.day_progress()) if enabled() else Color.WHITE
	_modulate.color = col
	_night = clampf((1.0 - col.g) / 0.54, 0.0, 1.0)
	_glow.visible = _night > 0.05
	if _glow.visible:
		_glow.queue_redraw()


func _draw_glows() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var k := _night
	for b in world.buildings:
		if b.is_ghost or b.vandalized:
			continue
		var d := b.data
		var at := world.to_global(world.cell_center(b.origin + d.size / 2)) - Vector2(0, world.height_px(b.origin))
		if d.art == &"lamp":
			_halo(at + Vector2(0, -34), 46.0, Color(1.0, 0.85, 0.5), 0.55 * k)
			_halo(at, 30.0, Color(1.0, 0.8, 0.45), 0.25 * k)
		elif d.sells() and not d.is_ride():
			_halo(at + Vector2(0, -10), 26.0 + d.size.x * 8.0, Color(1.0, 0.75, 0.4), 0.35 * k)
		elif d.is_ride() and not d.is_enclosure() and b.is_open():
			# Les manèges clignotent de mille feux
			var flick := 0.8 + 0.2 * sin(t * 4.0 + b.origin.x)
			_halo(at + Vector2(0, -20), 30.0 + d.size.x * 12.0, d.accent.lerp(Color.WHITE, 0.3), 0.3 * k * flick)
	if world.entrance_cell.x >= 0:
		_halo(world.to_global(world.cell_center(world.entrance_cell)) + Vector2(0, -20), 60.0, Color(1, 0.9, 0.6), 0.4 * k)


## Halo doux : quelques disques concentriques de plus en plus transparents
func _halo(at: Vector2, r: float, col: Color, strength: float) -> void:
	for i in 4:
		var f := 1.0 - i * 0.22
		_glow.draw_set_transform(at, 0.0, Vector2(1.0, 0.6))
		_glow.draw_circle(Vector2.ZERO, r * f, Color(col.r, col.g, col.b, strength * 0.28))
	_glow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
