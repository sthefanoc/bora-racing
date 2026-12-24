class_name PlayerMarker extends Node2D
## Shows whose car this is: paints the car in the player's color with a thin dark
## outline, and shows a tag with the player's number above it. Without a [Player] the
## car keeps its own color and has neither.
##
## The scene sets top_level, so the tag does not turn with the car. It moves in the
## physics step like the car, and Godot interpolates both the same way.

## Radius of the tag, in px.
const RADIUS := 8.0
## Space between the car's outline and the tag, in px.
const GAP := 1.0
## Keeps two cars apart where they overlap, and a car apart from the grass.
const OUTLINE_COLOR := Color(0.05, 0.06, 0.08)
## In px. Half of it lies under the car.
const OUTLINE_WIDTH := 3.0

## Whose number and color to show. Null shows nothing. Set it before the car enters
## the scene tree, and read it with [method Player.of].
@export var player: Player
@export var car: Car
## Drawn in the car, so it turns with it.
@export var outline: Line2D

@onready var _number: Label = $Number
@onready var _car_size: Vector2 = \
		((car.get_node(^"Collision") as CollisionShape2D).shape as RectangleShape2D).size


func _ready() -> void:
	visible = player != null
	outline.visible = visible
	set_physics_process(visible)
	if visible:
		(car.get_node(^"Body") as Polygon2D).color = player.color
		outline.default_color = OUTLINE_COLOR
		outline.width = OUTLINE_WIDTH
		# Colors the circle below, but not the number, which is a child.
		self_modulate = player.color
		_number.text = str(player.number)
		_follow()


# process_physics_priority in the scene makes this run after all cars have moved, so
# the tag also keeps up with a car that another one pushes.
func _physics_process(_delta: float) -> void:
	_follow()


# The car passes this on when it is put somewhere else. Moving there first and then
# resetting keeps the tag from sliding over from the old place.
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESET_PHYSICS_INTERPOLATION and is_node_ready() and visible:
		_follow()
		# Calling reset_physics_interpolation() here would notify this node again.
		RenderingServer.canvas_item_reset_physics_interpolation(get_canvas_item())


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color.WHITE, true, -1.0, true)


# Keeps the tag as close to the car as its direction allows, to hide little road.
func _follow() -> void:
	var angle := car.global_rotation
	var half_height := (absf(sin(angle)) * _car_size.x + absf(cos(angle)) * _car_size.y) / 2.0
	var distance := half_height + OUTLINE_WIDTH / 2.0 + GAP + RADIUS
	global_position = car.global_position + Vector2.UP * distance
