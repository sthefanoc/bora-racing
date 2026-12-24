extends SceneTree
## Opens the start screen and prints the keys it shows. test_controls_screen.gd runs it
## to launch the game with saved keys.


func _initialize() -> void:
	change_scene_to_file(StartScreen.PATH)


func _process(_delta: float) -> bool:
	if current_scene == null:
		return false
	var texts: Array[String] = []
	for player: int in [1, 2]:
		texts.append((current_scene.find_child("Player%dKeys" % player) as Label).text)
	print("KEYS: ", " | ".join(texts))
	return true
