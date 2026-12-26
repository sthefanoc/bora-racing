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


# Runs before anything in the race enters the tree, so all of it finds the right track.
func _enter_tree() -> void:
	if event != null:
		return
	# There is no choice if the scene is started from the editor.
	event = _chosen if _chosen != null else CareerEvents.CUPS[0].events[0]
	lap_count = event.lap_count
	(get_node(^"ComputerSkill") as ComputerSkill).level = event.level
	_set_track()
	_set_player_car()


## Returns what the player gets for these [param results], or null if they did not finish.
func get_reward(results: Array[CarResult]) -> CareerReward:
	for result: CarResult in results:
		if result.car == _get_player_car():
			return CareerReward.new(event, result.position)
	return null


func _get_player_car() -> Car:
	return get_node(^"Cars/Car")


func _set_track() -> void:
	var old := get_node(^"Track")
	var index := old.get_index()
	remove_child(old)
	old.free()
	var track: Track = event.track.instantiate()
	track.name = &"Track"
	add_child(track)
	move_child(track, index)
	(get_node(^"Standings") as Standings).track = track
	for car: Car in get_node(^"Cars").get_children():
		var driver := car.driver as ComputerDriver
		if driver != null:
			driver.racing_line = track.get_node(^"RacingLine")
			driver.gates = track.get_node(^"Gates")


# Leaves out what this version of the game does not have.
func _set_player_car() -> void:
	var career := Profile.current.get_career()
	var model := Catalog.find_car(career.selected_car)
	if model == null:
		model = Catalog.STARTER
	var upgrades: Array[Upgrade] = []
	for id: StringName in career.equipped_upgrades:
		var upgrade := Catalog.find_upgrade(id)
		if upgrade != null:
			upgrades.append(upgrade)
	model.apply_to(_get_player_car(), upgrades)
