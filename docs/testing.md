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
