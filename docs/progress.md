# Progress

Snapshot from 2026-12-23. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11. BR-025 onward has no issues yet; they are created as each milestone approaches.

## Current milestone

[M1 · Driving prototype](https://github.com/sthefanoc/bora-racing/milestone/2), on `staging`. The car accelerates, brakes and reverses in tests, and the oval track is in the race scene. Nobody can drive it yet.

## Completed milestones

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1) is complete on `staging`: BR-001 to BR-009 and the stricter project check ([#35](https://github.com/sthefanoc/bora-racing/issues/35)) are merged. It reaches `production` through its own promotion PR, which needs the owner's approval.

The owner's macOS checks were done on 2026-12-23: launching the game, passing the project check and updating a clone after `main` was renamed to `production`. They used an early version; [setup](setup.md) says what they covered.

## Completed tasks

M1 tasks merged to `staging`:

- BR-010 + BR-015 · Reusable car scene and vehicle statistics ([#36](https://github.com/sthefanoc/bora-racing/pull/36))
- BR-012 + BR-014 · Acceleration, coasting, braking and reverse ([#40](https://github.com/sthefanoc/bora-racing/pull/40))
- BR-020 + BR-021 + BR-022 · Oval track, boundaries and camera ([#39](https://github.com/sthefanoc/bora-racing/pull/39))

## Active tasks

- BR-011 · Player input ([#41](https://github.com/sthefanoc/bora-racing/pull/41))
- BR-013 · Steering ([#42](https://github.com/sthefanoc/bora-racing/pull/42))

## Blockers

None for M1.

## Pending owner decisions

- Make the CI job `check` required on `production` too? Recommended. `staging` already requires a PR and a passing `check`; `production` requires only a PR.
- Should corners reward braking, or should the car be drivable flat-out? Settled at the BR-017 drive.
- At full speed a lap of a one-screen course takes about 8 seconds. Accept that, or slow or shrink the cars? Decide before making track art.

## Next recommended tasks

1. Promote M0 to `production`.
2. BR-016 · Wall collisions, after BR-013.
3. The owner's first drive, which also needs BR-011.
4. BR-017 · Tune grip and lateral movement.

Also ready, at low priority: [#43](https://github.com/sthefanoc/bora-racing/issues/43), protecting hand-added track walls.

The [roadmap](roadmap.md#m0-and-m1-order) has the full order.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), provisional
