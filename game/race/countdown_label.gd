extends Label
## Placeholder that shows 3, 2, 1, Go! at the start of a race. The HUD (BR-035)
## replaces it. Nothing depends on it, so delete the node and this script then.

const GO_SECONDS := 1.0

@export var race: Race


func _process(_delta: float) -> void:
	if race.countdown_left > 0.0:
		text = str(ceili(race.countdown_left))
	elif race.state != Race.State.RESULTS and race.race_time < GO_SECONDS:
		text = "Go!"
	else:
		text = ""
