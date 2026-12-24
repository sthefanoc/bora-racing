@tool
class_name Gate extends Node2D
## A line across the road that notices cars crossing it in race direction.
##
## Its +X axis is the race direction. After each physics tick it compares where
## the center of every watched car was and is, so only real motion counts. The way
## a car is facing does not matter.

## Emitted when [param car] crosses in race direction, in the tick it happens and
## after all cars have moved. The crossing was [param seconds_ago] seconds before
## the end of that tick, which tells apart cars that cross in the same tick.
signal crossed(car: Car, seconds_ago: float)

## A car never moves farther in a tick than its velocity takes it, apart from
## being pushed out of a wall by a fraction of a px. A longer move is a reset.
const PUSH_OUT := 1.0
const SQUARE_SIZE := 8.0
const PAINT_COLORS: Array[Color] = [Color(0.93, 0.93, 0.9), Color(0.1, 0.1, 0.12)]

## Length of the line. It has to reach from wall to wall.
@export_range(60, 300, 1, "suffix:px") var width := 140.0:
	set(value):
		width = value
		queue_redraw()
## Paints a checkered line on the road. Other gates show only in the editor.
@export var is_finish := false:
	set(value):
		is_finish = value
		queue_redraw()

# Where each watched car was after the last tick, in global coordinates.
var _last_positions: Dictionary[Car, Vector2] = {}


func _ready() -> void:
	# After the cars have moved (0) and pushed each other (1), so that a crossing is
	# reported in the tick it happens.
	process_physics_priority = 2


func _physics_process(delta: float) -> void:
	for car: Car in _last_positions:
		var from := _last_positions[car]
		var to := car.global_position
		_last_positions[car] = to
		if from.distance_to(to) > car.velocity.length() * delta + PUSH_OUT:
			continue
		var fraction := get_crossing(from, to)
		if fraction >= 0.0:
			crossed.emit(car, (1.0 - fraction) * delta)


func _draw() -> void:
	if is_finish:
		_draw_finish_line()
	elif Engine.is_editor_hint():
		draw_line(Vector2(0, -width / 2), Vector2(0, width / 2), Color.CYAN, 2.0)
		draw_line(Vector2.ZERO, Vector2(20, 0), Color.CYAN, 2.0)


## Starts reporting [param car], which must be in the scene tree and stay there as
## long as the gate.
func watch(car: Car) -> void:
	_last_positions[car] = car.global_position


## Returns how far along the way from [param from] to [param to] the line is
## crossed in race direction, from 0 to 1, or -1 if it is not. Both are global.
func get_crossing(from: Vector2, to: Vector2) -> float:
	var start := to_local(from)
	var end := to_local(to)
	# A car that stops exactly on the line has crossed it. Driving on from there
	# does not count again.
	if start.x >= 0.0 or end.x < 0.0:
		return -1.0
	var fraction := start.x / (start.x - end.x)
	# The line has ends, because other parts of the road can lie beyond them.
	if absf(lerpf(start.y, end.y, fraction)) > width / 2:
		return -1.0
	return fraction


func _draw_finish_line() -> void:
	# Whole squares only, so the paint can end a little before the road edge.
	var rows := floori(width / SQUARE_SIZE)
	var top := -rows * SQUARE_SIZE / 2
	for row: int in rows:
		for column: int in 2:
			var corner := Vector2((column - 1) * SQUARE_SIZE, top + row * SQUARE_SIZE)
			draw_rect(Rect2(corner, Vector2.ONE * SQUARE_SIZE), PAINT_COLORS[(row + column) % 2])
