class_name ChargeNotice extends Node2D
## Tells that a car has just got a charge: a bolt and "+1" that rise above the car and fade.
## At the top of the screen, where there is no room above, they sink below it.
## It frees itself.

## In seconds.
const DURATION := 0.9
## How far it rises, in px.
const WAY := 26.0
const FONT_SIZE := 22
## From the car to the bottom of the text, in px.
const ABOVE := 30.0
const BELOW := 48.0
const EDGE_COLOR := Color(0.05, 0.06, 0.08)

var color := Color.WHITE

var _age := 0.0


## Returns a notice at the place of [param car] in the color of its player. Add it to the
## scene.
static func of(car: Car) -> ChargeNotice:
	var notice := ChargeNotice.new()
	notice.position = car.global_position
	notice.color = Player.get_color_of(car)
	return notice


func _ready() -> void:
	# Above the cars, like their tags.
	z_index = 1


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var progress := clampf(_age / DURATION, 0.0, 1.0)
	var alpha := 1.0 - progress * progress
	# With the height of the text on top.
	var has_room := global_position.y > ABOVE + WAY + FONT_SIZE
	draw_set_transform(Vector2(0.0, -ABOVE - WAY * progress if has_room
			else BELOW + WAY * progress))
	var bolt := ChargingStrip.get_bolt(Vector2(-16.0, -8.0), 24.0)
	var outline := bolt.duplicate()
	outline.append(bolt[0])
	draw_polyline(outline, Color(EDGE_COLOR, alpha), 5.0, true)
	draw_colored_polygon(bolt, Color(color, alpha))
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2.ZERO, "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6,
			Color(EDGE_COLOR, alpha))
	draw_string(font, Vector2.ZERO, "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color(color, alpha))
