extends SceneTree
## Starts the game like a player does and uses its menus with the keyboard, then ends.
## test_career_relaunch.gd runs it several times to relaunch the game. After [code]--[/code]
## it takes what to do, one after the other:
##
## - [code]lose[/code] or [code]win[/code]: drives the race that has the focus to its results
## - [code]start[/code]: the same, but stays in the middle of the race
## - [code]garage[/code]: goes there from the career screen or from the results
## - [code]ask:ID[/code]: presses an item once. [code]buy:ID[/code]: twice
## - [code]quit[/code]: goes back to the start screen and presses Quit
##
## At the end, or without [code]quit[/code], the program is killed on the spot. It prints
## what the screens say.

## Menus ignore presses for the first half second.
const GUARD_TICKS := 32
const TICK_LIMIT := 3000


# The main scene is in place before autoloads run _ready(), as in a normal launch.
func _initialize() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var main := (load(path) as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	_play()


func _physics_process(_delta: float) -> bool:
	return Engine.get_physics_frames() > TICK_LIMIT


func _play() -> void:
	await _wait(5)
	await _tap(KEY_ENTER)
	_print_career()
	for step: String in OS.get_cmdline_user_args():
		var id := step.get_slice(":", 1)
		match step.get_slice(":", 0):
			"start", "win", "lose":
				await _tap(KEY_ENTER)
				await _race(step)
			"garage":
				await _go_to_garage()
			"ask", "buy":
				await _press_item(id, step.begins_with("buy"))
			"quit":
				while not current_scene is StartScreen:
					await _tap(KEY_ESCAPE)
				await _tap(KEY_UP)
				await _tap(KEY_RIGHT)
				await _tap(KEY_ENTER)
				return
	# No time to save or clean up anything.
	OS.kill(OS.get_process_id())


func _race(how: String) -> void:
	var race: CareerRace = current_scene
	var car := race.get_cars()[0]
	print("RACE: %s with %s, grip %d" % [race.event.id, car.stats.id, roundi(car.stats.lateral_grip)])
	race.countdown_left = 0.0
	await _wait(10)
	if how == "start":
		return
	var cars := race.get_cars()
	if how == "lose":
		cars.reverse()
	for i: int in cars.size():
		for lap: int in race.lap_count:
			for gate: Gate in race.get_node(^"Track/Gates").get_children():
				gate.crossed.emit(cars[i], 0.01 * (cars.size() - i))
	await physics_frame
	await physics_frame
	var rows := race.get_node(^"ResultsScreen/Center/Panel/Rows")
	print("RESULTS: %s %s" % [(rows.get_node(^"Title") as Label).text,
			(rows.get_node(^"Reward") as Label).text.replace("\n", ". ")])
	await _wait(GUARD_TICKS)


func _go_to_garage() -> void:
	for i: int in 10:
		if root.gui_get_focus_owner().name == &"Garage":
			break
		# In the results it is to the right of Race again, in the career below the events.
		await _tap(KEY_RIGHT if root.gui_get_focus_owner().name == &"RaceAgain" else KEY_DOWN)
	await _tap(KEY_ENTER)
	var rows := current_scene.get_node(^"Center/Panel/Rows")
	print("GARAGE: ", (rows.get_node(^"Balance") as Label).text)


func _press_item(id: String, buys: bool) -> void:
	for i: int in 10:
		if root.gui_get_focus_owner().name == id:
			break
		await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	if buys:
		await _tap(KEY_ENTER, false)
	var rows := current_scene.get_node(^"Center/Panel/Rows")
	print("%s: %s" % [id, (rows.get_node(^"Message") as Label).text])


func _print_career() -> void:
	var rows := current_scene.get_node(^"Center/Panel/Rows")
	var events: Array[String] = []
	for button: Button in rows.get_node(^"Cups").find_children("*", "Button", true, false):
		events.append((button.get_parent().get_child(button.get_index() + 2) as Label).text)
	print("CAREER: %s, %s, focus on %s. %s" % [(rows.get_node(^"Balance") as Label).text,
			"/".join(events), root.gui_get_focus_owner().name,
			(rows.get_node(^"Message") as Label).text])


## Presses a key and then waits until the next press counts.
func _tap(key: Key, waits := true) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _wait(GUARD_TICKS + 3 if waits else 0)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
