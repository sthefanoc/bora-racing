# Progress

Snapshot from 2026-12-23. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11. BR-025 onward has no issues yet; they are created as each milestone approaches.

## Current milestone

[M1 · Driving prototype](https://github.com/sthefanoc/bora-racing/milestone/2), on `staging`. The car can be driven around the oval with W/A/S/D. It steers with limited grip, loses speed against walls and returns to the start with R. The next step is the owner's handling drive.

## Completed milestones

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1) is complete on `staging`: BR-001 to BR-009 and the stricter project check ([#35](https://github.com/sthefanoc/bora-racing/issues/35)) are merged. The promotion PR to `production`, [#45](https://github.com/sthefanoc/bora-racing/pull/45), is open and awaits the owner.

The owner's macOS checks were done on 2026-12-23: launching the game, passing the project check and updating a clone after `main` was renamed to `production`. [Setup](setup.md) says what they covered.

## Completed tasks

M1 tasks merged to `staging`:

- BR-010 + BR-015 · Reusable car scene and vehicle statistics ([#36](https://github.com/sthefanoc/bora-racing/pull/36))
- BR-011 · Player input ([#41](https://github.com/sthefanoc/bora-racing/pull/41))
- BR-012 + BR-014 · Acceleration, coasting, braking and reverse ([#40](https://github.com/sthefanoc/bora-racing/pull/40))
- BR-013 · Steering ([#42](https://github.com/sthefanoc/bora-racing/pull/42))
- BR-016 · Wall collisions ([#47](https://github.com/sthefanoc/bora-racing/pull/47))
- BR-018 · Vehicle reset ([#46](https://github.com/sthefanoc/bora-racing/pull/46))
- BR-020 + BR-021 + BR-022 · Oval track, boundaries and camera ([#39](https://github.com/sthefanoc/bora-racing/pull/39))

## Active tasks

- BR-019 · Driving debug overlay ([#20](https://github.com/sthefanoc/bora-racing/issues/20))

## Blockers

None for M1.

## Pending owner decisions

- Approve and merge the M0 promotion, [#45](https://github.com/sthefanoc/bora-racing/pull/45). Both `staging` and `production` require a PR and a passing `check`.
- Should corners reward braking, or should the car be drivable flat-out? For an autopilot, braking for the hairpin is now slightly faster. The handling drive settles whether it feels right.
- At full speed a lap of a one-screen course takes about 8 seconds. Accept that, or slow or shrink the cars? Decide before making track art.

## Next recommended tasks

1. The owner's handling drive on current `staging`, the first with wall response.
2. BR-017 · Tune grip and lateral movement, from that feedback ([#18](https://github.com/sthefanoc/bora-racing/issues/18)).
3. BR-023 · Driving regression tests and playtest instructions ([#24](https://github.com/sthefanoc/bora-racing/issues/24)).
4. BR-024 · First recorded driving playtest ([#25](https://github.com/sthefanoc/bora-racing/issues/25)).

Also ready, at low priority: [#43](https://github.com/sthefanoc/bora-racing/issues/43), protecting hand-added track walls.

The [roadmap](roadmap.md#m0-and-m1-order) has the full order.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), provisional
