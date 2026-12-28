extends Node2D
## Placeholder for a boost: a flame behind the car, as long as the boost is strong. It does
## not flicker.

const OUTER: Array[Vector2] = [Vector2(-15, -7), Vector2(-15, 7), Vector2(-38, 0)]
const INNER: Array[Vector2] = [Vector2(-15, -4), Vector2(-15, 4), Vector2(-28, 0)]
const OUTER_COLOR := Color(0.95, 0.5, 0.15)
const INNER_COLOR := Color(1.0, 0.92, 0.6)

@export var car: Car

# How strong the boost was when it was drawn.
var _drawn := 0.0


func _process(_delta: float) -> void:
	var strength := car.get_boost_strength()
	if strength != _drawn:
		_drawn = strength
		queue_redraw()


func _draw() -> void:
	if _drawn <= 0.0:
		return
	# Grows out of the back of the car.
	draw_set_transform(Vector2(-15.0 * (1.0 - _drawn), 0.0), 0.0, Vector2(_drawn, 1.0))
	draw_colored_polygon(PackedVector2Array(OUTER), OUTER_COLOR)
	draw_colored_polygon(PackedVector2Array(INNER), INNER_COLOR)
