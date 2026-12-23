extends SceneTree
## Loads every script, scene and resource outside addons, so a broken file fails
## the check even when nothing uses it yet. Run by check.sh.

const EXTENSIONS: Array[String] = ["gd", "tscn", "scn", "tres", "res"]
const ProjectFiles := preload("res://tools/project_files.gd")

var _dropped_nodes := DroppedNodeLogger.new()


## Collects the warnings Godot prints when a scene refers to a node that is gone,
## for example after a rename in an instanced scene. It then drops the node or
## its changes, but still returns a scene.
class DroppedNodeLogger extends Logger:
	var messages: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		var message := rationale if rationale != "" else code
		if message.contains("has vanished"):
			messages.append(message)


# Autoloads are registered by now. A plain load is used instead of
# --check-only, which wrongly rejects scripts that mention autoloads.
func _initialize() -> void:
	OS.add_logger(_dropped_nodes)
	var paths := ProjectFiles.find("res://", EXTENSIONS)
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
		_dropped_nodes.messages.clear()
		var root_node := scene.instantiate()
		if root_node == null:
			return "cannot be instantiated"
		root_node.free()
		if not _dropped_nodes.messages.is_empty():
			return "loses nodes: " + " ".join(_dropped_nodes.messages)
	return ""
