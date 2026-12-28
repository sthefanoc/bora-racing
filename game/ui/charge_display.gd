class_name ChargeDisplay extends Control
## Shows the charges of a car: their number, and one cell for each that it can have. A full
## cell has the color of the player and a bolt in it, an empty one is dark.

const FONT_SIZE := 20
const NOTICE_FONT_SIZE := 18
const EDGE_COLOR := Color(0.08, 0.12, 0.1)
const EMPTY_COLOR := Color(0.24, 0.27, 0.26)
## In px.
const NUMBER_WIDTH := 18.0
const GAP := 3.0
const EDGE_WIDTH := 2.0
const OUTLINE_SIZE := 6
## Tells that there was nothing to spend.
const EMPTY_TEXT := "empty"
## How long that stays, in seconds.
const EMPTY_SECONDS := 0.8

# What it shows now, so that it only draws when something changes.
var _amount := 0
var _color := Color.WHITE
var _charge: CarCharge
var _empty_left := 0.0


func _process(delta: float) -> void:
	if _empty_left > 0.0:
		_empty_left -= delta
		if _empty_left <= 0.0:
			queue_redraw()


## Shows [param charge] in the color of the car's [Player].
func show_charge(charge: CarCharge, car: Car) -> void:
	if charge != _charge:
		_charge = charge
		charge.missing.connect(_on_missing)
	var color := Player.get_color_of(car)
	if charge.amount == _amount and color == _color:
		return
	if charge.amount > 0:
		_empty_left = 0.0
	_amount = charge.amount
	_color = color
	queue_redraw()


## Returns the number of charges that can be read.
func get_number() -> int:
	return _amount


## Returns the color of the full cells.
func get_color() -> Color:
	return _color


## Returns whether it says now that there was nothing to spend.
func is_saying_empty() -> bool:
	return _empty_left > 0.0


func _on_missing() -> void:
	_empty_left = EMPTY_SECONDS
	queue_redraw()


func _draw() -> void:
	_write(str(_amount), Rect2(0, 0, NUMBER_WIDTH, size.y), FONT_SIZE)
	var left := NUMBER_WIDTH + GAP
	var width := (size.x - left + GAP) / CarCharge.MOST - GAP
	for i: int in CarCharge.MOST:
		var cell := Rect2(left + i * (width + GAP), 0, width, size.y)
		draw_rect(cell, EDGE_COLOR)
		draw_rect(cell.grow(-EDGE_WIDTH), _color if i < _amount else EMPTY_COLOR)
		if i < _amount:
			draw_colored_polygon(
					ChargingStrip.get_bolt(cell.get_center(), size.y - 6.0), EDGE_COLOR)
	if is_saying_empty():
		_write(EMPTY_TEXT, Rect2(left, 0, size.x - left, size.y), NOTICE_FONT_SIZE)


## Writes [param text] in the middle of [param place].
func _write(text: String, place: Rect2, font_size: int) -> void:
	var font := get_theme_default_font()
	var height := font.get_ascent(font_size) - font.get_descent(font_size)
	var start := Vector2(place.position.x, place.get_center().y + height / 2.0)
	draw_string_outline(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, place.size.x,
			font_size, OUTLINE_SIZE, EDGE_COLOR)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_CENTER, place.size.x, font_size)
