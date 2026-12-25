extends GutTest
## Checks that the color and mark of each player and the computer are right, stay with the
## car, and can be told apart by color-blind people too. What it looks like needs a person.

const VERSUS_SCENE := preload("res://race/versus.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const PLAYERS: Array[Player] = [
	preload("res://race/player_1.tres"),
	preload("res://race/player_2.tres"),
]
const COMPUTER: Player = preload("res://race/computer.tres")
## How colors look with full color blindness of each kind, as rows of a matrix for
## linear RGB. From Machado, Oliveira and Fernandes, 2009.
const VISION: Dictionary[String, Array] = {
	"normal": [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
	"protanopia": [Vector3(0.152286, 1.052583, -0.204868),
			Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
	"deuteranopia": [Vector3(0.367322, 0.860646, -0.227968),
			Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],
	"tritanopia": [Vector3(1.255528, -0.076749, -0.178779),
			Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)],
}
## In CIELAB, where 100 lies between black and white and about 2 is just visible.
const CLEARLY_DIFFERENT := 35.0


class Pusher extends Driver:
	var target: Car

	func drive(_car: Car) -> void:
		target.global_position.x += 1.0


func test_each_car_shows_its_player() -> void:
	var race: Race = VERSUS_SCENE.instantiate()
	add_child_autofree(race)
	for i: int in 2:
		var car: Car = race.get_node(^"Cars").get_child(i)
		assert_eq(Player.of(car), PLAYERS[i])
		assert_eq(PLAYERS[i].number, i + 1)
		assert_true(_marker(car).is_visible_in_tree())
		assert_eq((_marker(car).get_node(^"Number") as Label).text, str(i + 1))
		var outline: Line2D = car.get_node(^"Outline")
		assert_true(outline.is_visible_in_tree())
		var body: Polygon2D = car.get_node(^"Body")
		assert_eq(body.color, PLAYERS[i].color)
		assert_eq(_marker(car).self_modulate, PLAYERS[i].color, "tag")
		assert_eq(outline.points, body.polygon)
		assert_lt(outline.get_index(), body.get_index(), "drawn behind the body")


func test_the_computer_has_a_letter_instead_of_a_number() -> void:
	var car := _add_car(COMPUTER)
	var label: Label = _marker(car).get_node(^"Number")
	assert_eq(label.text, "C")
	assert_eq((car.get_node(^"Body") as Polygon2D).color, COMPUTER.color)
	assert_eq(_marker(car).self_modulate, COMPUTER.color)
	# Capitals and digits are less than three quarters of the font size high.
	var size := label.label_settings.font_size
	var width := ThemeDB.fallback_font.get_string_size("C", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	assert_lt(Vector2(width, 0.75 * size).length() / 2.0, PlayerMarker.RADIUS, "inside the circle")


func test_the_tag_is_a_circle_with_a_readable_number() -> void:
	var car := _add_car()
	# Nodes draw at the end of the frame.
	await get_tree().process_frame
	await get_tree().process_frame
	var drawn := RenderingServer.debug_canvas_item_get_rect(_marker(car).get_canvas_item())
	# Smooth edges take a little more room.
	assert_almost_eq(drawn.size, Vector2.ONE * 2.0 * PlayerMarker.RADIUS, Vector2.ONE * 2.0)
	assert_almost_eq(drawn.get_center(), Vector2.ZERO, Vector2.ONE * 0.5)
	var number: Label = _marker(car).get_node(^"Number")
	assert_between(number.label_settings.font_size, 12, 16)
	assert_almost_eq(number.position + number.size / 2.0, Vector2.ZERO, Vector2.ONE * 0.5)
	for player: Player in PLAYERS + [COMPUTER] as Array[Player]:
		assert_gt(_difference(number.label_settings.font_color, player.color, "normal"),
				CLEARLY_DIFFERENT, player.get_display_name())


func test_a_car_without_a_player_shows_nothing() -> void:
	var car: Car = CAR_SCENE.instantiate()
	add_child_autofree(car)
	assert_false(_marker(car).visible)
	assert_false((car.get_node(^"Outline") as Line2D).visible)
	assert_eq((car.get_node(^"Body") as Polygon2D).color, Color(1, 0.82, 0.1), "still yellow")


func test_the_tag_stays_upright_above_the_car_and_close_to_it() -> void:
	var car := _add_car()
	for degrees: int in range(0, 360, 15):
		car.reset_to(Transform2D(deg_to_rad(degrees), Vector2(300, 200)))
		var marker := _marker(car)
		assert_eq(marker.global_rotation, 0.0, "%d degrees" % degrees)
		assert_almost_eq(marker.global_position.x, 300.0, 0.01, "%d degrees" % degrees)
		# The highest corner of the 28 x 14 px car, plus the outline.
		var top := INF
		for corner: Vector2 in [Vector2(14, 7), Vector2(14, -7), Vector2(-14, 7), Vector2(-14, -7)]:
			top = minf(top, (car.global_transform * corner).y)
		var gap := top - PlayerMarker.OUTLINE_WIDTH / 2.0 - (marker.global_position.y + PlayerMarker.RADIUS)
		assert_almost_eq(gap, PlayerMarker.GAP, 0.01, "%d degrees" % degrees)


func test_the_tag_moves_with_the_car_in_every_tick() -> void:
	await get_tree().physics_frame
	var car := _add_car()
	car.reset_to(Transform2D(0.0, Vector2(300, 200)))
	car.throttle = 1.0
	car.steer = 0.5
	for tick: int in 60:
		await get_tree().physics_frame
		assert_almost_eq(_marker(car).global_position.x, car.global_position.x, 0.001)
	assert_gt(car.global_position.x, 330.0, "drove")
	assert_true(_marker(car).is_physics_interpolated_and_enabled(), "drawn as smoothly as the car")


func test_the_tag_keeps_up_with_a_car_that_a_later_car_moves() -> void:
	await get_tree().physics_frame
	var car := _add_car()
	car.reset_to(Transform2D(0.0, Vector2(300, 200)))
	var other: Car = CAR_SCENE.instantiate()
	add_child_autofree(other)
	other.reset_to(Transform2D(0.0, Vector2(600, 200)))
	# Runs in the other car's tick, after this car's own.
	var pusher := Pusher.new()
	pusher.target = car
	other.driver = pusher
	other.add_child(pusher)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_gt(car.global_position.x, 300.0, "pushed")
	assert_eq(_marker(car).global_position.x, car.global_position.x)


func test_the_tag_jumps_with_a_reset() -> void:
	var car := _add_car()
	car.reset_to(Transform2D(0.0, Vector2(900, 500)))
	# At once: a tag that followed in the next tick would be drawn sliding there.
	assert_eq(_marker(car).global_position.x, 900.0)


func test_at_the_start_no_tag_hides_a_car() -> void:
	var race: Race = VERSUS_SCENE.instantiate()
	add_child_autofree(race)
	var car_1: Car = race.get_node(^"Cars/Car")
	var tag_2 := _marker(race.get_node(^"Cars/Car2") as Car)
	assert_gt(tag_2.global_position.y - PlayerMarker.RADIUS, car_1.global_position.y + 7.0)


func test_tags_lie_above_all_cars() -> void:
	var car := _add_car()
	assert_gt(_marker(car).z_index, car.z_index)


func test_colors_differ_from_each_other_and_the_track_for_everyone() -> void:
	var surroundings: Dictionary[String, Color] = {
		"road": Track.ROAD_COLOR,
		"grass": Track.GRASS_COLOR,
		"track edge": Track.EDGE_COLOR,
	}
	for vision: String in VISION:
		assert_gt(_difference(PLAYERS[0].color, PLAYERS[1].color, vision), 2 * CLEARLY_DIFFERENT,
				"players, %s" % vision)
		for player: Player in PLAYERS:
			assert_gt(_difference(COMPUTER.color, player.color, vision), CLEARLY_DIFFERENT,
					"computer and %s, %s" % [player.get_display_name(), vision])
		for player: Player in PLAYERS + [COMPUTER] as Array[Player]:
			for what: String in surroundings:
				assert_gt(_difference(player.color, surroundings[what], vision), CLEARLY_DIFFERENT,
						"%s on %s, %s" % [player.get_display_name(), what, vision])


func _add_car(player := PLAYERS[0]) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	_marker(car).player = player
	add_child_autofree(car)
	return car


func _marker(car: Car) -> PlayerMarker:
	return car.get_node(^"PlayerMarker")


func _difference(a: Color, b: Color, vision: String) -> float:
	return _to_lab(a, vision).distance_to(_to_lab(b, vision))


func _to_lab(color: Color, vision: String) -> Vector3:
	var linear := color.srgb_to_linear()
	var rgb := Vector3(linear.r, linear.g, linear.b)
	var seen := _transform(VISION[vision], rgb).clamp(Vector3.ZERO, Vector3.ONE)
	# Relative to white, so that white gives 1, 1, 1.
	var xyz := _transform([Vector3(0.4339, 0.3762, 0.1899), Vector3(0.2126, 0.7152, 0.0722),
			Vector3(0.0177, 0.1095, 0.8728)], seen)
	var x := _lab_curve(xyz.x)
	var y := _lab_curve(xyz.y)
	var z := _lab_curve(xyz.z)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))


func _lab_curve(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


func _transform(rows: Array, v: Vector3) -> Vector3:
	return Vector3(v.dot(rows[0] as Vector3), v.dot(rows[1] as Vector3), v.dot(rows[2] as Vector3))
