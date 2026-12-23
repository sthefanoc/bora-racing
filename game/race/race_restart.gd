class_name RaceRestart
## Starts the race over. Shared by every button that offers it.


## Replaces the current scene with a fresh copy at the end of the frame, so no
## lap, time, speed or wall contact can be left over. The old scene leaves the
## tree at once, so its nodes must not use get_tree() after this call.
static func restart(tree: SceneTree) -> void:
	# Belongs to the tree and not to the scene, so loading the scene keeps it.
	tree.paused = false
	tree.reload_current_scene()
