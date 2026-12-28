extends SceneTree
## Loads every script, scene and resource outside addons, so a broken file fails
## the check even when nothing uses it yet. Also finds files that share a UID. Run by
## check.sh.

const EXTENSIONS: Array[String] = ["gd", "tscn", "scn", "tres", "res"]
## Files that hold a UID, their own or that of the file beside them.
const UID_EXTENSIONS: Array[String] = ["tscn", "tres", "uid", "import"]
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
	broken += _report_shared_uids()
	if broken > 0 or paths.is_empty():
		printerr("ERROR: %d of %d files are broken" % [broken, paths.size()])
		quit(1)
		return
	# check.sh requires this line, so stopping early never counts as success.
	print("CHECK OK: loaded %d files" % paths.size())
	quit(0)


# Godot then takes one file for the other, for example after saving one in the editor.
# Copying a file by hand does this. Returns the number of files with a used UID.
func _report_shared_uids() -> int:
	var owners: Dictionary[String, String] = {}
	var shared := 0
	for path in ProjectFiles.find("res://", UID_EXTENSIONS):
		var uid := _read_uid(path)
		if owners.has(uid):
			shared += 1
			printerr("ERROR: %s has the same UID as %s: %s" % [path, owners[uid], uid])
		elif uid != "":
			owners[uid] = path
	return shared


# Scenes and resources have theirs in the first line, or none. Any other UID in them
# belongs to a file that they use.
func _read_uid(path: String) -> String:
	var text := FileAccess.get_file_as_string(path)
	if path.get_extension() in ["tscn", "tres"]:
		text = text.get_slice("\n", 0)
	var found := RegEx.create_from_string("uid://\\w+").search(text)
	return found.get_string() if found != null else ""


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
