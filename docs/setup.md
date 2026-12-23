# From an empty folder to a running scene

The initial machine check found Apple Silicon, Git and Visual Studio Code. Godot was absent from Applications and the shell search path.

1. Download the standard stable [Godot 4 editor for macOS, Apple Silicon](https://godotengine.org/download/macos/). Choose the standard build for GDScript. Unzip it and drag Godot into Applications. Record the exact version in the test sheet.
2. In Godot's project manager create a project named Bora Racing. Create the project inside the cloned repository so the path ends in `bora-racing/game`. Create that subfolder if needed. Choose Compatibility rendering and None for version control metadata. The parent folder already tracks changes with Git.
3. Create a 2D scene. Rename its root Race and save as `res://race.tscn`. A scene is a saved tree of objects called nodes. Here `res://` means the game folder.
4. Add a Polygon2D child. Draw a bright triangle near the middle of the window outline with its nose pointing right. Save. Use Run Current Scene, then Run Project and select Race as the main scene. Stop and run again. The same triangle should appear both times.
5. Open the bottom Debugger panel and check for errors. If the window is empty, check that the polygon has three points inside the window and a visible color. Continue with [the checklist](backlog.md).

Use the editor's script workspace and debugger for gameplay. VS Code is convenient for these Markdown files and its Source Control panel. No separate compiler, server, paid subscription or controller is required for the first race. Download matching export templates through the editor when you need a standalone app. Test the exported app separately.

## Save a checkpoint

In Terminal, from the repository root, run these commands after the first successful launch. Inspect the file list before committing.

```sh
git status --short
git add README.md docs .gitignore game
git diff --cached --stat
git commit -m "Document game plan and launch first race scene"
git log --oneline -5
```

Repeat with the changed files and a new message after each working feature. Keep project.godot, scenes, scripts, .uid files and source assets. The [Godot version control guide](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html) explains generated files. Local history stays on this computer. Include the repository in your backups.

For a guided introduction, work through [Godot's first 2D game](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) in a separate folder. Focus on scenes, input and signals.
