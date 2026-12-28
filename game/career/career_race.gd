class_name CareerRace extends Race
## A race against the computer for one [CareerEvent]. The player drives the car and the
## upgrades of the career, the computer the standard starter car.

const PATH := "res://career/career_race.tscn"

# Stays when the scene is loaded again, so a restart is the same event.
static var _chosen: CareerEvent

## Read only.
var event: CareerEvent


## Opens [param chosen] at the end of the frame, in place of the current scene. Like after
## [method RaceRestart.restart], the old scene's nodes must not use get_tree() any more.
static func open(tree: SceneTree, chosen: CareerEvent) -> void:
	_chosen = chosen
	StartScreen.open(tree, PATH)


## Replaces the track in the scene of [param race] by [param scene]. Only before the race
## enters the tree or while it does.
static func put_on_track(race: Race, scene: PackedScene) -> void:
	var old := race.get_node(^"Track")
	var index := old.get_index()
	race.remove_child(old)
	old.free()
	var track: Track = scene.instantiate()
	track.name = &"Track"
	race.add_child(track)
	race.move_child(track, index)
	(race.get_node(^"Standings") as Standings).track = track
	for car: Car in race.get_node(^"Cars").get_children():
		var driver := car.driver as ComputerDriver
		if driver != null:
			driver.racing_line = track.get_node(^"RacingLine")
			driver.gates = track.get_node(^"Gates")


# Runs before anything in the race enters the tree, so all of it finds the right track.
func _enter_tree() -> void:
	if event != null:
		return
	# There is no choice if the scene is started from the editor.
	event = _chosen if _chosen != null else CareerEvents.CUPS[0].events[0]
	lap_count = event.lap_count
	(get_node(^"ComputerSkill") as ComputerSkill).level = event.level
	(get_node(^"Charging") as Charging).is_wanted = event.has_charging
	put_on_track(self, event.track)
	Loadout.from_career(Profile.current.get_career()).apply_to(_get_player_car())


## Returns what the player gets for these [param results], or null if they did not finish.
func get_reward(results: Array[CarResult]) -> CareerReward:
	for result: CarResult in results:
		if result.car == _get_player_car():
			return CareerReward.new(event, result.position)
	return null


func _get_player_car() -> Car:
	return get_node(^"Cars/Car")
