@tool
class_name ChargingStrip extends Gate
## A painted strip on the longer way around a bend. A car that drives over it in race
## direction gets a charge, see [Charging].
##
## The line of the gate runs through the middle of the paint. It is a bit longer than the
## paint, so that it is enough to touch the strip with the side of the car.

## In px.
const LENGTH := 44.0
## Half the width of a car.
const REACH := 7.0
const LINE_WIDTH := 3.0
const EDGE_COLOR := Color(0.95, 0.95, 0.92)
const FILL_COLOR := Color(0.1, 0.33, 0.45)
## A lightning bolt, 1 px high.
const BOLT: Array[Vector2] = [
	Vector2(0.12, -0.5), Vector2(-0.3, 0.08), Vector2(-0.03, 0.08),
	Vector2(-0.12, 0.5), Vector2(0.3, -0.1), Vector2(0.03, -0.1),
]


## Returns the bolt that stands for a charge, [param height] px high, around
## [param center].
static func get_bolt(center: Vector2, height: float) -> PackedVector2Array:
	return Transform2D(0.0, Vector2.ONE * height, 0.0, center) * PackedVector2Array(BOLT)


func _draw() -> void:
	var paint := Rect2(-LENGTH / 2.0, -width / 2.0 + REACH, LENGTH, width - 2.0 * REACH)
	draw_rect(paint, FILL_COLOR)
	draw_rect(paint.grow(-LINE_WIDTH / 2.0), EDGE_COLOR, false, LINE_WIDTH)
	# Upright on the screen, however the road runs.
	draw_set_transform(Vector2.ZERO, -global_rotation)
	draw_colored_polygon(get_bolt(Vector2.ZERO, minf(LENGTH, paint.size.y) - 8.0), EDGE_COLOR)
