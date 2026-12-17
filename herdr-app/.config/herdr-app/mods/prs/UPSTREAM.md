# prs (vendored)

The PR panel from [PostHog/herdr](https://github.com/PostHog/herdr/tree/5635746/pull-requests), at commit `5635746`. It is licensed under MIT (`LICENSE`). Upstream's README and RECIPE describe what the panel does.

The `Pull-Requests` layout (`layouts/Pull-Requests.json`) shows it in the sidebar and in a drawer beside the panes.

## What is here

| Here | Upstream |
|---|---|
| `mods/prs/`, except the files below | `pull-requests/mods/prs/` |
| `mods/prs/tuicr.js`, `mods/prs/builtin-workflows.js`, `mods/prs/UPSTREAM.md` | none: local additions |
| `layouts/Pull-Requests.json` | `pull-requests/layouts/Pull-Requests.json` |
| `mods/prs/LICENSE` | the repository root |

Upstream's `flat-spaces` mod is left out: the layout uses `spaces-wt` instead, which nests each worktree under its main checkout and opens worktrunk's worktree menu.

## Local patches

Each patched place in the code starts with a `Local patch (Ian's dotfiles)` comment.

- **pi instead of Claude Code** (`claude.js`, `runner.js`, `runner.sh`, `automation.js`, `sidebar.js`, `main.js`, `config.js`): every agent the panel starts or looks for is pi, and labels say pi. Names such as `openClaude` are kept so upstream diffs stay small. Agents on someone else's PR run with `--no-approve`, so the PR's own `.pi` files are never trusted.
- **worktrunk** (`runner.js`): a PR's worktree comes from `wt switch pr:<n>`, not `git worktree add`.
- **One clone per repository** (`runner.js`): a repository's checkout is looked for where ghq puts it, `~/src/github.com/<owner>/<repo>`, first, and cloned there when missing, instead of under `~/.herdr-prs/repos`.
- **One fix policy** (`runner.js`, `agents.js`, `main.js`): fixes go through the `pr-fix` hc template from the `herdr-core` package, the same one the work board dispatches. Upstream's fix prompt in `agents.js` is replaced, so its rules (such as when the fix session replies on GitHub) come from the template, not from upstream.
- **Review-requested queue** (`main.js`): the `prs.review-requested` command starts an agent review of every PR waiting on Ian's review that has none on its current head.
- **Agent reviews run the `pr-review` template** (`runner.sh`, `agents.js`, `main.js`, `config.js`): upstream's lenses and judge are gone. `runner.sh` prepares the PR head and its diff, starts the template from the `herdr-core` package as an interactive pi in hc, and waits for it. The template reviews the PR on five axes, adds the `ian-reviewer` skill's lens and drafts every finding's comment in Ian's voice. The Findings tab shows each finding's category and its sources (`review`, `ian`). The lens and judge model settings are removed, since the template's command sets the model.
- **Posting** (`actions.js`, `main.js`, `agents.js`): Post to PR runs the `ian-reviewer` skill's `post-review` script with the template's review body and one comment per finding. The script anchors each comment on its line or file and refuses the review, saying why, when it can't. Upstream built the request from mixed `gh api -f`/`-F` fields, which gh reorders, so a review with two or more inline comments failed and fell back to a list with `path:line` in the review body.
- **Conflict workflow** (`automation.js`, `agents.js`, `runner.js`, `store.js`, `builtin-workflows.js`): the "Resolve conflicts with pi (Sonnet)" action starts the `pr-conflicts` hc template, which only rebases and resolves conflicts, on `cpa/claude-sonnet`. It reuses the fix route and its `fix #N` tab, so it never starts beside another fixer. `builtin-workflows.js` defines "Resolve conflicts on my PRs with Sonnet" (trigger: Has conflicts; My PRs only). `store.js` adds it to the state once, so turning it off or deleting it on the Workflows page sticks.
- **Review in tuicr** (`tuicr.js`, `main.js`): the Findings tab can open the PR in tuicr with the findings as draft comments. A finding tuicr can't place on its line goes on the whole file, never with a line number in its text.
- **Start pi in the PR's space** (`claude.js`, `agents.js`): "pi on this PR" and "Fix with pi" show existing work instead of starting pi only when pi is already on the PR. Upstream also stopped at a bare space on the PR's branch, which every worktrunk checkout has, so pi never started. pi now opens in that space, and a fix's `pr-fix` agent lands there through its labels.
- **Linux** (`actions.js`): `xdg-open` and `wl-copy` replace macOS's `open` and `osascript`. `wl-copy`'s output goes to `/dev/null`: its background process otherwise holds `exec`'s pipes open, and the copy never returns.
- **Stale busy marks** (`main.js`): an action a reload strands never clears its busy mark, so its PR spins for good. The leader drops marks older than 10 minutes at start.
- **Per-render snapshots** (`main.js`, `sidebar.js`, `claude.js`, `steps.js`): `agents()`, `shared("prs.busy")`, `store().runs`, `hiddenReviews`, and `nextFor()` are cached once per `render()` pass instead of re-reading across the host bridge or recomputing per PR row, and `pullShared()` skips unchanged cache blobs via `prs.cache.seq`.
- **Layout** (`layouts/Pull-Requests.json`): `spaces-wt`, `tabs-wt` and `menu-wt` replace `flat-spaces`, `tabs` and the stock terminal menu, and `pane-nav` replaces `resume-agents`.

## Update

Diff upstream's `pull-requests/` between `5635746` and the new commit, carry the changes over, keep the patches above, and update the commit here. Then check the mod loads:

```sh
herdr-app check ~/.config/herdr-app/mods/prs
```
