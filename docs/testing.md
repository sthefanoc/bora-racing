# Playtest sheet

Run the relevant rows after each feature. Repeat all implemented rows before a milestone. Untested rows stay blank.

| Check | Procedure | Expected result | Pass / fail |
| --- | --- | --- | --- |
| Handling | Coast, brake, reverse and hit a wall at an angle | Car slows predictably and can drive away | |
| Lap integrity | Cross finish repeatedly, reverse through a gate, skip gate 2 | No false lap | |
| Race | Follow all gates in order for three circuits | One result on third finish | |
| Shared keyboard | Hold W + A and Up + Right together, then try both fire keys | Both drivers respond. Try different bindings or a gamepad if the keyboard drops keys | |
| Restart | Pause during lap two, resume, then restart | Time freezes on pause. Restart clears progress and effects | |
| Combat | Cross strip twice in one lap, fire, hit during immunity | One charge, one spend, no repeated slowdown | |
| Career | Lose once, reopen results, buy grip, relaunch | 60 earned once, zero left, grip owned | |
| Versus | Finish a local match and reopen career | Career unchanged | |
| Recovery | Use a disposable test profile with an invalid save | Backup loads or recovery is offered without overwriting original | |
| City progression | Win the Rio final, relaunch, then win the São Paulo cup | São Paulo stays unlocked after relaunch and its final unlocks Salvador | |
| Offline | Launch exported app without internet and race twice | Menus, racing and saves work | |

## Session log

Copy this block for each session. Find the revision with `git rev-parse --short HEAD` after the first commit.

- Date, revision and Godot version —
- Device, input and mode —
- Single change under test —
- Steps and expected behavior —
- Observed behavior and debugger errors —
- Next change to try —

For the first outside playtest, watch where the driver first loses control. Ask which corner they would like to try again. Compare lap times and wall hits across three attempts before adjusting handling.

## Automated check

One command checks the whole project. It needs Godot 4.8 and works on a fresh clone, from any folder. From the repository root on a Mac:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh
```

| Step | What it checks |
| --- | --- |
| import | Assets import without errors |
| load | Every script, scene and resource outside `addons` loads, even if nothing uses it yet |
| smoke | The main scene runs for 120 frames without errors |
| tests | Every GUT test in `game/tests` runs and passes |

It exits 0 if everything passed, 1 if a step failed and 2 if it could not start. A step that takes longer than 180 seconds is stopped and fails. Set `CHECK_TIMEOUT` to change the limit, and `CHECK_LOG_DIR` to keep the full logs.

### Add a test

Create `game/tests/test_<subject>.gd`, start it with `extends GutTest` and name each test function `test_<behavior>`. GUT silently ignores files without the `test_` prefix. Commit the `.uid` file Godot creates beside the script. Use `game/tests/test_project.gd` as an example and see the [GUT documentation](https://gut.readthedocs.io/).

An unexpected error fails the test that raised it. If the error is the point of the test, confirm it with `assert_push_error`. A test marked `pending` does not fail the check, but the result line counts it.

### GUT

`game/addons/gut` is an unmodified copy of [GUT 9.7.1](https://github.com/bitwes/Gut/tree/v9.7.1) (MIT license, in `LICENSE.md` there). It is the `addons/gut` folder of [the v9.7.1 archive](https://codeload.github.com/bitwes/Gut/tar.gz/refs/tags/v9.7.1), SHA-256 `6da99c4e9228d9bec3fb4bd1730a487770a989f0f511dac82a2897a964613385`. To upgrade, replace the whole folder.

On the first import Godot 4.8 adds three default settings to 13 of GUT's `.import` files, so Git lists them as changed. Leave them out of commits.
