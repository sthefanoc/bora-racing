# Progress

Snapshot from 2026-12-23. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11.

## Current milestone

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1). M1 issues are written and wait for it.

## Completed milestones

None. There is no playable build yet.

## Completed tasks

No BR tasks. The design, roadmap and orchestration guide are on `staging`.

## Active tasks

- BR-001 + BR-003 · Godot project and display settings
- BR-008 · Contribution guidelines and templates
- [#26](https://github.com/sthefanoc/bora-racing/issues/26) · Refined plan, workflow and this page

## Open PRs

See the [open pull requests](https://github.com/sthefanoc/bora-racing/pulls).

## Blockers

None.

## Pending owner decisions

- Should corners reward braking, or should the car be drivable flat-out? Settled at the BR-017 drive.
- At full speed a lap of a one-screen course takes about 8 seconds. Accept that, or slow or shrink the cars? Decide before making track art.

## Next recommended tasks

1. After BR-001 + BR-003 merges: BR-002 + BR-005, BR-004 and BR-006 in parallel.
2. BR-007 after BR-006, then BR-009 to finish M0.

The [roadmap](roadmap.md#m0-and-m1-order) has the full order.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), provisional
