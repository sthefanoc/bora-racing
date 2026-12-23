# Progress

Snapshot from 2026-12-23. GitHub has live status: [milestones](https://github.com/sthefanoc/bora-racing/milestones), [issues](https://github.com/sthefanoc/bora-racing/issues), [pull requests](https://github.com/sthefanoc/bora-racing/pulls). Update this page at meaningful handoffs. Task BR-NNN is issue NNN + 1 for BR-001 to BR-024, so BR-010 is #11. BR-025 onward has no issues yet; they are created as each milestone approaches.

## Current milestone

[M0 · Project foundation](https://github.com/sthefanoc/bora-racing/milestone/1) ends with BR-009. [M1 · Driving prototype](https://github.com/sthefanoc/bora-racing/milestone/2) has started on `staging`.

## Completed milestones

None promoted yet. There is no playable build.

## Completed tasks

Merged to `staging`:

- BR-001 + BR-003 · Godot project and display settings ([#28](https://github.com/sthefanoc/bora-racing/pull/28))
- BR-002 + BR-005 · Conventions and agent guidance ([#30](https://github.com/sthefanoc/bora-racing/pull/30))
- BR-004 · Debugging guide ([#31](https://github.com/sthefanoc/bora-racing/pull/31))
- BR-006 · Automated tests and the project check ([#32](https://github.com/sthefanoc/bora-racing/pull/32))
- BR-007 · GitHub Actions ([#33](https://github.com/sthefanoc/bora-racing/pull/33))
- BR-008 · Contribution guidelines and templates ([#27](https://github.com/sthefanoc/bora-racing/pull/27))
- [#26](https://github.com/sthefanoc/bora-racing/issues/26) · Refined plan, workflow and this page ([#29](https://github.com/sthefanoc/bora-racing/pull/29))

On 2026-12-23 the owner opened and ran the project on macOS with Godot 4.8 stable, with no Debugger errors. The same day the owner renamed `main` to `production` on GitHub. Older clones need [a one-time update](setup.md#update-an-older-clone).

## Active tasks

- BR-009 · Local setup guide, in the PR that updates this page
- BR-010 + BR-015 · Reusable car scene and vehicle statistics
- BR-020 + BR-021 + BR-022 · Oval track, boundaries and camera
- [#35](https://github.com/sthefanoc/bora-racing/issues/35) · Remaining gaps in the project check and CI

## Open PRs

See the [open pull requests](https://github.com/sthefanoc/bora-racing/pulls).

## Blockers

The M0 promotion PR to `production` waits for BR-009 and the owner's macOS check run below. M1 work can continue on `staging`.

## Pending owner actions

- Run the [project check](setup.md#4-run-the-project-check) on macOS and confirm the result.

## Pending owner decisions

- Make the CI job `check` a required status for `staging` and `production`? Recommended, so GitHub blocks a merge when it fails.
- Should corners reward braking, or should the car be drivable flat-out? Settled at the BR-017 drive.
- At full speed a lap of a one-screen course takes about 8 seconds. Accept that, or slow or shrink the cars? Decide before making track art.

## Next recommended tasks

1. Merge BR-009, then open the M0 promotion PR once its blockers clear.
2. BR-011 and BR-012 + BR-014 after BR-010 + BR-015.

The [roadmap](roadmap.md#m0-and-m1-order) has the full order.

## Important technical decisions

- [0001 · Branch and merge workflow](decisions/0001-branch-and-merge-workflow.md)
- [0002 · Vendored GUT behind a check script](decisions/0002-vendored-gut-and-check-script.md)
- [0003 · Grip-limited steering and wall response](decisions/0003-grip-and-wall-response.md), provisional
