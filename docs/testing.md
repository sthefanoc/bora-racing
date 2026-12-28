# Playtest sheet

Run the relevant rows after each feature. Repeat all implemented rows before a milestone. Untested rows stay blank.

| Check | Procedure | Expected result | Pass / fail |
| --- | --- | --- | --- |
| Handling | Coast, brake, reverse and hit a wall at an angle | Car slows predictably and can drive away | |
| Best time | Finish a time trial, close the game, open it and finish a slower one | "Your first best time!", then the best time from before | |
| Lap integrity | Cross the finish repeatedly, drive a lap the wrong way, back up over the finish, press R just before it | No false lap. The next normal lap counts | |
| Race | Hold W during the countdown, then drive three laps | The car waits for "Go!". Laps and clock are right, and the results open on the third finish | |
| Against the computer | Win a race, then stand still for a few seconds at the start of another and finish it | The first ends with your finish. In the second you can finish after "Computer wins!". Enter starts another race | |
| Level | Change the level on the start screen, race, close the game and open it again | The results name the level, and it is still chosen after the relaunch | |
| Shared keyboard | Hold W + A and Up + Right together, then try both fire keys | Both drivers respond. Try different bindings or a gamepad if the keyboard drops keys | |
| Keys | Change a key of each player on the Controls screen, race, close the game and open it again | The new keys drive at once and after a relaunch. The start screen shows them | |
| Controllers | Do the [controller test](playtests/README.md#5-controller-test) with real controllers | Every step works. Never done yet: so far only synthetic input has been tested | |
| Restart | Pause during lap two, resume, then restart. After the results, race again | Time freezes on pause. Both start over with a countdown, no laps and a clock at zero | |
| Charge | In a race, cross the strip twice in one lap, boost, press boost again without a charge, and restart | One charge, one boost, then "empty". No charge after the restart | |
| Combat | Fire, hit during immunity | One spend, no repeated slowdown | |
| Career | Finish the first event as second, choose Race again and leave through the pause panel, then close the game and open it again | 60 credits once, and the second event is open, also after the relaunch | |
| Garage | With 60 credits, buy grip, relaunch | Zero left, grip owned | |
| Versus | Finish a local match and reopen career | Career unchanged | |
| Recovery | Use a disposable test profile with an invalid save | Backup loads or recovery is offered without overwriting original | |
| City progression | Win the Rio final, relaunch, then win the São Paulo cup | São Paulo stays unlocked after relaunch and its final unlocks Salvador | |
| Offline | Launch exported app without internet and race twice | Menus, racing and saves work | |

## Session log

Follow the [playtest instructions](playtests/README.md). They explain how to get the staging build, what to try and what to write down, with a report to copy. The reports so far are the [drive of 2026-12-23](playtests/2026-12-23-driving.md), the [time trial of 2026-12-24](playtests/2026-12-24-time-trial.md) and the [two players, computer and career of 2026-12-28](playtests/2026-12-28-career.md).

For the first outside playtest, watch where the driver first loses control. Ask which corner they would like to try again. The owner found curves "a bit hard" but fine with practice, so note whether a new player gets the hang of them. Compare lap times and wall hits across three attempts before adjusting handling.

## Automated check

One command checks the whole project. It needs Godot 4.8 and works on a fresh clone, from any folder. From the repository root on a Mac:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh
```

| Step | What it checks |
| --- | --- |
| import | Assets import without errors |
| load | Every script, scene and resource outside `addons` loads, even if nothing uses it yet, no scene loses nodes, and no two files share a UID |
| smoke | The main scene opens, and key presses lead to the career, into its garage and back, and through a career race, a race against the computer, a time trial and a versus race. Each runs for 240 frames, which includes the countdown and a second of racing, without errors |
| tests | Every GUT test runs and passes, and no test is left out because of its name or folder. Four processes share the test files, which saves more than half of the time |

It exits 0 if everything passed, 1 if a step failed and 2 if it could not start. It takes one to three minutes. If a test fails, the check says in which of the four parts, and prints the end of its log with the name of the test.

A step that takes longer than ten minutes hangs, so it is stopped and fails. The last lines then name the test that was running. Set `CHECK_TIMEOUT` to another number of seconds to change the limit, and `CHECK_LOG_DIR` to keep the full logs. `gut_pre_run.gd` deals out the test files, the slowest first. In the end the check compares what the parts ran with the files in `game/tests`, and fails if one is missing or ran twice. If one part takes much longer than the others, update its list.

### CI

GitHub Actions runs this check on every pull request to `staging` or `production` and on every push to them, using [`check.yml`](../.github/workflows/check.yml). It also fails if the check changes or creates files, which usually means a `.uid` or `.import` file was not committed. Editing a pull request also starts a new run, so that changing its target branch does. When a run fails, times out or is cancelled after the check has started, its page has the full logs under **Artifacts** as `check-logs`, for seven days. To change the Godot version, update the release and its checksum in the workflow together with `GODOT_VERSION` in `check.sh`.

### Add a test

Create `game/tests/test_<subject>.gd`, start it with `extends GutTest` and name each test function `test_<behavior>`. Commit the `.uid` file Godot creates beside the script. Use `game/tests/test_project.gd` as an example and see the [GUT documentation](https://gut.readthedocs.io/).

An unexpected error fails the test that raised it. If the error is the point of the test, confirm it with `assert_push_error`. A test marked `pending` does not fail the check, but the result line counts it.

GUT skips tests that break its naming rules, so the check fails and names the file when it finds one:

- a file in `game/tests` with `test_` functions but another name, such as `car_test.gd` or `Test_car.gd`
- a test file outside `game/tests`
- a test file without any `test_` function
- an inner class with `test_` functions that does not start with `Test`, does not extend `GutTest` or sits inside another inner class

Helper scripts and shared base classes can live in `game/tests`. Do not start their file names with `test_`. A base class may contain `test_` functions if a test file extends it.

### Saves in tests

Tests never touch the player's saves. Whatever runs as `godot -s script.gd`, which includes GUT, the smoke step and any script of your own, gets an empty temporary folder from `SaveLocation.get_dir()`. Godot deletes it at the end. There is nothing to remember in a test, as long as game code finds its save folder through `SaveLocation`; a test fails if another script names the player's folder. A test that needs a folder of its own gets it from `TempFolder.create()` in `tests/temp_folder.gd`, because several processes run tests at the same time.

- All tests in one run share that folder. For a folder of its own, a test sets the environment variable `BORA_SAVE_DIR` and puts it back afterwards.
- Set the same variable to play without touching your own times: `BORA_SAVE_DIR=/tmp/bora-try godot --path game`.
- The test with a save file that cannot be opened is `pending` when you run the check as root, who can open every file. It runs in CI and for a normal user.
- Running tests from GUT's panel in the editor is not protected, because GUT then runs as an ordinary scene. The panel is off in this project.

### Clicks in tests

A simulated click can miss the game without any error, and a test that expects nothing to happen then passes for the wrong reason. `test_pause.gd` and `test_results_screen.gd` show how to avoid it:

- Send it with `get_tree().root.push_input(event, true)`. Without `true` the place counts in window pixels, and the window has another size without a screen.
- Hide GUT's own window in `before_all()`, because it lies on top of the game.
- If the click should change nothing, check that a control received it.

### Lap test

`game/tests/test_laps.gd` protects the handling the owner approved on 2026-12-23. An autopilot drives the race's own car for three laps, once braking for the hairpin and once flat-out. The test expects:

- lap times within 1% of the measured ones, about 7.9 seconds braking and 8.1 flat-out after a slower first lap
- no wall hits when braking, and one to three per lap when flat-out
- about 250 px/s at the start of the hairpin when braking
- braking to win every lap by more than 0.1 seconds

If it fails, the handling, the track or the starting place changed. If that was not intended, fix the change. If it was, have the owner drive it, then replace the lap times at the top of the file with the ones the test prints. Do not widen the tolerance.

The times were measured on Linux. Lap times barely change even at half or four times the tick rate, and the test also passed on a Mac with Apple Silicon, at `fc3244b`. If the test fails on one computer and passes in CI with the same code, report the printed times.

It does not notice a change in coasting or reversing, which the autopilot never does, or these:

- stronger brakes, or faster steering below 200 px/s
- `wall_speed_loss` anywhere from 0.4 to 1, because a scrape is short
- how the car feels

Small changes can also pass, such as 5% more or less grip, or a car that turns 10% faster than it should; other tests catch those.

The car tests catch a change to any of the starter numbers. Feel needs a [playtest](playtests/README.md).

### Race simulations

`game/tools/simulate.sh` lets computer cars race each other, many times faster than real time, and prints how it went. Run it after changing the computer driver, the difficulty levels, the car or a track:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/simulate.sh
```

Without options it runs ten races of two cars on every layout. `--help` lists the options. This runs a single race of four cars on the oval:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/simulate.sh --layout=test_oval --cars=4 --races=1 --seed=7
```

- **The same options give the same races.** The seed decides how each driver differs from its level and how it gets away when it is stuck. Race 7 of a long run is the same race as `--races=1 --seed=7`, so one that went wrong can be looked at alone. Only the last line of the output, the time it took, changes. Another version of Godot or another kind of computer may give slightly different races.
- **Levels** change from race to race. Within nine races, two cars meet at every pair of levels, also at the same one, and in both orders on the grid. `--levels=normal` lets only normal cars race. Equally fast cars stay together for longer, so they can touch more often.
- **New layouts join by themselves**: every scene in `tracks/` or `tests/` with a `Track` at its root. Two of them must not have the same file name. With more cars than start markers, the others line up behind them.

| Column | Meaning |
| --- | --- |
| Finished | Cars that completed all laps. The race ends 30 seconds after the first car finished, so a slow one can miss it |
| Best, average and slowest lap | Without the first lap of each race, which begins from a standstill |
| Wall hits | New hits until the car finished, not the time spent along a wall |
| Reversed | How often a car got nowhere and reversed. That is normal after a bump and no fault by itself |
| Put back | How often reversing was not enough and the car was put back at a gate. Such a race "needed help" |
| Explosions | How often a car lost all of its [health](architecture.md#car-health). Each car has the health of its own level here, also if the levels in a race differ |

Below the table is a line per layout, also with the hits between cars. After its last lap a car rolls to a stop without steering, so what it hits then says nothing about the driver. The same line gives those hits apart.

Then comes a line for each car that was put back or did not finish: which race, when, where, and how far away the nearest car was.

| Exit code | Meaning |
| --- | --- |
| 0 | All cars finished without help |
| 1 | A car did not finish, or the simulation itself had an error |
| 2 | Wrong options, or it could not start |
| 3 | All cars finished, but some had to be put back |

Results worth keeping go into `docs/simulations/`, with the command and the commit. The latest of these races are from [2026-12-25](simulations/2026-12-25-computer-races.md).

The project check does not run it. Instead, `test_race_simulation.gd` runs one race on every layout, new ones included, and makes sure that the tool notices broken drivers.

### Career simulations

`game/tools/simulate.sh career` lets simulated players race every event with every car and upgrade, and then play whole careers. Run it after changing a prize, a price, a car, an upgrade, an event or the computer driver:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/simulate.sh career
```

It takes a few minutes, because every processor core runs one process. `--help` lists the options: only some players, only the single races or only the careers, or more of them. It never touches your own career. The number of processes does not change the results.

To see what a change would do before you make it, try it with an option. The files stay as they are:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/simulate.sh career --cornering=normal:0.75 --change=practice_3:normal:3
```

This lets the normal level take bends at 0.75, and makes the final a race of three laps against it.

- **The players** are six strengths of the [computer driver](architecture.md#computer-drivers), from a beginner who is slower than the easy computer to one as good as the hard one. Each lap they take the bends a little faster or slower. They drive the same car all the time, do not learn and never give up, so real players will differ. They neither take [charging strips](architecture.md#charge-and-boost) nor boost.
- **In a career** they choose what the menus suggest and buy the next item as soon as they can pay for it, once with the cheapest item first and once with the most expensive. The minutes include countdowns, but not menus.
- **Never** means not within 25 races, and "(3 of 5)" that only three of five careers got there.
- **It exits 0** if it ran, whatever came of it: reading the tables is up to you.

The latest [report](simulations/2026-12-27-career-economy.md) says what the first prices lead to. The project check does not run this. Instead, `test_career_simulation.gd` makes sure that a good player can win every event with the starter and no upgrades, and `test_career_relaunch.gd` plays one career through the menus, with everything bought, a real relaunch at every critical moment and a damaged save in the middle.

### Add an image or sound

Godot writes a `.import` file beside each new asset. Until it exists, the first check can fail with "no resource loaders" if a script preloads the asset. Import, commit the `.import` file and run the check again:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --import
```

Godot does not retry a failed import, so a broken asset that nothing uses fails only the first run. If CI reports an import error that you do not see, delete `game/.godot` and run the check again.

### Known limits

The check does not notice:

- a shader with an error that no scene uses
- `push_warning` and other warnings, except for nodes lost from a scene
- a signal connection to a missing method in a scene that neither the smoke step nor a test opens
- an exported node path to a node that does not exist
- a custom `run/main_loop_type`, because the smoke run replaces it
- a misspelled test function, such as `tests_wall_hit`, beside correct ones
- anything that needs a real renderer, sound or a person, because it runs without a window

### GUT

`game/addons/gut` is a copy of [GUT 9.7.1](https://github.com/bitwes/Gut/tree/v9.7.1) (MIT license, in `LICENSE.md` there). It is the `addons/gut` folder of [the v9.7.1 archive](https://codeload.github.com/bitwes/Gut/tar.gz/refs/tags/v9.7.1), SHA-256 `6da99c4e9228d9bec3fb4bd1730a487770a989f0f511dac82a2897a964613385`.

Every file matches the archive except 13 `.import` files, which describe how Godot imports GUT's images. Godot 4.8 adds these default settings to them on the first import, and they are committed so that a new clone stays clean:

```text
compress/high_quality_mode=0
mipmaps/preserve_alpha_test_coverage=false
mipmaps/alpha_test_threshold=0.5
```

To upgrade GUT:

1. Replace the whole folder with the one from the new archive, update the version and checksum above, and commit.
2. Run the check, which imports the project. In `git diff`, confirm that only `.import` files changed and only by added default settings.
3. Commit those files separately and update the list above.

A new Godot version can also rewrite these files. In that case repeat steps 2 and 3.
