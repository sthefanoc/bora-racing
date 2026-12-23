# Progress

Snapshot from 2026-12-23. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11. The M2 tasks, BR-025 to BR-039, are issues #51 to #65, which is NNN + 26. BR-040 onward has no issues yet; they are created as each milestone approaches.

## Current milestone

[M1 · Driving prototype](https://github.com/sthefanoc/bora-racing/milestone/2), on `staging`. The car can be driven around the oval with W/A/S/D. It steers with limited grip, loses speed against walls and returns to the start with R. F3 shows live driving values. The owner approved the handling on 2026-12-23. What remains is BR-017, BR-023 and the first recorded playtest.

## Completed milestones

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1) is complete: BR-001 to BR-009 and the stricter project check ([#35](https://github.com/sthefanoc/bora-racing/issues/35)). The owner merged its promotion to `production`, [#45](https://github.com/sthefanoc/bora-racing/pull/45), on 2026-12-23 (`3e397b1`).

The owner's macOS checks were done on 2026-12-23: launching the game, passing the project check and updating a clone after `main` was renamed to `production`. [Setup](setup.md) says what they covered.

## Completed tasks

M1 tasks merged to `staging`:

- BR-010 + BR-015 · Reusable car scene and vehicle statistics ([#36](https://github.com/sthefanoc/bora-racing/pull/36))
- BR-011 · Player input ([#41](https://github.com/sthefanoc/bora-racing/pull/41))
- BR-012 + BR-014 · Acceleration, coasting, braking and reverse ([#40](https://github.com/sthefanoc/bora-racing/pull/40))
- BR-013 · Steering ([#42](https://github.com/sthefanoc/bora-racing/pull/42))
- BR-016 · Wall collisions ([#47](https://github.com/sthefanoc/bora-racing/pull/47))
- BR-018 · Vehicle reset ([#46](https://github.com/sthefanoc/bora-racing/pull/46))
- BR-019 · Driving debug overlay ([#49](https://github.com/sthefanoc/bora-racing/pull/49))
- BR-020 + BR-021 + BR-022 · Oval track, boundaries and camera ([#39](https://github.com/sthefanoc/bora-racing/pull/39))

## Active tasks

- BR-017 · Tune grip and lateral movement ([#18](https://github.com/sthefanoc/bora-racing/issues/18)), in review as [#66](https://github.com/sthefanoc/bora-racing/pull/66). It records the owner's answers and keeps every handling value
- BR-023 · Driving regression tests and playtest instructions ([#24](https://github.com/sthefanoc/bora-racing/issues/24))

## Blockers

None for M1.

## Owner decisions

The handling drive on 2026-12-23, on a Mac with wall response in place, settled these. The answers are in [#18](https://github.com/sthefanoc/bora-racing/issues/18).

- Braking for the hairpin felt better than scraping through it, so corners reward braking.
- The speed is just right for this track, so laps stay at about 8 seconds.
- Steering looks right.
- Wall hits "could be a little worse", but are fine for now. Harsher walls are a separate follow-up, [#50](https://github.com/sthefanoc/bora-racing/issues/50).
- The owner wanted another lap.
- F3 works on the owner's Mac only with Fn.

None are pending.

## Next recommended tasks

1. Finish BR-017 and BR-023.
2. BR-024 · First recorded driving playtest ([#25](https://github.com/sthefanoc/bora-racing/issues/25)), using the [playtest instructions](playtests/README.md).

Also ready, at low priority: [#43](https://github.com/sthefanoc/bora-racing/issues/43), protecting hand-added track walls, and [#50](https://github.com/sthefanoc/bora-racing/issues/50), making wall hits cost a little more. M2 starts with BR-025 ([#51](https://github.com/sthefanoc/bora-racing/issues/51)).

The [roadmap](roadmap.md#m0-and-m1-order) has the full order.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), approved by the owner on 2026-12-23
