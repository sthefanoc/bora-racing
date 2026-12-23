# Repository workflow instructions

## Branches and pull request targets

- There should always be two long-lived branches: `staging` and `production`.
- The `staging` branch is used to integrate and test changes before they are promoted.
- The `production` branch, the default, holds promoted, owner-approved milestones.
- Promote `staging` to `production` with one pull request per milestone, approved by the owner. Open it from a branch cut at the validated `staging` commit, such as `chore/promote-m0`, so later task merges do not enter it during the review.
- Never use `staging` itself as the head of a promotion PR. The repository deletes head branches automatically on merge, so `staging` would be deleted.
- Always use `staging` as the base branch for new work.
- Target pull requests at `staging`, except for milestone promotions or when the user specifically requests another target.
- Name branches `{type}/{slugified-title}`.
- Use a lowercase, hyphen-separated title slug that concisely describes the work; omit redundant wording.
- These branch naming rules take precedence over a default `codex/` prefix.

## Commits

Use `type: description` and keep commit messages lowercase unless doing so would lose meaning (for example, case-sensitive identifiers).

Allowed types:
- `feat`: introduces a new feature.
- `fix`: fixes a bug.
- `chore`: changes unrelated to a fix or feature that do not modify source or test files (for example, maintenance updates to dependencies).
- `refactor`: changes code without fixing a bug or adding a feature.
- `docs`: updates documentation, such as README or other Markdown files.
- `style`: changes formatting without changing code meaning, such as whitespace or missing semicolons.
- `test`: adds or corrects tests.
- `perf`: improves performance.
- `ci`: changes continuous integration.
- `build`: changes the build system or external dependencies.
- `revert`: reverts a previous commit.

Examples:
- `fix: region selector count name`
- `feat: add util function to pre-select region`

## Pull requests

Use the following PR description structure. Replace placeholders with concrete details and omit cross-repository links when they do not apply. List every changed file with a brief description. Report only tests actually run as completed; leave pending checks unchecked and explain any tests that were not run.
The PR title should follow this format: `{type} {title}` (eg. `Fix clarify region selection title`).
Below, the format for the PR description.

```markdown
## PR Title (eg. "Fix clarify region selection title")
### Description
- Detailed explanation of the implementation.
- Files changed:
  - `path/to/file`: brief description of changes.

### Notes
- Things requiring particular attention: things that might need fixing in the future, decision that will impact other parts of the codebase, etc.

### Tests
- [ ] Test one
- [ ] Test two
- [ ] Automated tests
- [ ] Manual tests
    - [ ] Manual test I need to do here

### Related Tickets
- Refs #N
- Related PR: [link](url) (if any)

### Write-up
What changed and why, in detail, for an experienced developer learning Godot.
```

## Workflow

When starting work on a new feature or bug fix:
1. Read the ticket and its acceptance criteria.
2. Create a new branch with the naming convention `{type}/{slugified-title}` (eg. `fix/clarify-region-selection-title`).
3. Push the branch to the repository.
4. Outside an orchestrated session, if the active branch in my local environment is staging, pull the changes from staging to my local environment and checkout the created branch.
5. Outside an orchestrated session, if there's another active branch in my local environment, ask me if I want to work in a separate worktree or if I want to checkout staging and checkout the created branch in my local environment.
6. Use your own model to implement the feature or bug fix.
7. Run the relevant validation.
8. Open a pull request with the branch according to the orientations above.
9. Run a code review and add the review findings to a separate comment. Each review comment should have: type, severity, complexity, and description fields. In an orchestrated session, the independent reviewer does this.
10. Record additional fixes and follow-up findings in the same comment thread where supported.
11. Create a blog text to describe the changes and the purpose of the changes. Use markdown and make it as detailed as possible, with code blocks and other formatting. Put it in the PR's `### Write-up` section.
12. Outside an orchestrated session, ask me to review the changes. In an orchestrated session, the merge rules below apply instead.
13. When a milestone's exit check passes on `staging`, open its promotion PR to `production` as described under [Branches](#branches-and-pull-request-targets) and ask me to review it. Do not open one after each task merge.

## Merging

- The orchestrator may merge a task PR into `staging` once an independent agent has approved the exact commit and CI passes. CI is the `check` job. A new commit needs a new approval.
- Workers and reviewers never merge.
- Releases, promotions to `production`, scope changes and handling feel remain the owner's decisions.
- GitHub closes issues by keyword only when a change reaches `production`, the default branch. Write `Refs #N` in PRs. The orchestrator closes the issue after the merge to `staging`.

The reasons are in [decision 0001](docs/decisions/0001-branch-and-merge-workflow.md).

## Bora Racing project rules

Read the [README](README.md), [roadmap](docs/roadmap.md), [design](docs/design.md), [architecture](docs/architecture.md), [conventions](docs/conventions.md) and [test sheet](docs/testing.md) before starting relevant work. Use [setup](docs/setup.md) to reproduce the environment.

- The [orchestrator](.agents/orchestrator.md) coordinates only when assigned that role. Delegate all implementation, file edits, testing, conflict resolution and independent reviews. The implementation steps above apply to workers. A worker owns its assigned scope and returns findings to the orchestrator.
- In an orchestrated session, use a separate Git worktree per worker. Leave the owner's checkout intact. Use branches such as `feat/br-010-reusable-car-scene` from current staging. Never share an active worktree or overwrite unrelated edits.
- Use Godot 4.8, typed GDScript and simple 2D scenes. The [conventions](docs/conventions.md) cover file locations, names, code style and tests. Preserve offline play, independent local controls and original Brazilian city themes. Use placeholders until handling is validated. Record source and license for assets.
- Keep each BR task to one focused issue and PR. Tightly coupled tasks may share a PR where the [roadmap](docs/roadmap.md#shared-pull-requests) says so. Include acceptance criteria, issue reference, changed files, validation evidence and remaining limitations. Obtain independent review and gameplay QA where applicable.
- Merge only as described under [Merging](#merging). Do not publish, spend money or introduce online dependencies without approval. If a required branch is missing, report it before any deployment work.
