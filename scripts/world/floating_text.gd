class_name FloatingText
extends Node2D
## Texte qui monte et s'efface (ex. "+5 $" au-dessus d'une boutique).

const DURATION := 1.1

var _text := ""
var _color := Color.WHITE
var _t := 0.0


func setup(text: String, color: Color) -> void:
	_text = tr(text)
	_color = color


func _process(delta: float) -> void:
	_t += delta
	position.y -= delta * 28.0
	modulate.a = clampf(1.0 - (_t / DURATION) ** 2, 0.0, 1.0)
	if _t >= DURATION:
		queue_free()


func _draw() -> void:
	var font := UiTheme.font_bold()
	var size := 16
	var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, Vector2(-w * 0.5, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(-w * 0.5, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _color)
