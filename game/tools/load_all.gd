extends SceneTree
## Loads every script, scene and resource outside addons, so a broken file fails
## the check even when nothing uses it yet. Run by check.sh.

const EXTENSIONS: Array[String] = ["gd", "tscn", "scn", "tres", "res"]
const SKIPPED_DIR := "res://addons"


# Autoloads are registered by now. A plain load is used instead of
# --check-only, which wrongly rejects scripts that mention autoloads.
func _initialize() -> void:
	var paths := _find_files("res://")
	var broken := 0
	for path in paths:
		var problem := _find_problem(path)
		if problem != "":
			broken += 1
			printerr("ERROR: %s: %s" % [path, problem])
	if broken > 0 or paths.is_empty():
		printerr("ERROR: %d of %d files are broken" % [broken, paths.size()])
		quit(1)
		return
	# check.sh requires this line, so stopping early never counts as success.
	print("CHECK OK: loaded %d files" % paths.size())
	quit(0)


func _find_problem(path: String) -> String:
	var resource := load(path)
	if resource == null:
		return "does not load"
	if resource is GDScript:
		var script: GDScript = resource
		if not script.is_abstract() and not script.can_instantiate():
			return "does not compile"
	if resource is PackedScene:
		var scene: PackedScene = resource
		# Some faults, such as a missing base scene, only show up here.
		# The scene never enters the tree, so _ready() does not run.
		var root_node := scene.instantiate()
		if root_node == null:
			return "cannot be instantiated"
		root_node.free()
	return ""


func _find_files(dir: String) -> Array[String]:
	var found: Array[String] = []
	if dir == SKIPPED_DIR or FileAccess.file_exists(dir.path_join(".gdignore")):
		return found
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in EXTENSIONS:
			found.append(dir.path_join(file))
	for child in DirAccess.get_directories_at(dir):
		if not child.begins_with("."):
			found.append_array(_find_files(dir.path_join(child)))
	return found
