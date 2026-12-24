@tool
class_name Track extends Node2D
## Builds a circuit around its racing line, in the editor and in the game.
##
## Drag the points of RacingLine to change the layout. The visible road and the
## walls come from the same outlines, so they always match.

const GRASS_COLOR := Color(0.23, 0.42, 0.29)
const ROAD_COLOR := Color(0.2, 0.21, 0.25)
const EDGE_COLOR := Color(0.93, 0.93, 0.9)
const EDGE_WIDTH := 4.0
## The 1280 x 720 view and the solid ground around it. The extra 200 px keep the
## wall thick where the road runs close to the edge of the view.
const GROUND := Rect2(-200, -200, 1680, 1120)

## Names this layout in saves, in snake_case. Every layout has its own. Changing it
## loses the best times on the track, and players never see it.
@export var id: StringName

@export_range(60, 300, 5, "suffix:px") var road_width := 140.0:
	set(value):
		road_width = value
		_queue_build()

var _outer_edge := PackedVector2Array()
var _inner_edge := PackedVector2Array()
var _build_queued := false

@onready var _walls: StaticBody2D = $Walls
@onready var _racing_line: Path2D = $RacingLine


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		_racing_line.curve.changed.connect(_queue_build)


func _draw() -> void:
	draw_rect(GROUND, GRASS_COLOR)
	if _outer_edge.is_empty():
		return
	draw_colored_polygon(_outer_edge, ROAD_COLOR)
	draw_colored_polygon(_inner_edge, GRASS_COLOR)
	for edge: PackedVector2Array in [_outer_edge, _inner_edge]:
		var closed := edge.duplicate()
		closed.append(edge[0])
		draw_polyline(closed, EDGE_COLOR, EDGE_WIDTH, true)


## Dragging a curve point reports many changes per frame. Build once for all.
func _queue_build() -> void:
	if is_node_ready() and not _build_queued:
		_build_queued = true
		_build.call_deferred()


func _build() -> void:
	_build_queued = false
	var line := _racing_line.curve.tessellate(6, 2.0)
	# The curve ends where it starts. Polygons close themselves.
	line.remove_at(line.size() - 1)
	var outer := Geometry2D.offset_polygon(line, road_width / 2, Geometry2D.JOIN_ROUND)
	var inner := Geometry2D.offset_polygon(line, -road_width / 2, Geometry2D.JOIN_ROUND)
	if outer.size() != 1 or inner.size() != 1:
		push_error("The road overlaps itself. Move the RacingLine points apart.")
		return
	_outer_edge = outer[0]
	_inner_edge = inner[0]
	_build_walls()
	queue_redraw()


## Fills everything except the road. The nodes have no owner, so the editor shows
## them without saving them into the scene.
func _build_walls() -> void:
	for child in _walls.get_children():
		child.free()
	_add_wall(_inner_edge)
	# A collision polygon cannot have a hole, so the outside is two halves.
	var half := Vector2(GROUND.size.x / 2, GROUND.size.y)
	for corner: Vector2 in [GROUND.position, GROUND.position + Vector2(half.x, 0)]:
		var ground := PackedVector2Array([
			corner, corner + Vector2(half.x, 0), corner + half, corner + Vector2(0, half.y),
		])
		for piece in Geometry2D.clip_polygons(ground, _outer_edge):
			_add_wall(piece)


func _add_wall(polygon: PackedVector2Array) -> void:
	var wall := CollisionPolygon2D.new()
	wall.polygon = polygon
	_walls.add_child(wall)
