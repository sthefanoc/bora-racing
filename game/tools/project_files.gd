extends RefCounted
## Finds project files for the scripts run by check.sh.

const SKIPPED_DIR := "res://addons"


## Paths below [param dir] with one of [param extensions]. Skips addons, hidden
## folders and folders that Godot ignores because they contain .gdignore.
static func find(dir: String, extensions: Array[String]) -> Array[String]:
	var found: Array[String] = []
	if dir == SKIPPED_DIR or FileAccess.file_exists(dir.path_join(".gdignore")):
		return found
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in extensions:
			found.append(dir.path_join(file))
	for child in DirAccess.get_directories_at(dir):
		if not child.begins_with("."):
			found.append_array(find(dir.path_join(child), extensions))
	return found
