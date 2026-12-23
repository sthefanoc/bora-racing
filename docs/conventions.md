# Conventions

Follow the official [GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html) for formatting, naming and member order. This page lists only what this project adds. The [technical plan](architecture.md) owns the interfaces: scene trees, node names, collision layers and handling values.

## Where files go

Paths are inside `game/`, which is `res://` in Godot. Create a folder when its first file arrives.

| Folder | Contents |
| --- | --- |
| `race/` | Main scene, race state, clock and results |
| `car/` | Car scene, `CarStats` and its `.tres` files |
| `drivers/` | `Driver` and everything that drives a car: human, AI, autopilot |
| `tracks/` | One scene per track layout |
| `ui/` | HUD, menus and the debug overlay |
| `tests/` | Automated tests |
| `tools/` | Development scripts such as the project check |
| `addons/` | Third-party code, committed unmodified with its license |

Keep a scene, its script and its own resources together. If a file has no clear home, agree on one in the PR and add it here.

## Names

| Thing | Rule | Example |
| --- | --- | --- |
| Scene and its root script | Same base name | `car/car.tscn`, `car/car.gd` |
| Class | Name matches the file | `CarStats` in `car_stats.gd` |
| Resource file | What it is, then its kind | `starter_stats.tres` |
| ID | `StringName` in `snake_case`, never shown to players | `&"starter"`, `&"sao_paulo"` |
| Numbered node | No separator, from 1 | `Start1`, `Start2` |
| Input action | Player or `dev`, then the action | `p1_brake`, `dev_reset` |
| Test file | `test_` and the subject | `tests/test_car.gd` |

Node names in the [scene structure](architecture.md#scene-structure) are contracts, because code and tests look them up. Every track's root is `Track`, whatever its file is called.

## Code

**Type everything** Give every variable, parameter, return value and signal parameter a type. Use `:=` when the right side makes the type obvious.

**Classes** Add `class_name` only when other files refer to the type. Put it on one line with `extends`.

**Comments** Use `##` for anything another file uses, and include units such as px/s. Use `#` to explain why, not what.

**Exports** Give numbers a range and a unit so they are easy to tune:

```gdscript
@export_range(0, 1000, 10, "or_greater", "suffix:px/s") var max_speed := 360.0
```

**Signals** A node calls its children's methods and emits signals to tell everyone else. Connect signals in code.

This shortened car shows the style:

```gdscript
class_name Car extends CharacterBody2D
## A car that goes where its driver steers it.

signal wall_hit(strength: float)

@export var stats: CarStats

## -1 (left) to 1 (right). Written by the driver.
var steer := 0.0
## Signed forward speed in px/s. Negative when reversing.
var speed := 0.0

var _touching_wall := false


func reset_to(t: Transform2D) -> void:
	global_transform = t
	speed = 0.0
	_touching_wall = false
	# Without this the car is drawn sliding from its old position.
	reset_physics_interpolation()
```

## Things that surprise people

Checked on Godot 4.8.

- **Resources are shared.** Two cars using `starter_stats.tres` hold the same object, so changing it on one changes both. Keep changing values on the car.
- **Collision layer properties are bitmasks.** `collision_layer = 4` selects layer 3. In code use `set_collision_layer_value(4, true)`.
- **Signal parameter types are not checked by `emit()`.** The error appears only when a typed handler receives the wrong type, so type the handlers too.
- **A new `class_name` needs an import.** On a fresh clone, scripts that use it fail to parse until you open the editor or run Godot with `--headless --import`.
- **Scripts have a `.uid` file.** Importing creates it. Commit it, and move or delete it with its script.

## Tests

- Behavior that a machine can check gets a test in the same PR. A bug fix gets a test that fails without the fix.
- Allow a tolerance, about 2% for timing and speed. Do not compare exact traces.
- Set `steer`, `throttle` and `brake` directly on a car without a driver. Only input tests need key events.
- Run `game/tools/check.sh` before pushing. It arrives with BR-006. Until then, import the project, run the main scene and read the output for errors, because Godot can exit with code 0 after one.
- Handling feel still needs a person. Use the [test sheet](testing.md).
