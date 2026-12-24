extends SceneTree
## Opens the race, drives all of it and prints what the results screen says.
## test_best_times.gd runs it several times to relaunch the game. Add
## [code]-- flat_out[/code] to drive without braking, which is slower.

const LapTest := preload("res://tests/test_laps.gd")
## Longer than the countdown and three laps.
const TICK_LIMIT := 3000

var _screen: CanvasLayer


func _initialize() -> void:
	var race: Race = (load("res://race/race.tscn") as PackedScene).instantiate()
	var pilot := LapTest.Autopilot.new()
	pilot.line = (race.get_node(^"Track/RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = not "flat_out" in OS.get_cmdline_user_args()
	race.add_child(pilot)
	(race.get_node(^"Cars/Car") as Car).driver = pilot
	_screen = race.get_node(^"ResultsScreen")
	root.add_child(race)
	current_scene = race


func _physics_process(_delta: float) -> bool:
	if _screen.visible:
		var total: Label = _screen.get_node(^"Center/Panel/Rows/Times").get_child(-2)
		var best: Label = _screen.get_node(^"Center/Panel/Rows/BestTime")
		print("RESULT: %s | %s" % [total.text, best.text])
	return _screen.visible or Engine.get_physics_frames() > TICK_LIMIT
