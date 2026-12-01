# prs (vendored)

The PR panel from [PostHog/herdr](https://github.com/PostHog/herdr/tree/ede2774/pull-requests), at commit `ede2774`. It is licensed under MIT (`LICENSE`). Upstream's README and RECIPE describe what the panel does.

The `Pull-Requests` layout (`layouts/Pull-Requests.json`) shows it in the sidebar and in a drawer beside the panes.

## What is here

| Here | Upstream |
|---|---|
| `mods/prs/`, except the files below | `pull-requests/mods/prs/` |
| `mods/prs/tuicr.js`, `mods/prs/UPSTREAM.md` | none: local additions |
| `layouts/Pull-Requests.json` | `pull-requests/layouts/Pull-Requests.json` |
| `mods/prs/LICENSE` | the repository root |

Upstream's `flat-spaces` mod is left out: the layout uses `spaces-wt` instead, which nests each worktree under its main checkout and opens worktrunk's worktree menu.

## Local patches

Each patched place in the code starts with a `Local patch (Ian's dotfiles)` comment.

- **pi instead of Claude Code** (`claude.js`, `runner.js`, `runner.sh`, `automation.js`, `sidebar.js`, `main.js`, `config.js`): every agent the panel starts or looks for is pi, and labels say pi. Names such as `openClaude` are kept so upstream diffs stay small. Agents on someone else's PR run with `--no-approve`, so the PR's own `.pi` files are never trusted.
- **worktrunk** (`runner.js`): a PR's worktree comes from `wt switch pr:<n>`, not `git worktree add`.
- **One fix policy** (`runner.js`, `agents.js`, `main.js`): fixes go through the `pr-fix` hc template from the `herdr-core` package, the same one the work board dispatches.
- **Review-requested queue** (`main.js`): the `prs.review-requested` command starts an agent review of every PR waiting on Ian's review that has none on its current head.
- **Review in tuicr** (`tuicr.js`, `main.js`): the Findings tab can open the PR in tuicr with the findings as draft comments.
- **Ian's voice** (`agents.js`, `actions.js`): a design lens from the `ian-reviewer` skill, comments drafted in Ian's voice, and a posted review that holds only those comments.
- **Linux** (`actions.js`): `xdg-open` and `wl-copy` replace macOS's `open` and `osascript`.
- **Layout** (`layouts/Pull-Requests.json`): `spaces-wt`, `tabs-wt` and `menu-wt` replace `flat-spaces`, `tabs` and the stock terminal menu, and `pane-nav` replaces `resume-agents`.

## Update

Diff upstream's `pull-requests/` between `ede2774` and the new commit, carry the changes over, keep the patches above, and update the commit here. Then check the mod loads:

```sh
herdr-app check ~/.config/herdr-app/mods/prs
```
