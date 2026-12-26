extends SceneTree
## Starts the game's autoloads, earns 60 credits and prints the career before and after.
## test_profile.gd runs it as another copy of the game.


func _initialize() -> void:
	await process_frame
	var profile := Profile.current
	print("BEFORE: ", JSON.stringify(profile.get_career().to_data()))
	profile.add_credits(60)
	print("AFTER: ", JSON.stringify(profile.get_career().to_data()))
	quit()
