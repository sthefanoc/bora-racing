class_name RatingBar extends Control
## Two thin bars, one above the other, to compare ratings from 0 to 100: what it is now,
## and below it what it would be.

const BACK_COLOR := Color(1, 1, 1, 0.12)
const NOW_COLOR := Color(0.75, 0.78, 0.82)
const THEN_COLOR := Color(1, 0.8, 0.2)
## Between the two bars, in px.
const GAP := 3.0

var _now := 0
var _then := 0


func show_ratings(now: int, then: int) -> void:
	_now = now
	_then = then
	queue_redraw()


func _draw() -> void:
	var height := (size.y - GAP) / 2.0
	_draw_bar(0.0, height, _now, NOW_COLOR)
	_draw_bar(height + GAP, height, _then, THEN_COLOR)


func _draw_bar(top: float, height: float, rating: int, color: Color) -> void:
	draw_rect(Rect2(0.0, top, size.x, height), BACK_COLOR)
	draw_rect(Rect2(0.0, top, size.x * rating / 100.0, height), color)
