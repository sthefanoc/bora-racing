class_name Explosion extends Node2D
## Placeholder for an exploding car: a cloud that grows and fades, and pieces of the car that
## fly off. It stays small and changes slowly, without a flash, and then frees itself.

## In seconds.
const DURATION := 0.9
## Radius of the cloud in the end, in px.
const CLOUD_RADIUS := 26.0
const CLOUD_COLOR := Color(0.95, 0.5, 0.15)
const SMOKE_COLOR := Color(0.25, 0.25, 0.27)
const PIECE_COUNT := 9
const PIECE := Rect2(-4, -2.5, 8, 5)
const EDGE_COLOR := Color(0.05, 0.06, 0.08)

var color := Color.WHITE

var _age := 0.0
# Which way each piece flies, how far in px, and how much it turns.
var _directions: Array[Vector2] = []
var _turns: Array[float] = []


## Returns an explosion at the place of [param car] in its color. Add it to the scene.
static func of(car: Car) -> Explosion:
	var explosion := Explosion.new()
	explosion.position = car.global_position
	explosion.color = (car.get_node(^"Body") as Polygon2D).color
	return explosion


func _ready() -> void:
	# Above the cars, like their tags.
	z_index = 1
	for i: int in PIECE_COUNT:
		var angle := TAU * (i + randf()) / PIECE_COUNT
		_directions.append(Vector2.from_angle(angle) * randf_range(22.0, 46.0))
		_turns.append(randf_range(-6.0, 6.0))


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var progress := clampf(_age / DURATION, 0.0, 1.0)
	# Fast at first, then slower.
	var way := 1.0 - (1.0 - progress) * (1.0 - progress)
	var cloud := CLOUD_COLOR.lerp(SMOKE_COLOR, progress)
	draw_circle(Vector2.ZERO, lerpf(8.0, CLOUD_RADIUS, way),
			Color(cloud, 0.8 * (1.0 - progress)), true, -1.0, true)
	for i: int in PIECE_COUNT:
		draw_set_transform(_directions[i] * way, _turns[i] * way)
		draw_rect(PIECE.grow(1.0), Color(EDGE_COLOR, 1.0 - progress * progress))
		draw_rect(PIECE, Color(color, 1.0 - progress * progress))
