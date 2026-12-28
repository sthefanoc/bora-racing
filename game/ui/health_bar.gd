class_name HealthBar extends Control
## Shows the health of a car: the mark of its player, and a bar with the number in it. The
## number is what is left, and the length is the share of what the car had when it was new.

const FONT_SIZE := 20
const MARK_FONT_SIZE := 16
const EDGE_COLOR := Color(0.08, 0.12, 0.1)
const EMPTY_COLOR := Color(0.24, 0.27, 0.26)
## In px.
const EDGE_WIDTH := 2.0
const OUTLINE_SIZE := 6
## Between the mark and the bar, in px.
const GAP := 6.0

# What it shows now, so that it only draws when something changes.
var _health := 0
var _share := 0.0
var _color := Color.WHITE
var _mark := ""


## Shows [param health] in the color of the car's [Player], and that player's mark.
func show_health(health: CarHealth) -> void:
	var player := Player.of(health.car)
	var mark := player.get_mark() if player != null else ""
	var color := Player.get_color_of(health.car)
	# A car that still drives has at least 1.
	var number := ceili(health.health)
	var share := health.health / health.get_most()
	if [number, share, color, mark] == [_health, _share, _color, _mark]:
		return
	_health = number
	_share = share
	_color = color
	_mark = mark
	queue_redraw()


## Returns the health that can be read, as a number.
func get_number() -> int:
	return _health


## Returns how full the bar is, from 0 to 1.
func get_share() -> float:
	return _share


## Returns the mark beside the bar.
func get_mark() -> String:
	return _mark


## Returns the color of the mark and the bar.
func get_color() -> Color:
	return _color


func _draw() -> void:
	var radius := size.y / 2.0
	draw_circle(Vector2(radius, radius), radius, EDGE_COLOR, true, -1.0, true)
	draw_circle(Vector2(radius, radius), radius - EDGE_WIDTH, _color, true, -1.0, true)
	_write(_mark, Rect2(0, 0, size.y, size.y), MARK_FONT_SIZE, EDGE_COLOR, 0)
	var bar := Rect2(size.y + GAP, 0, size.x - size.y - GAP, size.y)
	draw_rect(bar, EDGE_COLOR)
	bar = bar.grow(-EDGE_WIDTH)
	draw_rect(bar, EMPTY_COLOR)
	draw_rect(Rect2(bar.position, bar.size * Vector2(_share, 1.0)), _color)
	_write(str(_health), bar, FONT_SIZE, Color.WHITE, OUTLINE_SIZE)


## Writes [param text] in the middle of [param place].
func _write(text: String, place: Rect2, font_size: int, color: Color, outline: int) -> void:
	var font := get_theme_default_font()
	var height := font.get_ascent(font_size) - font.get_descent(font_size)
	var start := Vector2(place.position.x, place.get_center().y + height / 2.0)
	if outline > 0:
		draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, place.size.x,
				font_size, outline, EDGE_COLOR)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, place.size.x, font_size, color)
