# Set up the project

These steps take you from an empty folder to the running game. They are written for a Mac with Apple Silicon. [Linux](#linux) needs only different download and program paths.

**What was checked:** on 2026-12-23 the owner opened and ran the project on macOS with Godot 4.8 stable. The placeholder triangle appeared, the Debugger showed no errors and the project check passed. Steps marked *awaiting owner check* have not been confirmed on a Mac. All commands except `mdfind`, which only macOS has, were run on Linux from a fresh clone.

You need Git and Godot. VS Code is handy for the Markdown files. The first race needs no compiler, server, paid subscription or controller.

## 1. Install Godot 4.8

1. Open the [Godot 4.8 download page](https://godotengine.org/download/archive/4.8-stable/) and get the standard macOS build for Apple Silicon, not the .NET one.
2. Unzip it and drag Godot into Applications.
3. Confirm the version in Terminal. It should start with `4.8.stable`.

   ```sh
   /Applications/Godot.app/Contents/MacOS/Godot --version
   ```

Use 4.8 exactly. The project check rejects other versions, and a newer editor may rewrite project files.

## 2. Clone the repository

```sh
git clone --branch staging https://github.com/sthefanoc/bora-racing.git
cd bora-racing
```

`staging` has the latest integrated work. `production` is the default branch and holds only milestones the owner has approved, so it has no `game` folder until M0 is promoted.

Already have a clone from before `main` was renamed? See [Update an older clone](#update-an-older-clone).

## 3. Open and run the game

1. Start Godot. In the project manager choose **Import** and select `game/project.godot` in your clone.
2. Wait for the first import to finish.
3. Press the Play button at the top right, or Cmd+B.

You should see a triangle. Check that the **Debugger** panel at the bottom has no errors. If something is wrong, use the [debugging guide](debugging.md), which also lists the commands for running from a terminal.

## 4. Run the project check

From the repository root:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh
```

It imports the project, loads every script and scene, runs the game briefly without a window and runs the tests. The last line should be `Check passed`.

If it says that `GODOT is not a program that can be run`, Godot is not at that path. Find it with the command below, then move the app to `/Applications` and name it `Godot`:

```sh
mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'"
```

After the check passes, look for files that Godot changed:

```sh
git status --short
```

On a clean clone this prints nothing. After adding a script or an asset, commit the `.uid` or `.import` file Godot creates beside it. CI runs the same check on every pull request. The [test guide](testing.md#automated-check) explains each step.

## Test the latest staging build

*Updating with Git: awaiting owner check on macOS.* Commit or stash your own changes first, then run this from the repository root:

```sh
git switch staging
git pull --ff-only
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh
git rev-parse --short HEAD
```

The last command prints the revision to write in your notes. Run the game and try the relevant rows of the [playtest sheet](testing.md). To record what you saw, copy the block under [Session log](testing.md#session-log) and fill it in.

To change something, start a branch from `staging` and follow [CONTRIBUTING.md](../CONTRIBUTING.md).

## Update an older clone

The `main` branch was renamed to `production` on 2026-12-23. Run this once in each clone that has a local `main` branch. *Awaiting owner check.*

```sh
git branch -m main production
git fetch origin --prune
git branch -u origin/production production
git remote set-head origin -a
```

If the first command says there is no branch named `main`, skip it and the third one.

## Linux

Download and unpack Godot in a folder outside the repository:

```sh
curl -fLO https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
unzip Godot_v4.8-stable_linux.x86_64.zip
export GODOT="$PWD/Godot_v4.8-stable_linux.x86_64"
"$GODOT" --version
```

[Clone the repository](#2-clone-the-repository) from the same terminal. Then, from its root, run the check and open the editor:

```sh
game/tools/check.sh
"$GODOT" --editor --path game
```

## New to Godot?

Work through [Godot's first 2D game](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) in a separate folder. Focus on scenes, input and signals.
