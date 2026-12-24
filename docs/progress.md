# Progress

Snapshot from 2026-12-24. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11. The M2 tasks, BR-025 to BR-039, are issues #51 to #65, which is NNN + 26. BR-040 onward has no issues yet; they are created as each milestone approaches.

## Current milestone

[M2 · Race system](https://github.com/sthefanoc/bora-racing/milestone/3): a three-lap time trial with a countdown, laps that cannot be faked, a clock and results. It is built on `staging`, one group of tasks at a time.

## Completed milestones

[M1 · Driving prototype](https://github.com/sthefanoc/bora-racing/milestone/2) is complete on `staging`: BR-010 to BR-024. The car can be driven around the oval with W/A/S/D. It steers with limited grip, loses speed against walls and returns to the start with R. F3 shows live driving values. The owner approved the handling on 2026-12-23 in the [first recorded playtest](playtests/2026-12-23-driving.md), and an automated lap test protects it. Its promotion to `production`, [#69](https://github.com/sthefanoc/bora-racing/pull/69), was merged on 2026-12-23 (`4d55700`).

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1) is complete: BR-001 to BR-009 and the stricter project check ([#35](https://github.com/sthefanoc/bora-racing/issues/35)). The owner merged its promotion to `production`, [#45](https://github.com/sthefanoc/bora-racing/pull/45), on 2026-12-23 (`3e397b1`).

The owner's macOS checks were done on 2026-12-23: launching the game, passing the project check and updating a clone after `main` was renamed to `production`. [Setup](setup.md) says what they covered.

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

## Active tasks

- BR-037 + BR-038 · Time trial rules and saved best times ([#63](https://github.com/sthefanoc/bora-racing/issues/63), [#64](https://github.com/sthefanoc/bora-racing/issues/64)): in review in [#77](https://github.com/sthefanoc/bora-racing/pull/77)
- BR-039 · Test race progression and invalid laps ([#65](https://github.com/sthefanoc/bora-racing/issues/65)): automated tests and new [playtest instructions](playtests/README.md), built on #77. The owner's playtest and its report follow in a separate pull request

## Blockers

None.

## Owner decisions

The handling drive on 2026-12-23, on a Mac with wall response in place, settled these. The answers are in [#18](https://github.com/sthefanoc/bora-racing/issues/18).

- Braking for the hairpin felt better than scraping through it, so corners reward braking.
- The speed is just right for this track, so laps stay at about 8 seconds.
- Steering looks right.
- Wall hits "could be a little worse", but are fine for now. Harsher walls are a separate follow-up, [#50](https://github.com/sthefanoc/bora-racing/issues/50).
- The owner wanted another lap.
- F3 works on the owner's Mac only with Fn.

The owner also chose to count that drive as the first playtest.

## Next recommended tasks

1. Merge #77, then the tests of BR-039.
2. The owner's M2 playtest on a Mac, following the [instructions](playtests/README.md) from start to finish, with a report. It closes BR-039 and with it M2, and settles the last open criterion of BR-023 ([#24](https://github.com/sthefanoc/bora-racing/issues/24)).
3. The promotion of M2 to `production`.

Also ready, at low priority: [#43](https://github.com/sthefanoc/bora-racing/issues/43), protecting hand-added track walls, and [#50](https://github.com/sthefanoc/bora-racing/issues/50), making wall hits cost a little more.

The [roadmap](roadmap.md#m2--race-system) lists every M2 task.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), approved by the owner on 2026-12-23
