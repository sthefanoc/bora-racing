# Set up the project

These steps take you from an empty folder to the running game. They are written for a Mac with Apple Silicon. [Linux](#linux) needs only different download and program paths.

**What was checked:** the commands were run on Linux from a fresh clone, except the Mac-only `mdfind`. On 2026-12-23 the owner did the following on macOS with Godot 4.8 stable:

- opened and ran the project for the first time, with no Debugger errors
- found Godot with `mdfind`
- passed the project check on `staging` with Godot `4.8.stable.official.6b1d9928d`: 20 files loaded, 120 smoke frames and 35 tests
- pulled `staging`, and updated a clone after the branch rename
- drove the car on a later `staging` with W/A/S/D: controls and collisions worked as expected, and first impressions were good
- drove again once cars lost speed against walls (BR-016), and approved the handling. F3 worked, but only with Fn

On 2026-12-24 (UTC) the owner did the following on macOS, with `staging` at `fc3244b`:

- passed the project check, which now includes the lap tests. The number of tests was not reported
- played the time trial, with no errors or warnings in the Debugger. The [playtest report](playtests/2026-12-24-time-trial.md) has the details

On 2026-12-28 (UTC) the owner did the following on macOS, with the newest `staging`, which was `43efc90` at that time:

- passed the project check with Godot `4.8.stable.official.6b1d9928d`: 144 files loaded, all four modes ran, and 624 tests passed
- played against the computer and through the career. They also raced another person, in a version they did not state. The [playtest report](playtests/2026-12-28-career.md) has the details

Newer versions, and anything not listed here, have not been confirmed on a Mac.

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

`staging` has the latest integrated work. `production`, the default branch, holds only milestones the owner has approved. For the last approved version, run `git switch production`.

If there is no `game` folder, you are on a `production` from before the first milestone, M0, was promoted. Run `git switch staging`.

Already have a clone from before `main` was renamed? See [Update an older clone](#update-an-older-clone).

## 3. Open and run the game

1. Start Godot. In the project manager choose **Import** and select `game/project.godot` in your clone.
2. Wait for the first import to finish.
3. Press the Play button at the top right, or Cmd+B.

You should see a menu with **Career**, **Race**, **Time trial**, **Versus**, **Controls** and **Quit**. Return opens the career. For a single race press the Down arrow once, then Return, and an orange and a purple car appear on an oval track. The orange one is yours. If it does not react to the keyboard, your version is from before keyboard control (BR-011) was added. Check that the **Debugger** panel at the bottom has no errors. If something is wrong, use the [debugging guide](debugging.md), which also lists the commands for running from a terminal.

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

Commit or stash your own changes first, then run this from the repository root:

```sh
git switch staging
git pull --ff-only
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh
git rev-parse --short HEAD
```

The last command prints the revision to write in your notes. Run the game and follow the [playtest instructions](playtests/README.md), which also have a report to copy. The [playtest sheet](testing.md) lists what to check for each feature.

To change something, start a branch from `staging` and follow [CONTRIBUTING.md](../CONTRIBUTING.md).

## Update an older clone

The `main` branch was renamed to `production` on 2026-12-23. Run this once in each clone made before then:

```sh
git branch -m main production
git fetch origin --prune
git branch -u origin/production production
git remote set-head origin -a
```

The first command can fail in two ways:

- **There is no branch named `main`:** skip it. Skip the third command too, unless you have a local `production` branch.
- **A branch named `production` already exists:** run the other three commands, then delete the old branch:

  ```sh
  git switch staging
  git branch -d main
  ```

  If Git says that `main` is not fully merged, it may have commits of your own. Move them to another branch before deleting it.

To check the result, run `git branch -vv`. `production` should show `[origin/production]`, and `staging`, if you have it, `[origin/staging]`. Either may also say that it is behind.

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
