# 0001 · Branch and merge workflow

Accepted by the owner on 2026-12-23. Amended the same day: the owner renamed `main` to `production`, which is the default branch. The text below uses the new name.

## Context

The original rules required a `production` branch that did not exist at the time, and a promotion PR after every merge. Foundation tasks build on one another, so waiting for the owner to merge each one would stall the work.

## Decision

- Task branches start from `staging` and their PRs target `staging`.
- `production`, called `main` until the rename, holds promoted milestones. Each milestone gets one promotion PR to `production`, approved by the owner. It comes from a branch cut at the validated `staging` commit, so task merges during the review do not change what the owner is approving.
- The orchestrator may merge a task PR once CI passes, when CI exists, and an independent agent has approved the exact commit.
- Releases, promotions, scope and handling feel remain the owner's decisions.

The working rules are in [AGENTS.md](../../AGENTS.md#merging).

## Consequences

- Work continues between owner reviews, and the owner reviews a playable milestone instead of each task.
- Mistakes can reach `staging` without the owner seeing them. Independent review and CI are the safeguards, and `production` changes only with the owner's approval.
- GitHub's closing keywords do not fire on merges to `staging`, so the orchestrator closes issues.
