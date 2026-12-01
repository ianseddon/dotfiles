# branch-pr (vendored)

The Branch PR panel from [munza/herdr-mods](https://github.com/munza/herdr-mods/tree/35425e69d48523e8d90cfb7611524b0af8827e24/branch-pr), version 2.6.0, at commit `35425e69d48523e8d90cfb7611524b0af8827e24`. It is licensed under Apache-2.0 (`LICENSE`, `NOTICE`). Upstream's README describes what the panel does.

The work board opens it in two places, both in `layouts/work-board.json`:

- **Board:** "PR details" in a card's menu shows the `board-pr` drawer beside the columns and asks for that PR through shared `branch-pr.open`. The header's "PR panel" chip shows or hides the drawer.
- **Workspace:** the `prs` panel beside Files and Changes, opened from the PRs button in `tabs-wt`. It follows the shown space's branch.

## What is here

| Here | Upstream |
|---|---|
| everything except the rows below | `branch-pr/mods/branch-pr/` |
| `helper/go.mod`, `helper/main.go`, `helper/main_test.go` | `branch-pr/helper/` |
| `tests/*.test.cjs` | `branch-pr/tests/` |
| `LICENSE`, `NOTICE` | the repository root |

Upstream's installer (`helper/install/`), README, RECIPE and preview are left out. The helper is built here instead.

## Build and test

The panel runs `bin/herdr-pr`, which calls `gh` on this computer (also for spaces on other machines). Build it after a checkout or an update; `bin/` is ignored by Git.

```sh
go -C helper build -o ../bin/herdr-pr .
node --test tests/*.test.cjs
(cd helper && go test ./... && go vet ./...)
herdr-app check ~/.config/herdr-app/mods/branch-pr
```

## Patches

1. **Worktrees go through worktrunk.** Upstream's New worktree runs `git worktree add` on a branch named in a form, into `~/.herdr/worktrees`. Here, Check out hands the PR to the work board's bar (shared `work-board.worktreeRequest`, then `work-board.open-worktree`), which runs `wt switch pr:<N>` on the space's machine and opens the worktree as a space, with the chosen agent in its first tab. The form has no branch or folder fields, and the button is offered only until the PR's branch has a checkout. Files: `actions/worktrees.js`, `views/worktrees.js`. The `worktrees.root` setting has no effect.
2. **Tests follow.** `tests/pr.test.cjs` replaces upstream's four `git worktree add` tests with tests of the hand-off. It skips the two Better Icons tests, because that sibling mod isn't vendored. The tests read the mod from this folder (`..`), and `tests/packaging.test.cjs` checks for this layout's files.

## Update

1. Clone upstream at the new commit.
2. Diff the old pinned commit against the new one, for `branch-pr/mods/branch-pr`, `branch-pr/helper` and `branch-pr/tests`, and apply those changes here.
3. Keep the patches above, and update the commit and version in this file.
4. Build and test as above.
