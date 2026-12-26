# Progress

Snapshot from 2026-12-26. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11. The M2 tasks, BR-025 to BR-039, are issues #51 to #65, which is NNN + 26. The M3 tasks, BR-040 to BR-051, are #79 to #90, which is NNN + 39. The follow-up on speed loss when cars collide is #92. The M4 tasks, BR-052 to BR-062, are #104 to #114, which is NNN + 52. The M5 tasks, BR-063 to BR-076, are #122 to #135, which is NNN + 59. BR-077 onward has no issues yet; they are created as each milestone approaches.

## Current milestone

[M5 · Career and garage](https://github.com/sthefanoc/bora-racing/milestone/6): earn credits, buy cars and upgrades, and go through a cup of events. The owner approved starting it with the prizes and prices in the [design](design.md#progression) as first values.

[M4 · Computer opponents](https://github.com/sthefanoc/bora-racing/milestone/5): race against the computer. All its tasks, BR-052 to BR-062, are done and on `staging`. In its [exit check](simulations/2026-12-25-computer-races.md) every computer car finished every race, without help. M4 now waits for the owner's playtest, step 3 of the [next tasks](#next-recommended-tasks).

[M3 · Local multiplayer](https://github.com/sthefanoc/bora-racing/milestone/4), where two people race and rematch on one screen, is built but not complete. It waits for the owner's playtest with two people, BR-051 ([#90](https://github.com/sthefanoc/bora-racing/issues/90)). The version to test, and the candidate for its promotion to `production`, is `087725f` on `staging`, the last commit before M4.

Nothing has been promoted to `production` since M2.

## Completed milestones

[M2 · Race system](https://github.com/sthefanoc/bora-racing/milestone/3) is complete: BR-025 to BR-039. The game is a three-lap time trial with a countdown, laps that cannot be faked, a clock, pause and restart, results and a best time that survives closing the game. The owner played it on a Mac in the [second recorded playtest](playtests/2026-12-24-time-trial.md). Its promotion to `production`, [#93](https://github.com/sthefanoc/bora-racing/pull/93), was merged on 2026-12-24 (`0bab2ca`).

[M1 · Driving prototype](https://github.com/sthefanoc/bora-racing/milestone/2) is complete: BR-010 to BR-024. The car can be driven around the oval with W/A/S/D. It steers with limited grip, loses speed against walls and returns to the start with R. F3 shows live driving values. The owner approved the handling on 2026-12-23 in the [first recorded playtest](playtests/2026-12-23-driving.md), and an automated lap test protects it. Its promotion to `production`, [#69](https://github.com/sthefanoc/bora-racing/pull/69), was merged on 2026-12-23 (`4d55700`).

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1) is complete: BR-001 to BR-009 and the stricter project check ([#35](https://github.com/sthefanoc/bora-racing/issues/35)). The owner merged its promotion to `production`, [#45](https://github.com/sthefanoc/bora-racing/pull/45), on 2026-12-23 (`3e397b1`).

The owner's first macOS checks were done on 2026-12-23: launching the game, passing the project check and updating a clone after `main` was renamed to `production`. On 2026-12-24 the check passed there again, now with the lap tests. [Setup](setup.md) says what these runs covered.

## Completed tasks

M1 tasks merged to `staging`:

- BR-010 + BR-015 · Reusable car scene and vehicle statistics ([#36](https://github.com/sthefanoc/bora-racing/pull/36))
- BR-011 · Player input ([#41](https://github.com/sthefanoc/bora-racing/pull/41))
- BR-012 + BR-014 · Acceleration, coasting, braking and reverse ([#40](https://github.com/sthefanoc/bora-racing/pull/40))
- BR-013 · Steering ([#42](https://github.com/sthefanoc/bora-racing/pull/42))
- BR-016 · Wall collisions ([#47](https://github.com/sthefanoc/bora-racing/pull/47))
- BR-017 · Handling values, kept as the owner approved them ([#66](https://github.com/sthefanoc/bora-racing/pull/66))
- BR-018 · Vehicle reset ([#46](https://github.com/sthefanoc/bora-racing/pull/46))
- BR-019 · Driving debug overlay ([#49](https://github.com/sthefanoc/bora-racing/pull/49))
- BR-020 + BR-021 + BR-022 · Oval track, boundaries and camera ([#39](https://github.com/sthefanoc/bora-racing/pull/39))
- BR-023 · Lap regression tests and playtest instructions ([#67](https://github.com/sthefanoc/bora-racing/pull/67))
- BR-024 · First driving playtest ([#68](https://github.com/sthefanoc/bora-racing/pull/68))

M2 tasks merged to `staging`:

- BR-025 + BR-027 + BR-028 · Race states, countdown and clock ([#70](https://github.com/sthefanoc/bora-racing/pull/70))
- BR-030 + BR-031 + BR-032 · Checkpoints, lap counting and invalid crossings ([#71](https://github.com/sthefanoc/bora-racing/pull/71))
- BR-035 · Race information on the HUD ([#72](https://github.com/sthefanoc/bora-racing/pull/72))
- BR-029 · Pause, resume and restart ([#73](https://github.com/sthefanoc/bora-racing/pull/73))
- BR-026 · Starting grid ([#74](https://github.com/sthefanoc/bora-racing/pull/74))
- BR-033 + BR-034 · Winners, draws and race results ([#75](https://github.com/sthefanoc/bora-racing/pull/75))
- BR-036 · Results screen and restart options ([#76](https://github.com/sthefanoc/bora-racing/pull/76))
- BR-037 + BR-038 · Time trial rules and saved best times ([#77](https://github.com/sthefanoc/bora-racing/pull/77))
- BR-039 · Tests of the whole race loop ([#78](https://github.com/sthefanoc/bora-racing/pull/78)) and the owner's playtest ([#91](https://github.com/sthefanoc/bora-racing/pull/91))

M3 tasks merged to `staging`:

- BR-040 + BR-041 · Input per player and keys for player 2 ([#94](https://github.com/sthefanoc/bora-racing/pull/94))
- BR-042 + BR-043 · Second car, player colors and numbers ([#96](https://github.com/sthefanoc/bora-racing/pull/96)), cars painted in those colors ([#98](https://github.com/sthefanoc/bora-racing/pull/98))
- BR-044 · Collisions between cars ([#95](https://github.com/sthefanoc/bora-racing/pull/95))
- BR-045 · Start screen to choose between time trial and versus ([#97](https://github.com/sthefanoc/bora-racing/pull/97))
- BR-049 · Controllers ([#100](https://github.com/sthefanoc/bora-racing/pull/100)), not yet tested with a real one
- BR-046 + BR-047 · Laps and standings of both players ([#101](https://github.com/sthefanoc/bora-racing/pull/101))
- BR-050 · Players choose their keys, and who gets a single controller ([#102](https://github.com/sthefanoc/bora-racing/pull/102)). Not yet tried on a Mac
- BR-048 · Versus results and rematches ([#103](https://github.com/sthefanoc/bora-racing/pull/103))

M4 tasks merged to `staging`:

- BR-052 + BR-053 + BR-054 + BR-055 · Computer driver that follows any track's racing line ([#115](https://github.com/sthefanoc/bora-racing/pull/115))
- BR-056 · Brake for corners, in the same computer driver ([#117](https://github.com/sthefanoc/bora-racing/pull/117))
- BR-058 · Race against the computer, from the start screen ([#116](https://github.com/sthefanoc/bora-racing/pull/116))
- BR-059 · Difficulty levels for the computer ([#118](https://github.com/sthefanoc/bora-racing/pull/118))
- BR-057 · Stuck computer cars reverse after one second and are put back at their last gate after about three ([#119](https://github.com/sthefanoc/bora-racing/pull/119))
- BR-060 · Computer cars get around slower and parked cars, and wait if there is no way past ([#120](https://github.com/sthefanoc/bora-racing/pull/120)). One seed on `ComputerSkill` repeats all computer drivers of a race
- BR-061 + BR-062 · [Race simulations](testing.md#race-simulations) and their [first report](simulations/2026-12-25-computer-races.md) ([#121](https://github.com/sthefanoc/bora-racing/pull/121))

M5 tasks merged to `staging`:

- BR-063 + BR-064 + BR-065 + BR-067 · Career profile: its fields, saving, recovery and credits ([#136](https://github.com/sthefanoc/bora-racing/pull/136))

## Active tasks

- BR-069 + BR-070 · Catalog of cars and upgrades ([#128](https://github.com/sthefanoc/bora-racing/issues/128), [#129](https://github.com/sthefanoc/bora-racing/issues/129)), in [#137](https://github.com/sthefanoc/bora-racing/pull/137)
- BR-071 + BR-072 · Purchases and ownership ([#130](https://github.com/sthefanoc/bora-racing/issues/130), [#131](https://github.com/sthefanoc/bora-racing/issues/131)), in [#138](https://github.com/sthefanoc/bora-racing/pull/138)
- BR-066 + BR-068 · [Career mode](architecture.md#career-mode): events, a placeholder cup, prizes and unlocks ([#125](https://github.com/sthefanoc/bora-racing/issues/125), [#127](https://github.com/sthefanoc/bora-racing/issues/127)), in [#140](https://github.com/sthefanoc/bora-racing/pull/140)
- A computer car cannot pass a player who is slow only in bends ([#141](https://github.com/sthefanoc/bora-racing/issues/141)). To be done before the owner plays the career

The M3 and M4 playtests wait for the owner.

## Blockers

The owner has had no computer at hand since 2026-12-25 and asked to continue development meanwhile. These wait for it:

- The playtest against the computer, and with it the end of M4
- BR-051, the playtest with two people ([#90](https://github.com/sthefanoc/bora-racing/issues/90)), and with it the end of M3 and its promotion
- Collisions that cost speed depending on where a car was hit ([#92](https://github.com/sthefanoc/bora-racing/issues/92)), which needs the answers from that playtest
- The tests with a real controller and of the key names on a Mac

## Owner decisions

The handling drive on 2026-12-23, on a Mac with wall response in place, settled these. The answers are in [#18](https://github.com/sthefanoc/bora-racing/issues/18).

- Braking for the hairpin felt better than scraping through it, so corners reward braking.
- The speed is just right for this track, so laps stay at about 8 seconds.
- Steering looks right.
- Wall hits "could be a little worse", but are fine for now. Harsher walls are a separate follow-up, [#50](https://github.com/sthefanoc/bora-racing/issues/50).
- The owner wanted another lap.
- F3 works on the owner's Mac only with Fn.

The owner also chose to count that drive as the first playtest.

The second playtest, on 2026-12-24, led to no changes. The owner found the countdown "about right" and curves "a bit hard", but fine with practice. Watch for that when someone new plays.

## Next recommended tasks

1. As soon as the owner has a computer: BR-051 · Playtest with two people ([#90](https://github.com/sthefanoc/bora-racing/issues/90)), on `087725f`. The automated versus race it asks for came with BR-048. Ask whether 30 seconds is the right time to wait for the second player. Use the [playtest page of that commit](https://github.com/sthefanoc/bora-racing/blob/087725f/docs/playtests/README.md), not the newest one, but skip its commands for getting the newest version. Instead, with Godot closed, run `git fetch` and `git switch --detach 087725f` in the project folder, and afterwards `git switch staging`. If Git refuses to switch, stop and ask for help; nothing is lost.
2. On the newest `staging`, try a real controller with the [controller test](playtests/README.md#5-controller-test), and step 10 of the [playtest instructions](playtests/README.md#3-what-to-try) on a Mac: are the key names right, and are new keys kept after a relaunch?
3. Play against the computer, step 8 of the same instructions. The owner decides whether the end of the race feels right: it ends with the player's finish, without a time limit. Also:
   - Race each level. Is easy too slow, or normal too hard? Between them is the biggest gap. A `cornering` of about 0.75 for normal would make it smaller. The owner chooses the [final values](architecture.md#difficulty).
   - Block the computer's car on purpose and watch it get away. Then try to hold it up for as long as you can. In a test, a driver that copied each of its moves at once could do so without end, but one that reacted as fast as a person cost it only 0.6 seconds.
4. Without the owner: [#141](https://github.com/sthefanoc/bora-racing/issues/141), because the owner should play the career only after it, and the other M5 tasks, once the active ones are merged: the garage screen ([#133](https://github.com/sthefanoc/bora-racing/issues/133)) with its button on the career screen, and then the rest.
5. After the playtest: collisions that cost speed depending on where a car was hit ([#92](https://github.com/sthefanoc/bora-racing/issues/92)).

Still open from BR-023 ([#24](https://github.com/sthefanoc/bora-racing/issues/24)): someone new to Godot follows the [playtest instructions](playtests/README.md) from start to finish. The owner's playtest used a short version of them.

Also ready, at low priority: [#43](https://github.com/sthefanoc/bora-racing/issues/43), protecting hand-added track walls, and [#50](https://github.com/sthefanoc/bora-racing/issues/50), making wall hits cost a little more.

The [roadmap](roadmap.md#m5--career-and-garage) lists every M5 task.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), approved by the owner on 2026-12-23
- [0004 · Collisions between cars](decisions/0004-collisions-between-cars.md), waiting for the owner's drive
