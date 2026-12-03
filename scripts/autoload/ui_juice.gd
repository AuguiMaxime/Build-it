extends Node
## Finitions « mobile » appliquées automatiquement à toute l'interface :
## - chaque bouton s'enfonce légèrement quand on appuie et vibre (téléphone) ;
## - chaque zone qui défile se fait glisser au doigt, avec inertie (DragScroll) ;
## - les panneaux peuvent apparaître en douceur (animate_on_show).
## Autoload accessible via `UiJuice`.

const HAPTIC_MS := 8
var haptics := true


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		_setup_button(n)
	elif n is ScrollContainer:
		_setup_scroll.call_deferred(n)


func _setup_button(b: BaseButton) -> void:
	if b.has_meta("juiced"):
		return
	b.set_meta("juiced", true)
	b.button_down.connect(_press_anim.bind(b, true))
	b.button_up.connect(_press_anim.bind(b, false))
	b.pressed.connect(_haptic)


func _press_anim(b: BaseButton, down: bool) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree() or b.disabled:
		return
	# Pas d'animation pour les boutons rangés dans un conteneur qui les replace
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	if down:
		tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.06).set_trans(Tween.TRANS_QUAD)
	else:
		tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _haptic() -> void:
	Sfx.play("click", -6.0)
	if haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(HAPTIC_MS)


func _setup_scroll(sc: ScrollContainer) -> void:
	if not is_instance_valid(sc) or sc.has_meta("drag_scroll"):
		return
	sc.set_meta("drag_scroll", true)
	var horizontal := sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED
	var d := DragScroll.attach(sc, horizontal)
	add_child(d)
	sc.tree_exiting.connect(d.queue_free)


## Animation d'apparition quand le panneau devient visible :
## "fade" (fondu + léger zoom), "right" / "left" / "up" (glisse depuis ce côté)
func animate_on_show(c: Control, style := "fade") -> void:
	c.visibility_changed.connect(_on_shown.bind(c, style))


func _on_shown(c: Control, style: String) -> void:
	if not is_instance_valid(c) or not c.visible:
		return
	var tw := c.create_tween().set_parallel(true)
	c.modulate.a = 0.0
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
	if style == "fade":
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2(0.96, 0.96)
		tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var offsets := {"right": Vector2(40, 0), "left": Vector2(-40, 0), "up": Vector2(0, 30)}
		var to := c.position
		c.position = to + offsets.get(style, Vector2.ZERO)
		tw.tween_property(c, "position", to, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
