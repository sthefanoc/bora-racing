# Debugging in Godot

Use this when something misbehaves, or when you want to see what the running game is doing. It targets Godot 4.8 on a Mac.

**What was checked:** every command in the terminal table was run on Linux with Godot 4.8, with extra flags for a virtual display and an automatic exit. Menu, tab and button names were checked in the 4.8 editor on Linux. The macOS paths and shortcuts come from Godot's documentation and source code. Steps marked *editor, not verified* have not been clicked through. On a Mac, only opening and running the project, the project check, driving with W/A/S/D, F3, and the pause, restart and saved best time of the game have been confirmed.

## Find a runtime error

1. Run the project from the editor. An unhandled script error pauses the game and opens **Debugger > Stack Trace** at the bottom of the window.
2. Read the red message, then the top entry in **Stack Frames**. The script editor marks the failing line with an arrow.
3. Check **Locals** and **Members** beside it. The usual cause is a variable that is `null`, which Godot reports as type `Nil`.
4. Open the **Errors** tab for warnings and errors that did not pause the game. Text from `print()` goes to the **Output** panel.

The same error in a terminal looks like this. The path and line number are what you need:

```text
SCRIPT ERROR: Invalid access to property or key 'position' on a base object of type 'Nil'.
          at: _physics_process (res://buggy.gd:7)
```

An error inside `_process` or `_physics_process` repeats every frame, so fix the **first** error in the output and run again.

## Run the game

| Action | Button at top right | Mac shortcut |
| --- | --- | --- |
| Run the project, starting at its main scene | Play | Cmd+B |
| Run only the scene you are editing | Play with a clapperboard | Cmd+R |
| Stop | Square | Cmd+. |

*Shortcuts: editor, not verified on a Mac.*

Run the current scene to test one piece alone. Run the project to test what a player gets. The main scene is the start screen, `res://ui/start_screen.tscn`, where `res://` means the `game` folder.

## Pause at a breakpoint

*Editor, not verified.*

1. In the script editor, click the gutter to the left of a line number. A red dot appears. The Mac shortcut is Cmd+Shift+B.
2. Run the game. It pauses before that line runs and opens **Stack Trace**.
3. Use the buttons there: **Step Over** (F10), **Step Into** (F11), **Step Out** (Option+F11) and **Continue** (F12). On a Mac keyboard you may need to hold Fn. macOS may use F11 for Show Desktop; if so, click the **Step Into** button instead.
4. While paused, use the **Evaluator** tab to evaluate an expression such as `position.x`.

You can also write `breakpoint` on its own line in a script. Remove it before committing.

## Inspect the running scene

*Changing values: editor, not verified.*

While the game runs, the **Scene** dock shows **Remote** and **Local**. **Remote** is the live node tree, including nodes created by code. **Local** is the saved scene.

Select a node under **Remote** to see its current values in the Inspector. Changes there affect only the running game and are lost when it stops. Copy a value you like into the saved scene. Switch back to **Local** when finished, because refreshing the remote tree can cause stutter.

## Show driving values

Press F3 while driving to show speed, turn rate, steering, pedals, wall contact and FPS. Press it again to hide them. On a Mac keyboard you may need to hold Fn; the owner's Mac needs it.

- **speed** is the drive speed, `car.speed`, not how fast the car moves across the screen. It shows 72 while the car is held head-on against a wall and does not move.
- **turn** is measured from how the car really rotated. **steer** is only the command.
- Positive **steer** and **turn** are to the right. In reverse they have opposite signs. **speed** is negative in reverse.
- **wall contact** is for the last physics tick, so it can flicker while the car scrapes along a wall.

## Show collision shapes

*Menu item: editor, not verified.*

Turn on **Debug > Visible Collision Shapes** in the menu bar at the top, then start the game again. The setting applies at launch. From a terminal, use `--debug-collisions`.

Shapes appear as translucent overlays. If a car passes through a wall, first check that both shapes appear where you expect, then compare their collision layers and masks. In the race scene you should see a rectangle on the car and shapes over everything outside the road, including the center island.

## Check performance

*Editor, not verified.*

- **Debugger > Monitors** graphs values such as FPS, memory and node count. Start here to see whether something is wrong.
- **Debugger > Profiler** shows which functions take the time. Click **Start**, play through the slow part, then click **Stop**. Click the graph to inspect a frame.
- **Visual Profiler** covers rendering, but Godot does not support it on macOS with the Compatibility renderer, which this project uses.

At 60 FPS, each frame has about 16.7 ms for everything.

## Run from a terminal

Run these from the repository root. The alias lasts until you close the terminal:

```sh
alias godot=/Applications/Godot.app/Contents/MacOS/Godot
```

| Task | Command |
| --- | --- |
| Run the project | `godot --path game` |
| Run one scene | `godot --path game --scene res://race/race.tscn` |
| Open the editor | `godot --editor --path game` |
| Show collision shapes | `godot --path game --debug-collisions` |
| Print the frame rate about once a second | `godot --path game --print-fps` |
| Run at quarter speed | `godot --path game --time-scale 0.25` |
| Import new files after a fresh clone | `godot --headless --path game --import` |
| Run briefly without a window | `godot --headless --path game --fixed-fps 60 --quit-after 120` |
| Pause on script errors in the terminal | `godot --path game --debug` |
| Pause at a line | `godot --path game --debug --breakpoints res://buggy.gd:7` |

In the last command, replace `buggy.gd:7` with a line in a script that the running scene uses. When the terminal debugger pauses, type `bt` for the stack, `lv` for locals, `mv` for members, `n` for the next line, `c` to continue or `q` to quit.

`--quit-after` counts frames, not seconds. Keep `--fixed-fps 60` with it, because a very short headless run can otherwise finish before any physics step happens.

### An exit code of 0 does not mean it worked

Godot exits with 0 even after script errors, including a script that fails to parse when its scene loads. Read the output and look for `SCRIPT ERROR:` and `ERROR:`. The [project check](setup.md#4-run-the-project-check), `game/tools/check.sh`, does this for you and exits with 1 if it finds a problem.

Godot also saves the output of each run. On a Mac, the latest log should be at `~/Library/Application Support/Godot/app_userdata/Bora Racing/logs/godot.log`.

## More detail

Godot's own guides cover the [debugger panel](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html), [other debugging tools](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/overview_of_debugging_tools.html) and [command-line options](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html).
