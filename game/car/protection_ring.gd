extends Node2D
## Shows that a car is safe after an explosion: a ring around it that gets shorter until the
## time is over. It does not blink, and its shape tells enough without its color.

const RADIUS := 21.0
const WIDTH := 3.0
const COLOR := Color(0.95, 0.95, 0.92)
const EDGE_COLOR := Color(0.05, 0.06, 0.08)

@export var health: CarHealth


func _process(_delta: float) -> void:
	visible = health.protected_for > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var length := TAU * minf(health.protected_for / CarHealth.PROTECTION, 1.0)
	for line: Array in [[WIDTH + 3.0, EDGE_COLOR], [WIDTH, COLOR]]:
		draw_arc(Vector2.ZERO, RADIUS, -length / 2.0, length / 2.0, 48,
				line[1] as Color, line[0] as float, true)
