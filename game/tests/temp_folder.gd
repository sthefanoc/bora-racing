extends RefCounted
## Creates temporary folders for tests. Use this and never DirAccess.create_temp().


## Returns an empty folder. Godot deletes it as soon as nothing refers to the result.
##
## Godot names it after the time, down to the microsecond since the program started.
## check.sh runs tests in several processes that start together, and two of them can ask in
## the same moment. The second one would get null. So the process is part of the name.
static func create() -> DirAccess:
	return DirAccess.create_temp("bora-test-%d" % OS.get_process_id())
