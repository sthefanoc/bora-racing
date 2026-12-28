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


## Returns the filled part of the upper and of the lower bar, in px.
func get_bars() -> Array[Rect2]:
	var height := (size.y - GAP) / 2.0
	return [
		Rect2(0.0, 0.0, size.x * _now / 100.0, height),
		Rect2(0.0, height + GAP, size.x * _then / 100.0, height),
	]


func _draw() -> void:
	var bars := get_bars()
	for i: int in bars.size():
		draw_rect(Rect2(bars[i].position, Vector2(size.x, bars[i].size.y)), BACK_COLOR)
		draw_rect(bars[i], [NOW_COLOR, THEN_COLOR][i] as Color)
