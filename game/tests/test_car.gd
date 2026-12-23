extends GutTest
## Checks the car scene, the driver hookup and [method Car.reset_to].

const CAR_SCENE := preload("res://car/car.tscn")


## Gives fixed commands and remembers which cars asked for them, and when.
class FixedDriver extends Driver:
	var cars: Array[Car] = []
	var calls_outside_physics := 0

	func drive(car: Car) -> void:
		cars.append(car)
		if not Engine.is_in_physics_frame():
			calls_outside_physics += 1
		car.steer = -0.5
		car.throttle = 1.0
		car.brake = 0.25


## Remembers where it was each time its parent restarted physics interpolation.
class InterpolationProbe extends Node2D:
	var reset_positions: Array[Vector2] = []

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESET_PHYSICS_INTERPOLATION:
			reset_positions.append(global_position)


func _add_car() -> Car:
	var car: Car = CAR_SCENE.instantiate()
	add_child_autofree(car)
	return car


func test_scene_has_the_agreed_nodes() -> void:
	var car := _add_car()
	assert_eq(car.name, &"Car")
	assert_not_null(car.get_node_or_null("Body") as Polygon2D, "Body")
	var collision := car.get_node_or_null("Collision") as CollisionShape2D
	assert_not_null(collision, "Collision")
	if collision == null:
		return
	var rectangle := collision.shape as RectangleShape2D
	assert_not_null(rectangle, "rectangle shape")
	if rectangle != null:
		assert_eq(rectangle.size, Vector2(28, 14))


func test_car_is_on_the_cars_layer_and_hits_only_walls() -> void:
	var car := _add_car()
	for layer in range(1, 33):
		assert_eq(car.get_collision_layer_value(layer), layer == 2, "on layer %d" % layer)
		assert_eq(car.get_collision_mask_value(layer), layer == 1, "hits layer %d" % layer)
	assert_eq(car.motion_mode, CharacterBody2D.MOTION_MODE_FLOATING)


func test_driver_commands_reach_its_own_car() -> void:
	var car := _add_car()
	var other := _add_car()
	var driver := FixedDriver.new()
	add_child_autofree(driver)
	await get_tree().physics_frame
	var first_tick := Engine.get_physics_frames()
	car.driver = driver
	for tick in 3:
		await get_tree().physics_frame
	assert_eq(driver.cars.size(), Engine.get_physics_frames() - first_tick, "once per tick")
	# The check runs one drawn frame per tick, so the count alone would not
	# notice a car that uses _process.
	assert_eq(driver.calls_outside_physics, 0, "only in physics ticks")
	assert_does_not_have(driver.cars, other)
	assert_eq(car.steer, -0.5)
	assert_eq(car.throttle, 1.0)
	assert_eq(car.brake, 0.25)
	assert_eq(other.steer, 0.0)
	assert_eq(other.throttle, 0.0)
	assert_eq(other.brake, 0.0)


func test_commands_are_left_alone_without_a_driver() -> void:
	var car := _add_car()
	car.steer = 1.0
	car.throttle = 0.5
	car.brake = 0.75
	await wait_physics_frames(3)
	assert_eq(car.steer, 1.0)
	assert_eq(car.throttle, 0.5)
	assert_eq(car.brake, 0.75)


func test_car_survives_its_driver_being_freed() -> void:
	var car := _add_car()
	var driver := FixedDriver.new()
	add_child(driver)
	car.driver = driver
	await wait_physics_frames(2)
	driver.free()
	car.steer = 1.0
	await wait_physics_frames(2)
	assert_eq(car.steer, 1.0)


func test_reset_to_moves_and_stops_the_car() -> void:
	var parent := Node2D.new()
	parent.position = Vector2(50, 20)
	add_child_autofree(parent)
	var car: Car = CAR_SCENE.instantiate()
	parent.add_child(car)
	car.position = Vector2(10, 10)
	car.speed = 200.0
	car.velocity = Vector2(200, 0)
	var target := Transform2D(PI / 2, Vector2(300, 400))
	car.reset_to(target)
	assert_almost_eq(car.global_position, target.origin, Vector2(0.01, 0.01))
	assert_almost_eq(car.global_rotation, PI / 2, 0.001)
	assert_eq(car.speed, 0.0)
	assert_eq(car.velocity, Vector2.ZERO)
	await wait_physics_frames(2)
	assert_almost_eq(car.global_position, target.origin, Vector2(0.01, 0.01), "stays there")


func test_reset_to_restarts_physics_interpolation() -> void:
	var car := _add_car()
	var probe := InterpolationProbe.new()
	car.add_child(probe)
	await wait_physics_frames(2)
	probe.reset_positions.clear()
	car.reset_to(Transform2D(0.0, Vector2(300, 400)))
	# Restarting before the move would still draw the car sliding to the target.
	assert_eq(probe.reset_positions, [Vector2(300, 400)] as Array[Vector2], "once, after moving")
