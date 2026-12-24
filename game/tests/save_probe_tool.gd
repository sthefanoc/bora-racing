extends SceneTree
## Opens save_probe.tscn the way tests and tools run, with [code]-s[/code].


func _initialize() -> void:
	root.add_child((load("res://tests/save_probe.tscn") as PackedScene).instantiate())
