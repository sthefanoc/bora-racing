extends "res://tools/simulate_races.gd"
## Simulates races as if two layouts had the same file name.


func _find_layouts() -> Array[String]:
	return ["res://tracks/test_oval.tscn", "res://tracks/test_oval.tscn"]
